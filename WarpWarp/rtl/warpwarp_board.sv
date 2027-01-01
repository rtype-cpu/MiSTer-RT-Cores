//============================================================================
//  Namco Gee Bee / Warp & Warp board
//
//  8080A at 2.048 MHz, a 34 x 28 character screen, one "ball" (a small
//  rectangle that serves as ball, bullet or fishing line) and discrete sound.
//
//  Two board generations:
//    black and white: Gee Bee, Navarone, Kaitei Takara Sagashi, SOS
//    colour:          Bomb Bee, Cutie Q, Warp & Warp
//
//  Checked against the schematics of Warp & Warp (Rock-Ola, sheets 1 to 4) and
//  of Gee Bee (Gremlin 825-0001, sheets 7 to 9). No schematics are known for
//  the other games. Bomb Bee and Cutie Q are taken to work like Warp & Warp.
//  Navarone, Kaitei and SOS keep MAME's interrupt and no processor waits: with
//  the interrupt of Gee Bee one version of Kaitei runs at double speed.
//
//  The memory maps and register functions are documented by the BSD-3-Clause
//  driver warpwarp.cpp (Chris Hardy and others).
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

// The interrupt comes when the beam leaves the last line of the ball, from the schematics
// (Warp & Warp sheet 2, Gee Bee sheet 9); this differs from MAME, which has the start of the
// vertical blanking.
//
// The processor waits for the video RAM and the character ROM while the picture is made, from
// the schematics (Warp & Warp sheets 1 and 2, Gee Bee sheet 8); MAME does not model this.
//
// The watchdog counts 8 frames, from the schematics (Warp & Warp sheet 1, counter 7C).
module warpwarp_board
(
	input             clk,          // 49.152 MHz
	input             reset,
	input             pause,

	input       [2:0] game,         // see the GAME_ constants

	// Program 0000-3FFF, characters 4000-47FF
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	// Black and white boards: 5000, 5001, 5002. Colour boards: sw0 = switches, dsw = DIPs
	input       [7:0] sw0,
	input       [7:0] sw1,
	input       [7:0] dsw,
	input       [7:0] vol,          // control voltage of the active player
	output            coin_open,    // the coin lockout coil lets coins in
	output            flip_latch,   // set by the game in a cocktail cabinet for player 2
	output      [2:0] lamps,

	// Additions, not on the original board
	input             osd_flip,     // turns the finished picture by 180 degrees
	input             film,         // colour film overlay
	input             mono,         // black and white monitor on a Kaitei board
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio
);

localparam [2:0] GAME_GEEBEE   = 3'd0;
localparam [2:0] GAME_NAVARONE = 3'd1;
localparam [2:0] GAME_KAITEI   = 3'd2;   // both versions
localparam [2:0] GAME_SOS      = 3'd3;
localparam [2:0] GAME_BOMBBEE  = 3'd4;   // and Cutie Q
localparam [2:0] GAME_WARPWARP = 3'd5;

wire colour = game[2];
wire warp   = (game == GAME_WARPWARP);
wire own    = (game == GAME_NAVARONE) || (game == GAME_KAITEI) || (game == GAME_SOS);   // boards nobody has drawings of

// ---------------------------------------------------------------- clocks

