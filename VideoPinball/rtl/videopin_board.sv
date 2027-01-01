//============================================================================
//  Atari Video Pinball board (030845)
//
//  Follows the schematics in the operation manual, figures 4-4 to 4-18.
//
//    Clock 12.096 MHz, pixels 6.048 MHz, processor 756 kHz (one step per
//    8 pixels). The line counter runs from 128 to 511: 384 pixels, 15.75 kHz.
//    The picture is at 256-511 and 128-175, 304 pixels wide.
//    263 lines, 59.9 Hz, 240 of them visible (sync PROM 009402).
//
//  The picture is made of 8x8 stamps. Bit 7 of a stamp opens a window for the
//  ball. Two counters say which part of the ball picture is in the window:
//  one steps with every pixel of the window, the other after each line of it.
//
//  "flip" is not on the original board. It turns the picture by 180 degrees:
//  the same circuit, read backwards.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The picture has 240 visible lines, from the schematics and the sync PROM 009402; this
// differs from MAME, which shows 256.
//
// The ball lies one pixel further right, from the delays in the schematics; this differs from
// MAME.
module videopin_board
#(
	parameter [8:0] VB_READ = 9'd240, // the program sees the blanking from here on (MAME: 256)
	parameter TABLE = "rtl/table.hex"
)
(
	input             clk,        // 48.384 MHz
	input             reset,
	input             pause,

	input             rom_wr,     // 0000-1FFF program, 2000-21FF stamps, 2200-221F ball
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,        // switches, low = on
	input       [7:0] dsw,
	input             nudge_n,
	input             pull,       // ball shooter pulled
	input      [12:0] pull_min,   // strength from an analog stick, see below

	input             game,       // table: 0 Video Pinball, 1 Solar War
	input             flip,
	input       [3:0] h_adj,      // moves the picture, signed, 2 pixel steps
	input       [3:0] v_adj,      // signed, 1 line steps

	output            ce_pix,
	output reg        video,
	output reg        outline,    // printed table and lamps, not part of the board
	output reg        lamp,
	output reg        lamp_lit,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg [31:0] leds,       // LED 1 is bit 0
	output reg        coin_counter,
	output reg        lockout,
	output signed [15:0] audio
);

////////////////////   COUNTERS   ////////////////////

reg [2:0] sub = 0;
reg [8:0] h = 9'd128;
reg [8:0] line = 0;                        // 0-262, the board has 8 bits of it
wire [7:0] v = line[7:0];
assign ce_pix = (sub == 7);

