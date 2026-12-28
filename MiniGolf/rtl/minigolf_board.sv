//============================================================================
//  Mini Golf (Atari, 1978, prototype)
//
//    Crystal 12.096 MHz. Dots 12.096/2 = 6.048 MHz, 384 dots a line = 15.75 kHz,
//    262 lines = 60.11 Hz. Processor 6502 at 12.096/16 = 756 kHz.
//
//      0080-00FF, 0180-01FF  the last 128 bytes of the picture memory
//      0800-0BFF  picture memory, 32 x 32 cells; 28 rows are visible, the page 0
//                 and the stack are in the hidden rows. 0390-039F of it: 2 sprites
//      0024 W     sound command (high digit, low digit), circuit unknown
//      0040 R     switches
//      0041 R     bit 0 and 1 dial, bit 3 vertical blank
//      0042 W     8 lamps
//      0044 W     watchdog
//      0046 W     interrupt acknowledge
//      0060 R     bit 7 and 6 coins, 5 slam switch, 4 service switch
//      0061 R     bit 7 start, 6 and 5 plunger light barriers, 4 course select
//      0060-006F W  latch of 8 bits: address bits 3-1 choose the bit, bit 0 is its value
//                 0 plunger interrupt on, 4 loudspeaker, 6 coin counter
//      2000-3FFF  ROM
//
//  No drawing of the board is known. From MAME: memory map, crystal, picture. From
//  the program: latch, acknowledge, plunger interrupt, loudspeaker. From the PROM
//  33756-01 at M7: vertical sync, and an interrupt at lines 112 and 240. README.md
//  lists what is known and what is guessed.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module minigolf_board
#(
	parameter [2:0] DOT_LAST = 3'd7,   // clocks per dot less one; the simulation takes 3 clocks
	parameter       EXT      = 0       // 1: interrupts and blanking from outside, to follow MAME 0.276 as it is
	,parameter      LIKE_MAME = 0      // 1: the processor takes interrupts as in MAME, for comparisons
	,parameter      FAST     = 0       // 1: simulation without a picture, 8 dots at once
)
(
	input             clk,
	input             reset,
	input             pause,

	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [1:0] coin,        // high = coin
	input             slam,        // high = pressed, also the next four
	input             service,
	input             start,
	input             course,
	input       [7:0] dial,        // position, 64 for one full step of the light barriers
	input             pull,        // plunger pulled, the time gives the strength
	input             fire,        // or: one clock, let go with the strength "hold"
	input      [21:0] hold,        // in processor cycles

	input             flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	input             x_tick,      // EXT only
	input             x_irq,
	input             x_vblank,
	input       [1:0] x_bar,

	output            ce_pix,
	output reg  [1:0] color,       // 0 black, 1 grey, 2 white
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg  [7:0] lamps,
	output            speaker,
	output reg        snd_wr,
	output reg  [7:0] snd_data,
	output            frame,
	output            dial_rd      // the program reads the dial
);

////////////////////   BEAM   ////////////////////

localparam [8:0] H_LAST = 9'd383, V_LAST = 9'd261;