reg [4:0] div;   // 0-23: one CPU clock, three pixels
always @(posedge clk) div <= (div == 5'd23) ? 5'd0 : div + 1'd1;

assign ce_pix = (div[2:0] == 3'd7);
wire cpu_f1 = !pause && (div == 5'd2);
wire cpu_f2 = !pause && (div == 5'd12);

// ---------------------------------------------------------------- CPU

wire [15:0] cpu_a /* verilator public_flat_rd */;
wire  [7:0] cpu_dout /* verilator public_flat_rd */;
reg   [7:0] cpu_din;
wire        cpu_sync, cpu_wr_n, cpu_wait;
reg         cpu_ready;
reg         cpu_int;
reg         wdog_reset;
wire        cpu_reset = reset | wdog_reset;

cpu8080 cpu
(
	.clk(clk),
	.f1(cpu_f1),
	.f2(cpu_f2),
	.reset(cpu_reset),
	.a(cpu_a),
	.dout(cpu_dout),
	.din(cpu_din),
	.sync(cpu_sync),
	.wr_n(cpu_wr_n),
	.ready(cpu_ready),
	.waiting(cpu_wait),
	.irq(cpu_int),
	.inte()
);

// The status word is on the data bus during SYNC; bit 0 = interrupt acknowledge.
// IN and OUT need no decoding: the 8080 puts the port number on both halves of
// the address bus, so port 50 is seen as address 5050.
reg inta;
always @(posedge clk) if (cpu_sync) inta <= cpu_dout[0];

reg wr_n_d;
always @(posedge clk) wr_n_d <= cpu_wr_n;
wire wr /* verilator public_flat_rd */ = wr_n_d & ~cpu_wr_n;

// ---------------------------------------------------------------- decoding

// The Warp & Warp map is the Bomb Bee map with A13 and A15 swapped, which
// makes room for more program ROM.
wire a13 = warp ? cpu_a[15] : cpu_a[13];
wire a14 = cpu_a[14];

reg cs_ram, cs_vram, cs_char, cs_io;
always @(*) begin
	cs_ram  = 0;
	cs_vram = 0;
	cs_char = 0;
	cs_io   = 0;
	if (colour) begin
		case ({a14, a13})
			2'b01: cs_ram = 1;
			2'b10: if (cpu_a[11]) cs_char = 1; else cs_vram = 1;
			2'b11: cs_io = 1;
			default: ;
		endcase
	end
	else begin
		case (cpu_a[14:12])
			3'd2: cs_vram = 1;
			3'd3: cs_char = 1;
			3'd4: cs_ram  = 1;
			default: ;
		endcase
	end
end

// ---------------------------------------------------------------- memory

wire rom_wr_prg  = rom_wr & ~rom_addr[14];
wire rom_wr_char = rom_wr & (rom_addr[14:11] == 4'b1000);

wire  [7:0] prg_q, ram_q, vram_q, char_q;
wire  [7:0] vid_code, vid_attr, vid_char;
reg  [10:0] vid_addr;
wire [10:0] char_addr;

wire [13:0] prg_addr = {warp & cpu_a[13], cpu_a[12:0]};

dpram #(14) prg_rom
(
	.clk(clk),
	.a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr_prg), .a_dout(),
	.b_addr(prg_addr), .b_dout(prg_q)
);

dpram #(10) work_ram
(
	.clk(clk),
	.a_addr({cpu_a[9:8] & {2{colour}}, cpu_a[7:0]}), .a_din(cpu_dout), .a_we(wr & cs_ram), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

// Characters, and on the colour boards the colour RAM in the upper half.
wire [7:0] code_q, attr_q;
dpram #(10) code_ram
(
	.clk(clk),
	.a_addr(cpu_a[9:0]), .a_din(cpu_dout), .a_we(wr & cs_vram & ~(colour & cpu_a[10])), .a_dout(code_q),
	.b_addr(vid_addr[9:0]), .b_dout(vid_code)
);
dpram #(10) attr_ram
(
	.clk(clk),
	.a_addr(cpu_a[9:0]), .a_din(cpu_dout), .a_we(wr & cs_vram & colour & cpu_a[10]), .a_dout(attr_q),
	.b_addr(vid_addr[9:0]), .b_dout(vid_attr)
);
assign vram_q = (colour & cpu_a[10]) ? attr_q : code_q;

// The program can read the character ROM; some games check it.
dpram #(11) char_rom
(
	.clk(clk),
	.a_addr(rom_wr_char ? rom_addr[10:0] : cpu_a[10:0]), .a_din(rom_data), .a_we(rom_wr_char), .a_dout(char_q),
	.b_addr(char_addr), .b_dout(vid_char)
);

// ---------------------------------------------------------------- reads

reg [7:0] io_q;
always @(*) begin
	if (colour) case (cpu_a[5:4])
		2'd0: io_q = {7'd0, sw0[cpu_a[2:0]]};
		2'd1: io_q = vol;
		2'd2: io_q = {7'd0, dsw[cpu_a[2:0]]};
		default: io_q = 8'h00;
	endcase
	else case (cpu_a[1:0])
		2'd0: io_q = sw0;
		2'd1: io_q = sw1;
		2'd2: io_q = dsw;
		2'd3: io_q = vol;
	endcase
end

always @(posedge clk) begin
	if (inta)         cpu_din <= 8'hFF;       // RST 7
	else if (cs_ram)  cpu_din <= ram_q;
	else if (cs_vram) cpu_din <= vram_q;
	else if (cs_char) cpu_din <= char_q;
	else if (cs_io || (!colour && cpu_a[14:12] == 3'd5)) cpu_din <= io_q;
	else if (colour ? ({a14, a13} == 2'b00) : (cpu_a[14:13] == 2'b00)) cpu_din <= prg_q;
	else              cpu_din <= 8'h00;
end

// ---------------------------------------------------------------- registers

reg [7:0] ball_h, ball_v;
reg [7:0] latch;

wire wr_reg   = wr & (colour ? (cs_io && cpu_a[5:4] == 2'd0) : (cpu_a[14:12] == 3'd6));
wire wr_latch = wr & (colour ? (cs_io && cpu_a[5:4] == 2'd3) : (cpu_a[14:12] == 3'd7));
wire wr_music1= wr & colour & cs_io & (cpu_a[5:4] == 2'd1);
wire wr_music2= wr & colour & cs_io & (cpu_a[5:4] == 2'd2);
wire wr_sound = wr_reg & (cpu_a[1:0] == (colour ? 2'd2 : 2'd3));
wire wr_wdog  = wr_reg & colour & (cpu_a[1:0] == 2'd3);

always @(posedge clk) begin
	if (wr_reg && cpu_a[1:0] == 2'd0) ball_h <= cpu_dout;
	if (wr_reg && cpu_a[1:0] == 2'd1) ball_v <= cpu_dout;
	if (wr_latch) latch[cpu_a[2:0]] <= cpu_dout[0];
	if (cpu_reset) latch <= 0;
end

assign lamps      = latch[2:0];
wire   invert     = latch[5];        // black and white boards only
wire   ball_on    = latch[6];        // also enables the interrupt
assign coin_open  = latch[4];
assign flip_latch = latch[7];

// ---------------------------------------------------------------- timing

wire [8:0] h, v;
wire hbl, vbl, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hbl), .vblank(vbl), .hsync(hs), .vsync(vs)
);

// The board's line counter: 256-263 are V SYNC, 16-239 the picture. It steps at
// the start of H SYNC, pixel 304.
wire [8:0] nv      = (h < 9'd304) ? v : (v == 9'd263) ? 9'd0 : v + 1'd1;
wire [8:0] line    = (nv >= 9'd248) ? nv - 9'd248 : nv + 9'd16;
wire       v_sync  = line[8];

// The processor waits when it wants the video RAM or the character ROM while the
// picture is made (/WRQ): 96 pixels of each line and the lines outside the picture
// are free. Gee Bee also has one wait state for each use of its work RAM, READY
// from WAIT, from the schematics (sheet 8).
wire       fetch   = (h < 9'd272) ? (v < 9'd224) : (h >= 9'd368) && (nv < 9'd224);
always @(*) begin
	cpu_ready = 1;
	if (!own & (cs_vram | cs_char) & fetch) cpu_ready = 0;
	if (!own & !colour & cs_ram & ~cpu_wait) cpu_ready = 0;
end

// The interrupt comes when the beam leaves the last line of the ball. Only a ball
// at position 0 puts it at the vertical blanking. So the ball is always drawn before
// the program switches BALL ON off and on to acknowledge. A program that moves the
// ball below the beam gets a second interrupt in that frame.
// Warp & Warp samples the line of the ball at the end of H SYNC, Gee Bee does not.
// Navarone, Kaitei and SOS: at the start of the vertical blanking, as in MAME.
reg        ball_line, ball_line_d, vbl_d;
wire [7:0] ball_sum = ball_v + line[7:0];
wire [7:0] ball_top = 8'd0 - {3'd0, ball_t};
always @(posedge clk) begin
	if (!colour || (ce_pix && h == 9'd336)) ball_line <= ball_on && !v_sync && (ball_sum >= ball_top);
	ball_line_d <= ball_line;
	vbl_d       <= vbl;
	if (own ? (vbl & ~vbl_d) : (ball_line_d & ~ball_line)) cpu_int <= 1;
	if (!ball_on || cpu_reset) cpu_int <= 0;
end

// With that interrupt SOS needs up to 139 lines to switch BALL ON off and on again,
// which reaches into the picture. So for these three the drawn ball stays for 180
// lines after the bit goes off, and only disappears when a game really switches it
// off. It is not known what their boards do.
localparam [7:0] BALL_HOLD = 8'd180;
reg  [7:0] ball_hold;
wire       ball_show = own ? |ball_hold : ball_on;
always @(posedge clk) begin
	if (cpu_reset)    ball_hold <= 0;
	else if (ball_on) ball_hold <= BALL_HOLD;
	else if (ce_pix && !pause && h == 0 && |ball_hold) ball_hold <= ball_hold - 1'd1;
end

// Watchdog of the colour boards: 8 frames. The reset lasts for the next 8.
reg [3:0] wdog;
reg       v_sync_d;
always @(posedge clk) begin
	v_sync_d <= v_sync;
	if (v_sync_d & ~v_sync & ~pause) wdog <= wdog + 1'd1;
	if (wr_wdog | reset | ~colour) wdog <= 0;
	wdog_reset <= wdog[3];
end

// ---------------------------------------------------------------- picture
//
// The pixel at h,v is worked out during the 8 clocks before the next ce_pix.

wire [8:0] x = osd_flip ? 9'd271 - h : h;
wire [7:0] y = osd_flip ? 8'd223 - v[7:0] : v[7:0];

// The game's own cocktail flip turns the characters only; the game itself moves
// the ball.
wire [8:0] tx = flip_latch ? 9'd271 - x : x;
wire [7:0] ty = flip_latch ? 8'd223 - y : y;

// 34 columns from a 32 x 32 map: the outer two columns (score lines on the
// upright screen) come from the two rows that the picture doesn't use.
wire [5:0] col = tx[8:3] - 1'd1;
wire [4:0] row = ty[7:3] + 5'd2;
always @(posedge clk) vid_addr <= {1'b0, col[5] ? {4'd0, col[0], row} : {row, col[4:0]}};

assign char_addr = {vid_code, ty[2:0]};
wire dot = vid_char[~tx[2:0]];

// Ball
reg [4:0] ball_w, ball_t;
always @(*) case (game)
	GAME_KAITEI: begin ball_w = 5'd1; ball_t = 5'd16; end
	GAME_SOS:    begin ball_w = 5'd4; ball_t = 5'd2;  end
	default:     begin ball_w = 5'd4; ball_t = 5'd4;  end
endcase
wire [9:0] ball_dx = 10'd263 - {2'b00, ball_h} - {1'b0, x};     // 0 at the right edge
wire [8:0] ball_dy = 9'd239 - {1'b0, ball_v} - {1'b0, y};       // 0 at the bottom edge
wire ball = ball_show && (ball_dx < {5'd0, ball_w}) && (ball_dy < {4'd0, ball_t});

// Resistors of the colour boards, from the schematics (Warp & Warp sheet 3):
// 1.6k, 820 and 390 ohm into 150 ohm
function [7:0] dac3(input [2:0] n);
	case (n)
		3'd0: dac3 = 8'd0;
		3'd1: dac3 = 8'd35;
		3'd2: dac3 = 8'd69;
		3'd3: dac3 = 8'd105;
		3'd4: dac3 = 8'd146;
		3'd5: dac3 = 8'd181;
		3'd6: dac3 = 8'd215;
		3'd7: dac3 = 8'd250;
	endcase
endfunction
function [7:0] dac2(input [1:0] n);
	case (n)
		2'd0: dac2 = 8'd0;
		2'd1: dac2 = 8'd73;
		2'd2: dac2 = 8'd154;
		2'd3: dac2 = 8'd228;
	endcase
endfunction

// Upright picture coordinates for the film
wire [23:0] film_rgb;
overlay overlay
(
	.enable(film && (game == GAME_GEEBEE || game == GAME_NAVARONE)),
	.navarone(game == GAME_NAVARONE),
	.px(8'd223 - y), .py(x), .film(film_rgb)
);

wire lit = dot ^ invert;
wire [23:0] half_film = {1'b0, film_rgb[23:17], 1'b0, film_rgb[15:9], 1'b0, film_rgb[7:1]};

reg [23:0] pixel;
always @(*) begin
	if (colour) begin
		pixel = dot ? {dac3(vid_attr[2:0]), dac3(vid_attr[5:3]), dac2(vid_attr[7:6])} : 24'h000000;
		if (ball) pixel = 24'hFFFFFF;
	end
	else case (game)
		GAME_NAVARONE: pixel = (lit | ball) ? film_rgb : 24'h000000;
		GAME_SOS:      pixel = (~lit | ball) ? 24'hFFFFFF : 24'h000000;
		GAME_KAITEI: begin
			pixel = !lit ? 24'h000000 : mono ? 24'hFFFFFF : vid_code[7] ? 24'h00FF00 : 24'h00FFFF;
			if (ball) pixel = mono ? 24'hFFFFFF : 24'hFF0000;
		end
		default: begin
			pixel = !lit ? 24'h000000 : vid_code[7] ? half_film : film_rgb;
			if (ball) pixel = film_rgb;
		end
	endcase
end

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hbl | vbl) ? 24'h000000 : pixel;
	hblank <= hbl;
	vblank <= vbl;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

sound sound
(
	.clk(clk), .reset(cpu_reset), .pause(pause), .colour(colour), .loud(game == GAME_BOMBBEE), .line(line[6:0]),
	.sound_wr(wr_sound), .music1_wr(wr_music1), .music2_wr(wr_music2),
	.din(cpu_dout), .audio(audio)
);

endmodule