wire [8:0] h_next    = (h == 9'd511) ? 9'd128 : h + 1'd1;
wire [8:0] line_next = (line == 9'd262) ? 9'd0 : line + 1'd1;
wire       line_step = ce_pix && (h_next == 9'd200);
wire       v_blank   = (line >= 9'd240);

always @(posedge clk) begin
	sub <= sub + 1'd1;
	if (ce_pix) h <= h_next;
	if (line_step) line <= line_next;
end

// Moving the sync later moves the picture earlier on the screen.
wire [8:0] hs_at = 9'd200 - {{4{h_adj[3]}}, h_adj, 1'b0};
wire [8:0] vs_at = 9'd243 - {{5{v_adj[3]}}, v_adj};
reg  [4:0] hs_cnt = 0;
reg [10:0] vs_cnt = 0;

wire cpu_ce = ce_pix && (h[2:0] == 7) && !pause;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
wire        cpu_we;
reg   [7:0] cpu_di;
reg         irq_n = 1, nmi_n = 1;

// The watchdog counts pictures. Counts 8 and 9 hold the reset line.
reg [3:0] wdog = 9;
reg       v7_old = 0;
wire      cpu_reset = wdog[3];

cpu6502 cpu
(
	.clk(clk), .ce(cpu_ce), .reset(cpu_reset | reset), .irq_n(irq_n), .nmi_n(nmi_n),
	.addr(a), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .sync()
);

// A14 and A15 are not decoded.
wire cs_ram = (a[13:11] == 3'd0);
wire cs_io  = (a[13:11] == 3'd1);
wire wr     = cpu_ce && cpu_we;
wire io_wr  = wr && cs_io;
wire wr_note = io_wr && (a[2:0] == 0);
wire wr_led  = io_wr && (a[2:0] == 1);
wire wr_wdog = io_wr && (a[2:0] == 2);
wire wr_ball = io_wr && (a[2:0] == 4);
wire wr_out1 = io_wr && (a[2:0] == 5);
wire wr_out2 = io_wr && (a[2:0] == 6);

// The lockout coil turns coins away before they reach the switch. A coin that
// is already on its way through still counts. Solar War never switches the coil
// on but has coin settings, so there it is left out.
reg [1:0] coin_open = 0;
always @(posedge clk) begin
	if (in0[0]) coin_open[0] <= !lockout || game;
	if (in0[1]) coin_open[1] <= !lockout || game;
end

wire [7:0] ram_do, rom_do, vram_do;
wire plunger1, plunger2;

always_comb begin
	case (a[13:11])
		0: cpu_di = ram_do;
		1: cpu_di = {line >= VB_READ, nudge_n, 4'hF, ~plunger2, ~plunger1};
		2: cpu_di = {in0[7:2], in0[1:0] | ~coin_open};
		3: cpu_di = dsw;
		default: cpu_di = rom_do;
	endcase
end

reg [7:0] note = 0, out1 = 0, out2 = 0;
wire nmi_mask_n = out1[4];

always @(posedge clk) begin
	if (wr_note) note <= cpu_do;
	if (wr_out1) out1 <= cpu_do;
	if (wr_out2) out2 <= cpu_do;
	lockout <= ~out1[3];
	coin_counter <= out2[4];

	v7_old <= v[7];
	if (wr_wdog) wdog <= 0;
	else if (v7_old && !v[7] && !pause) wdog <= (wdog == 9) ? 4'd0 : wdog + 1'd1;

	// Every 32 lines, until the program writes the LEDs of this row.
	if (line_step && (&line[4:0])) irq_n <= 0;
	if (wr_led) begin
		irq_n <= 1;
		case (v[7:5])
			0: {leds[12], leds[10], leds[17], leds[25]} <= cpu_do[3:0];
			1: {leds[7],  leds[9],  leds[16], leds[24]} <= cpu_do[3:0];
			2: {leds[6],  leds[8],  leds[28], leds[23]} <= cpu_do[3:0];
			3: {leds[5],  leds[3],  leds[27], leds[22]} <= cpu_do[3:0];
			4: {leds[4],  leds[2],  leds[26], leds[21]} <= cpu_do[3:0];
			5: {leds[31], leds[1],  leds[15], leds[20]} <= cpu_do[3:0];
			6: {leds[30], leds[0],  leds[14], leds[19]} <= cpu_do[3:0];
			7: {leds[29], leds[11], leds[13], leds[18]} <= cpu_do[3:0];
		endcase
	end

	if (cpu_reset) begin out1 <= 0; out2 <= 0; end
	if (reset) begin wdog <= 9; note <= 0; irq_n <= 1; leds <= 0; end
end

////////////////////   BALL SHOOTER   ////////////////////

// A flag on the plunger passes two light gates. The first one starts the NMI,
// the program then measures the time to the second one. Here the time follows
// from how long the button was held (as MAME does it): the longer, the faster.
//
//   speed = held time + 0.2 s, in units of 128 processor cycles (169 us)
//   the flag is in gate 1 from 0 to 0.001, in gate 2 from 0.006 to 0.007 s^2
//
// The state of the button is taken over every 32 lines.
localparam [12:0] REST = 13'd1181;
localparam [24:0] G1_END = 25'd4464900, G2_START = 25'd26789000, G2_END = 25'd31254000;

reg        pulled = 0, moving = 0;
reg [19:0] held = 0;
reg [12:0] speed = 0;
reg [24:0] place = 0;
wire [12:0] held_u = (held[19:7] < pull_min) ? pull_min : held[19:7];
wire       tick  = ce_pix && (h[2:0] == 7) && !pause;

assign plunger1 = moving && (place <= G1_END);
assign plunger2 = moving && (place >= G2_START) && (place <= G2_END);

reg p1_old = 0;
always @(posedge clk) begin
	if (tick) begin
		if (pulled && held[19:7] < 13'd7000) held <= held + 1'd1;
		if (moving) begin
			place <= place + {12'd0, speed};
			if (place > G2_END) moving <= 0;
		end
	end
	if (line_step && (&line[4:0]) && !pause) begin
		pulled <= pull;
		if (pull && !pulled) begin held <= 0; end
		if (!pull && pulled) begin moving <= 1; place <= 0; speed <= held_u + REST; end
	end

	p1_old <= plunger1;
	if (plunger1 && !p1_old) nmi_n <= 0;
	if (!nmi_mask_n) nmi_n <= 1;

	if (reset) begin pulled <= 0; moving <= 0; nmi_n <= 1; end
end

////////////////////   MEMORY   ////////////////////

reg [10:0] vram_a;

dpram #(11) ram
(
	.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(wr && cs_ram), .a_dout(ram_do),
	.b_addr(vram_a), .b_dout(vram_do)
);

dpram #(13) rom
(
	.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && !rom_addr[13]), .a_dout(),
	.b_addr(a[12:0]), .b_dout(rom_do)
);

reg [8:0] stamp_a;
reg [4:0] ball_a;
wire [7:0] stamp_do, ball_do;

dpram #(9) stamps
(
	.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[13:9] == 5'b10000), .a_dout(),
	.b_addr(stamp_a), .b_dout(stamp_do)
);

dpram #(5) ball
(
	.clk(clk), .a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[13:9] == 5'b10001), .a_dout(),
	.b_addr(ball_a), .b_dout(ball_do)
);

////////////////////   PICTURE   ////////////////////

// Each pixel is worked out in the 8 clocks before it is shown. x goes from -8
// (left of the picture) to 311, xp and yp are the place in the unturned
// picture. The stamps are 8 pixels late and the ball window 5, as on the board.
wire signed [9:0] x  = (h_next >= 9'd240) ? $signed({1'b0, h_next}) - 10'sd256 : $signed({1'b0, h_next}) + 10'sd128;
wire              turn = flip && !v_blank;
wire signed [9:0] xp = turn ? 10'sd303 - x : x;
wire        [7:0] yp = turn ? 8'd239 - v : v;
wire signed [9:0] xs = xp - 10'sd8;
wire signed [9:0] xb = xp - 10'sd5;
wire              in_line = (x >= -10'sd8) && (x <= 10'sd311);

// The memory address follows the line counter: 0400 at the left edge, 0200
// from the 33rd stamp on.
wire [5:0] cs = xs[8] ? xs[8:3] - 6'd16 : xs[8:3] + 6'd32;
wire [5:0] cb = xb[8] ? xb[8:3] - 6'd16 : xb[8:3] + 6'd32;

reg  [7:0] code;
reg        window = 0, window_old = 0;
reg  [3:0] ball_x = 0, ball_y = 0;
wire       w_last = !window && window_old;
wire [3:0] bx = turn ? ball_x - 1'd1 : ball_x;

// The line counter of the ball can't run backwards, as a window may start
// below the picture. Turned, the line follows from the stamps: the lower half
// of the window has another ball bit above it.
reg        lower = 0;
wire [3:0] by = turn ? ball_y + {lower, yp[2:0]} : ball_y;

always_comb begin
	vram_a  = (sub == 0) ? {cs, yp[7:3]} : (sub == 1) ? {cb, yp[7:3]} : {cb, yp[7:3] - 5'd1};
	stamp_a = {code[5:0], yp[2:0] ^ {3{code[6]}}};
	ball_a  = {bx[3], by};
end

// The table of the cabinet was printed on a panel. table.hex has its outline
// (bits 5 and 6) and the places of the lamps (bits 4-0, Video Pinball only).
wire              in_picture = (x >= 0) && (x <= 10'sd303);
reg         [7:0] table_mem[0:72959];
reg         [7:0] table_do;
reg        [16:0] table_a;
initial $readmemh(TABLE, table_mem);
always @(posedge clk) begin
	table_a  <= {1'b0, yp, 8'd0} + {4'd0, yp, 5'd0} + {5'd0, yp, 4'd0} + {8'd0, xp[8:0]};
	table_do <= table_mem[table_a];
end

wire stamp_dot = (xs >= 0) && stamp_do[~xs[2:0]];
wire ball_dot  = window && ball_do[bx[2:0]];

always @(posedge clk) begin
	case (sub)
		1: code   <= vram_do;
		2: window <= in_line && (xb >= 0) && (xb <= 10'sd303) && vram_do[7];
		3: lower  <= vram_do[7] && (yp[7:3] != 0);
		default: ;
	endcase

	if (ce_pix) begin
		window_old <= window;
		if (window) ball_x <= turn ? bx : ball_x + 1'd1;
		if (w_last && !flip) ball_y <= ball_y + 1'd1;

		hblank <= !((h_next >= 9'd256) || (h_next < 9'd176));
		vblank <= (h_next == 9'd200) ? (line_next >= 9'd240) : v_blank;
		video  <= (stamp_dot | ball_dot);
		outline  <= in_picture && (game ? table_do[6] : table_do[5]);
		lamp     <= in_picture && !game && (table_do[4:0] != 0);
		lamp_lit <= leds[table_do[4:0] - 5'd1];

		if (h_next == hs_at) begin hsync <= 1; hs_cnt <= 5'd31; end
		else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
		else hsync <= 0;

		// 3 lines long
		if (h_next == 9'd200 && line_next == vs_at) begin vsync <= 1; vs_cnt <= 11'd1151; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end

	if (wr_ball) {ball_y, ball_x} <= cpu_do;
end

////////////////////   SOUND   ////////////////////

sound sound
(
	.clk(clk), .reset(cpu_reset | pause), .six_mhz(sub[2]), .h(h[5:0]), .v32(v[5]), .hsync(h >= 9'd200 && h < 9'd232),
	.note(note), .octave(out1[2:0]), .vol(out2[2:0]), .bong(out2[5]), .bell(out2[6]), .attract(out2[7]),
	.audio(audio)
);

endmodule