reg [2:0] sub = 0;
reg [8:0] h = 0, v = 0;
assign ce_pix = (sub == DOT_LAST);
wire h_last = (h[8:3] == H_LAST[8:3]) && (FAST || h[2:0] == 3'd7);
wire [8:0] v_n = (v == V_LAST) ? 9'd0 : v + 1'd1;
always @(posedge clk) begin
	sub <= ce_pix ? 3'd0 : sub + 1'd1;
	if (ce_pix) begin
		h <= h_last ? 9'd0 : h + (FAST ? 9'd8 : 9'd1);
		if (h_last) v <= v_n;
	end
end
assign frame = ce_pix && h_last && v == 9'd223;

wire ce_cycle = ce_pix && (FAST || h[2:0] == 3'd7);
wire ce_cpu   = ce_cycle && !pause;

// The first cycle of a line
wire line_start = ce_cpu && (h[8:3] == 0);

////////////////////   PROCESSOR   ////////////////////

wire        rst;
wire [15:0] ab;
wire [13:0] a = ab[13:0];
wire  [7:0] cpu_do;
wire        cpu_we, cpu_sync;
reg   [7:0] cpu_di;
wire        irq_n, nmi_n;

cpu6502 #(.LIKE_MAME(LIKE_MAME)) cpu
(
	.clk(clk), .ce(ce_cpu), .reset(rst), .irq_n(irq_n), .nmi_n(nmi_n),
	.addr(ab), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .sync(cpu_sync)
);

wire wr      = ce_cpu && cpu_we;
wire cs_rom  = a[13];
wire cs_vram = (a[13:10] == 4'b0010);
wire cs_page = (a[13:9] == 0) && a[7];
wire cs_io   = (a[13:7] == 0);
wire io_wr   = wr && cs_io;

// Watchdog. The program writes to 0044 once a picture, at the start with pauses of up to
// 0.25 s. Its own time is not known, here it is 0.5 s. It is needed: when a ball leaves the
// course the program can read its own stack as a piece of the course and crash.
reg  [5:0] dog = 0;
wire       bite = dog[5] && !LIKE_MAME;
assign     rst  = reset | bite;
always @(posedge clk) begin
	if (frame && !pause) dog <= dog + 1'd1;
	if (rst || (wr && cs_io && a[6:0] == 7'h44)) dog <= 0;
end

reg [7:0] latch = 0;
reg       irq = 0;
always @(posedge clk) begin
	snd_wr <= 0;
	if (line_start && (v == 9'd112 || v == 9'd240)) irq <= 1;
	if (io_wr) begin
		if (a[6:0] == 7'h24) begin snd_wr <= 1; snd_data <= cpu_do; end
		if (a[6:0] == 7'h42) lamps <= cpu_do;
		if (a[6:0] == 7'h46) irq <= 0;
		if (a[6:4] == 3'd6) latch[a[3:1]] <= a[0];
	end
	if (rst) begin latch <= 0; irq <= 0; lamps <= 0; snd_data <= 0; end
end
assign irq_n   = EXT ? ~x_irq : ~irq;
assign speaker = latch[4];
assign dial_rd = ce_cpu && !cpu_we && cs_io && (a[6:0] == 7'h41);

////////////////////   PLUNGER   ////////////////////

// As in Atari's Video Pinball a flag on the plunger passes two light barriers.
// The first gives an interrupt, the program measures the time to the second.
// The model is that of MAME: time x (time pulled + 0.2 s) is a way; the flag is in
// the first barrier from 0 to 0.001, in the second from 0.006 to 0.007.
localparam [32:0] P1_END = 33'd571536000, P2_BEG = 33'd3429216000, P2_END = 33'd4000752000;
localparam [21:0] T_MIN  = 22'd151200, T_MAX = 22'd3000000;

wire tick = EXT ? (x_tick && ce_cpu) : (line_start && v[4:0] == 5'd16);
reg         pull_old = 0, fire_w = 0, shot = 0;
reg  [21:0] held = T_MIN;
reg  [21:0] speed = T_MIN;
reg  [32:0] way = '1;
reg   [2:0] lag = 0;             // MAME counts from 3 cycles later
always @(posedge clk) begin
	if (fire) fire_w <= 1;
	if (ce_cpu) begin
		shot <= 0;
		if (lag != 0) lag <= lag - 1'd1;
		else if (!way[32]) way <= way + {11'd0, speed};
		if (pull_old && held < T_MAX) held <= held + 1'd1;
	end
	if (tick) begin
		pull_old <= pull;
		if (pull & ~pull_old) begin held <= T_MIN; way <= '1; end
		if (pull_old & ~pull) begin speed <= held + 1'd1; way <= 0; shot <= 1; lag <= LIKE_MAME ? 3'd3 : 3'd0; end
		else if (fire_w) begin speed <= (hold < T_MIN) ? T_MIN : hold; way <= 0; shot <= 1; end
		fire_w <= 0;
	end
	if (rst) begin pull_old <= 0; way <= '1; fire_w <= 0; shot <= 0; end
end
wire bar1 = EXT ? x_bar[0] : (way <= P1_END);
wire bar2 = EXT ? x_bar[1] : (way >= P2_BEG) && (way <= P2_END);
assign nmi_n = EXT ? ~shot : ~(latch[0] & bar1);

////////////////////   MEMORY   ////////////////////

wire [7:0] ram_do, rom_do, v_q, tile_q, spr_q;
wire [9:0] v_a;
wire       dl_main = rom_wr && !rom_addr[14];
wire       dl_tile = rom_wr && rom_addr[14:10] == 5'b10000;
wire       dl_spr  = rom_wr && rom_addr[14:9] == 6'b100010;
wire [12:0] rom_a  = dl_main ? {rom_addr[13:12], rom_addr[10:0]} : a[12:0];
wire [9:0] dial_b  = {2'd0, dial} + 10'd16;

dpram #(10, 8) ram (.clk(clk), .a_addr(cs_page ? {3'b111, a[6:0]} : a[9:0]), .a_din(cpu_do), .a_we(wr & (cs_page | cs_vram)), .a_dout(ram_do), .b_addr(v_a), .b_dout(v_q));
// Eight PROMs of 2048 x 4, in the order of MAME's list: low digit, high digit, ...
dpram #(13, 4) rom_l (.clk(clk), .a_addr(rom_a), .a_din(rom_data[3:0]), .a_we(dl_main & ~rom_addr[11]), .a_dout(rom_do[3:0]), .b_addr(13'd0), .b_dout());
dpram #(13, 4) rom_h (.clk(clk), .a_addr(rom_a), .a_din(rom_data[3:0]), .a_we(dl_main &  rom_addr[11]), .a_dout(rom_do[7:4]), .b_addr(13'd0), .b_dout());

always_comb begin
	cpu_di = 8'h00;
	if      (cs_rom)             cpu_di = rom_do;
	else if (cs_vram || cs_page) cpu_di = ram_do;
	else if (cs_io) case (a[6:0])
		7'h40: cpu_di = {dsw[7:4], 4'd0};
		7'h41: cpu_di = {4'd0, EXT ? x_vblank : (v >= 9'd224), 1'b0, dial_b[5], dial[5]};
		7'h60: cpu_di = {coin[1], coin[0], ~slam, ~service, 4'd0};
		7'h61: cpu_di = {~start, ~bar2, ~bar1, ~course, 4'd0};
		default: ;
	endcase
end

////////////////////   PICTURE   ////////////////////

wire [7:0] hx = h[7:0] ^ {8{flip}};
wire [8:0] vx = flip ? 9'd223 - v   : v;
wire [8:0] vs = flip ? 9'd223 - v_n : v_n;    // the line the sprites are fetched for

// In the border the picture memory gives the sprites for the next line: four
// halves of 8 x 16 dots, each with 4 steps of 4 dots: column, line, number, pattern
wire [1:0] su = h[5:4], ss = h[3:2];
wire       fetch = h[8] && (h[7:6] == 0);
assign v_a = h[8] ? {6'b111001, (ss == 0) ? {2'b00, su[1], 1'b0} : {1'b1, su, ss[1]}} : {vx[7:3], hx[7:3]};

reg  [7:0] s_col = 0, s_line = 0, s_x[4];
reg  [3:0] s_num = 0;
reg  [7:0] s_pat[4];
wire [8:0] s_row = vs + 9'd16 - {1'b0, s_line};
always @(posedge clk) if (ce_pix && fetch && h[1:0] == 3) case (ss)
	0: s_col  <= v_q;
	1: s_line <= v_q;
	2: s_num  <= v_q[3:0];
	3: begin s_x[su] <= s_col; s_pat[su] <= (s_row[8:4] == 0) ? spr_q : 8'd0; end
endcase

dpram #(10, 8) tiles (.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(dl_tile), .a_dout(), .b_addr({v_q[6:0], vx[2:0]}), .b_dout(tile_q));
dpram #(8, 4) spr_l (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(dl_spr & ~rom_addr[8]), .a_dout(), .b_addr({s_num, s_row[3:0]}), .b_dout(spr_q[3:0]));
dpram #(8, 4) spr_h (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(dl_spr &  rom_addr[8]), .a_dout(), .b_addr({s_num, s_row[3:0]}), .b_dout(spr_q[7:4]));

reg  t_white = 0;                          // colour of the cell, together with tile_q
always @(posedge clk) t_white <= v_q[7];
wire t_dot = tile_q[~hx[2:0]];

wire [3:0] s_dot;
genvar k;
generate for (k = 0; k < 4; k = k + 1) begin : spr
	wire [8:0] d = {1'b0, hx} + (k[0] ? 9'd15 : 9'd7) - {1'b0, s_x[k]};
	assign s_dot[k] = (d[8:3] == 0) && s_pat[k][d[2:0]];
end endgenerate

// A new position is taken over in the middle of the picture, away from both sync
// pulses, and one step per picture: no pulse is cut and the picture rate stays near
reg signed [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 9'd100) begin
	if (h_pos != $signed(h_adj)) h_pos <= (h_pos < $signed(h_adj)) ? h_pos + 4'sd1 : h_pos - 4'sd1;
	if (v_pos != $signed(v_adj)) v_pos <= (v_pos < $signed(v_adj)) ? v_pos + 4'sd1 : v_pos - 4'sd1;
end
wire signed [9:0] hs_at = 10'sd296 + $signed({{6{h_pos[3]}}, h_pos});
wire signed [9:0] vs_at = 10'sd240 + $signed({{6{v_pos[3]}}, v_pos});

always @(posedge clk) if (ce_pix) begin
	color  <= (s_dot[3] | s_dot[2]) ? 2'd2 : (s_dot[1] | s_dot[0]) ? 2'd0 : !t_dot ? 2'd1 : t_white ? 2'd2 : 2'd0;
	hblank <= h[8];
	vblank <= (v >= 9'd224);
	hsync  <= ({1'b0, h} >= hs_at) && ({1'b0, h} < hs_at + 10'd28);
	if ({1'b0, h} == hs_at) vsync <= ({1'b0, v} >= vs_at) && ({1'b0, v} < vs_at + 10'd3);
end

endmodule
