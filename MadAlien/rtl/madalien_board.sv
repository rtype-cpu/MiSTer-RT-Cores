//============================================================================
//  Data East Mad Alien boards: CPU board DE-0048B, DSP-1 (DE-0044), BACK
//  CONTROLLER (DE-0045), ROM I/O BOARD (DE-0046) and SOUND BOARD (DE-0047)
//
//  6502 at 1.324 MHz, 6502 at 500 kHz with an AY-3-8910 and the analog sound,
//  a map of 32 x 32 characters in RAM, the two edges of the road, headlight
//  and tunnel lighting.
//
//  Written from the schematics in the Mad Alien shop manual. The CPU board is
//  not in it; its decoding, and the layout of the pictures in the ROMs, are
//  documented by the GPL-2.0-or-later driver madalien.cpp (Norbert Kehrer).
//  Where this core reads the board differently, README tells why.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The frame bit at 9001 is the vertical sync, from the schematics in the manual; this differs
// from MAME, which gives the blanking.
module madalien_board
(
	input             clk,          // 42.38 MHz, 4 x the 10.595 MHz crystal
	input             reset,
	input             pause,

	// Program A000-FFFF at 0000, sound program at 6000, headlight 6800, map 6C00,
	// road 7000, shift table 8000, colours 8800
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] p1,           // low active: -, start 2, start 1, fire, down, up, left, right
	input       [4:0] p2,
	input             coin,         // high while the coin or service switch is closed
	input       [6:0] dsw,

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input             fast,         // added: 59.5 pictures a second in place of 54.7
	input       [1:0] short_mode,   // added: shorter picture, 1 for 6%, 2 for 12%

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output     [15:0] audio

`ifdef VERILATOR
	, output dbg_ce, output dbg_we, output [15:0] dbg_ab, output [7:0] dbg_do, output [7:0] dbg_di
	, output snd_ce, output snd_we, output [15:0] snd_ab, output [7:0] snd_do
	, input rep_en, input rep_vbl, input mame_mix
	, input latch_en, input [7:0] latch_in, input latch2_en, input [7:0] latch2_in
`endif
);

// ---------------------------------------------------------------- clocks

`ifdef SIM_FAST
localparam STEP = 2;   // simulation with half of the clocks
`else
localparam STEP = 1;
`endif
reg  [4:0] div = 5'd31;    // one clock of the main CPU, four dots
always @(posedge clk) div <= div + STEP[4:0];

wire   ce_dot = &div[2:0];
// A pause lasts whole pictures and begins and ends at the same dot: the program doesn't notice it
wire tick, quick;
reg  halt = 0;
always @(posedge clk) if (reset) halt <= 0; else if (tick) halt <= pause;
wire   cpu_ce = &div & ~halt;

// The sound board has its own 4 MHz crystal
reg [11:0] frac = 0;
reg  [2:0] sdiv = 0;
reg        ce_4m = 0;
always @(posedge clk) if (~halt) begin
	ce_4m <= 0;
	if (frac >= 12'd2119 - STEP[11:0] * 12'd200) begin
		frac  <= frac + STEP[11:0] * 12'd200 - 12'd2119;
		ce_4m <= 1;
	end
	else frac <= frac + STEP[11:0] * 12'd200;
	if (ce_4m) sdiv <= sdiv + 1'd1;
end
wire s_ce  = ce_4m & (&sdiv) & ~halt;         // 500 kHz
wire ay_ce = ce_4m & (&sdiv[1:0]) & ~halt;    // 1 MHz

// ---------------------------------------------------------------- main CPU

// The program looks at the coin switch twice in 8 ms. A press lasts at least 50 ms here (added), and one that
// comes during a pause counts afterwards.
reg        coin_seen = 0, coin_in = 0;
reg [15:0] coin_len = 0;
always @(posedge clk) begin
	if (coin) coin_seen <= 1;
	if (~halt) begin
		if (coin | coin_seen) coin_in <= 1;
		else if (&coin_len)   coin_in <= 0;
		coin_seen <= 0;
		if (~coin_in) coin_len <= 0;
		else if (cpu_ce && ~&coin_len) coin_len <= coin_len + 1'd1;
	end
	if (reset) {coin_seen, coin_in} <= 0;
end

wire [15:0] cpu_a;
wire  [7:0] cpu_dout;
reg   [7:0] cpu_din;
wire        cpu_we;

cpu6502 cpu
(
	.clk(clk), .reset(reset),
	.AB(cpu_a), .DI(cpu_din), .OP(cpu_din), .DO(cpu_dout), .WE(cpu_we),
	.IRQ(1'b0), .NMI(coin_in), .RDY(cpu_ce)
);

wire wr = cpu_ce & cpu_we;

wire cs_ram = cpu_a[15:10] == 6'd0;                   // 0000-03FF
wire cs_vid = cpu_a[15:11] == 5'b01100;               // 6000-67FF
wire cs_chr = cpu_a[15:13] == 3'd3 && ~cs_vid;        // 6800-7FFF
wire cs_io  = cpu_a[15:12] == 4'h8 && ~cpu_a[3];      // 8xx0-8xx7
wire cs_bg  = cpu_a[15:11] == 5'b10000 && cpu_a[3];   // 8008-800F, not at 8800
wire cs_in  = cpu_a[15:12] == 4'h9;
wire cs_rom = cpu_a[15:12] >= 4'hA;
wire [2:0] io = cpu_a[2:0];

// ---------------------------------------------------------------- registers

reg        invert;                 // 8004: turns the picture if the cabinet switch allows it
reg  [2:0] shift_hi;
reg  [7:0] shift_lo;
reg  [3:0] flags;                  // headlight, light everywhere, second colours, other map
reg  [7:0] light_pos, scroll;
reg  [6:0] edge1, edge2;
reg  [7:0] to_sound, from_sound;
reg        sound_irq;
wire       sound_ack;

always @(posedge clk) begin
	if (sound_ack) sound_irq <= 0;
	if (wr & cs_io) case (io)
		3'd4: invert <= cpu_dout[0];
		3'd6: {sound_irq, to_sound} <= {1'b1, cpu_dout};
		default: ;                 // 8005: eight outputs that nothing is connected to
	endcase
	if (wr & cs_bg) case (io)
		3'd0: shift_hi  <= cpu_dout[2:0];
		3'd1: shift_lo  <= cpu_dout;
		3'd3: flags     <= cpu_dout[3:0];
		3'd4: light_pos <= cpu_dout;
		3'd5: edge1     <= cpu_dout[6:0];
		3'd6: edge2     <= cpu_dout[6:0];
		3'd7: scroll    <= cpu_dout;
		default: ;
	endcase
	if (reset) {sound_irq, to_sound, invert, shift_hi, shift_lo, flags, light_pos, edge1, edge2, scroll} <= 0;
end

// ---------------------------------------------------------------- memory

wire  [7:0] prg_q, ram_q, vid_q, sh_q, tile;
wire [23:0] chr_all, chr_dots;
wire  [9:0] tile_addr;
wire [10:0] chr_addr;

wire dl_prg  = rom_wr && rom_addr[15:13] < 3'd3;
wire dl_snd  = rom_wr && rom_addr[15:11] == 5'b01100;
wire dl_head = rom_wr && rom_addr[15:10] == 6'h1A;
wire dl_map  = rom_wr && rom_addr[15:10] == 6'h1B;
wire dl_road = rom_wr && rom_addr[15:12] == 4'h7;
wire dl_sh   = rom_wr && rom_addr[15:11] == 5'b10000;
wire dl_pal  = rom_wr && rom_addr[15:5] == 11'h440;

dpram #(15) prg_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(dl_prg), .a_dout(),
	.b_addr(cpu_a[14:0] - 15'h2000), .b_dout(prg_q)
);

dpram #(10) work_ram
(
	.clk(clk),
	.a_addr(cpu_a[9:0]), .a_din(cpu_dout), .a_we(wr & cs_ram), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

dpram #(11) video_ram
(
	.clk(clk),
	.a_addr(cpu_a[10:0]), .a_din(cpu_dout), .a_we(wr & cs_vid), .a_dout(vid_q),
	.b_addr({1'b0, tile_addr}), .b_dout(tile)
);

genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : plane     // 6800, 7000, 7800
	dpram #(11) char_ram
	(
		.clk(clk),
		.a_addr(cpu_a[10:0]), .a_din(cpu_dout), .a_we(wr & cs_chr & (cpu_a[12:11] == i + 1)),
		.a_dout(chr_all[8*i +: 8]),
		.b_addr(chr_addr), .b_dout(chr_dots[8*i +: 8])
	);
end endgenerate

// PROM 5C moves a byte by 0 to 7 dots; the second address gives the mirror image of it
wire  [7:0] lo_rev = {shift_lo[0], shift_lo[1], shift_lo[2], shift_lo[3], shift_lo[4], shift_lo[5], shift_lo[6], shift_lo[7]};
wire [10:0] sh_a   = cpu_a[0] ? {~shift_hi, lo_rev} : {shift_hi, shift_lo};
wire  [7:0] sh_out = cpu_a[0] ? {1'b0, sh_q[0], sh_q[1], sh_q[2], sh_q[3], sh_q[4], sh_q[5], sh_q[6]} : sh_q;

dpram #(11) shift_rom
(
	.clk(clk),
	.a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(dl_sh), .a_dout(),
	.b_addr(sh_a), .b_dout(sh_q)
);

// ---------------------------------------------------------------- reads

// Bit 7 of the switches: the only signal of the frame that goes to the CPU board is VSYNC
wire hs, vs;
`ifdef VERILATOR
wire vbl_read = rep_en ? rep_vbl : vs;           // can be replayed from a log
wire [7:0] latch2_read = latch2_en ? latch2_in : from_sound;
wire [7:0] latch_read  = latch_en ? latch_in : to_sound;
`else
wire vbl_read = vs;
wire [7:0] latch2_read = from_sound;
wire [7:0] latch_read  = to_sound;
`endif

always @(posedge clk) if (cpu_ce) begin
	cpu_din <= 8'h00;
	if (cs_ram) cpu_din <= ram_q;
	if (cs_vid) cpu_din <= vid_q;
	if (cs_chr) cpu_din <= chr_all[8*(cpu_a[12:11] - 2'd1) +: 8];
	if (cs_io && io == 3'd6)         cpu_din <= latch2_read;
	if (cs_bg && io[2:1] == 2'd0)    cpu_din <= sh_out;
	if (cs_in) case (cpu_a[3:0])
		4'd0: cpu_din <= p1;
		4'd1: cpu_din <= {vbl_read, dsw};
		4'd2: cpu_din <= {~coin_in, 2'b11, p2};
		default: ;
	endcase
	if (cs_rom) cpu_din <= prg_q;
end

// ---------------------------------------------------------------- picture

wire  [2:0] dot;
wire [13:0] ma;
wire  [4:0] ra;
wire hbl, vbl, hs_out, vs_out;

crtc6845 crtc
(
	.clk(clk), .ce_dot(ce_dot),
	.wr(wr & cs_io & (io[2:1] == 2'd0)), .rs(cpu_a[0]), .din(cpu_dout),
	.h_adj(h_adj), .v_adj(v_adj), .fast(fast),
	.dot(dot), .ma(ma), .ra(ra), .hblank(hbl), .vblank(vbl), .tick(tick), .quick(quick), .hsync(hs), .vsync(vs),
	.hsync_out(hs_out), .vsync_out(vs_out)
);

// Everything for the dot is read in the 8 clocks before the next ce_dot
wire       turn = (invert & dsw[6]) ^ osd_flip;
wire [7:0] x    = {ma[4:0], dot} ^ {8{turn}};
wire [7:0] y    = {ma[9:5], ra[2:0]} ^ {8{turn}};

// Characters
assign tile_addr = {~x[7:3], y[7:3]};
assign chr_addr  = {tile, y[2:0]};
wire [2:0] chr_pen = {chr_dots[{2'd2, ~x[2:0]}], chr_dots[{2'd1, ~x[2:0]}], chr_dots[{2'd0, ~x[2:0]}]};

// Edges of the road: y 0-127 has the first, 128-255 the mirror image of the second. Where the
// adder overflows the road begins.
wire [7:0] ry   = {1'b0, y[7] ? ~y[6:0] : y[6:0]} + (y[7] ? edge2 : edge1);
wire [8:0] rx   = {1'b0, x} - {1'b0, scroll[7:2], 2'b00};
wire       part = scroll[0] ^ (scroll[1] & rx[8]);          // 0 outside, 1 in the tunnel

wire  [7:0] road_code;
wire  [9:0] road_addr = {road_code[3:0], ~rx[3:2], ry[3:0]};
wire [23:0] road_dots;
dpram #(10) map_rom
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(dl_map), .a_dout(),
	.b_addr({flags[3], part, y[7], ~rx[7:4], ry[6:4]}), .b_dout(road_code)
);
generate for (i = 0; i < 3; i = i + 1) begin : road
	dpram #(10) rom
	(
		.clk(clk),
		.a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(dl_road && rom_addr[11:10] == i), .a_dout(),
		.b_addr(road_addr), .b_dout(road_dots[8*i +: 8])
	);
end endgenerate
wire [1:0] rb       = ~rx[1:0];
wire [2:0] road_raw = ry[7] ? 3'd0 : {road_dots[5'd16 + rb], road_dots[5'd8 + rb], road_dots[{3'd0, rb}]};
wire [2:0] road_pen = flags[2] ? {road_raw[1], road_raw[2], road_raw[0]} : road_raw;

// Headlight: 128 x 64 dots, the lower half is the mirror image
wire [7:0] hy = y + light_pos;
wire [7:0] head_dots;
dpram #(10) head_rom
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(dl_head), .a_dout(),
	.b_addr({hy[5:0] ^ {6{hy[6]}}, ~x[6:3]}), .b_dout(head_dots)
);
wire head = flags[0] & ~x[7] & ~hy[7] & head_dots[~x[2:0]];
wire lit  = ~part | flags[1] | head;

wire [7:0] colour;
dpram #(5) colour_prom
(
	.clk(clk),
	.a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(dl_pal), .a_dout(),
	.b_addr(|chr_pen ? {1'b1, lit, chr_pen} : {1'b0, lit, road_pen}), .b_dout(colour)
);

function [7:0] level(input [1:0] b);
	level = {b[1], b[1], {6{b[0]}}};
endfunction

reg [23:0] rgb_b;
reg        hblank_b = 1, vblank_b = 1, hsync_b = 0, vsync_b = 0;
always @(posedge clk) if (ce_dot) begin
	rgb_b    <= (hbl | vbl) ? 24'd0 : {level(colour[1:0]), level(colour[3:2]), level(colour[5:4])};
	hblank_b <= hbl;
	vblank_b <= vbl;
	hsync_b  <= hs_out;
	vsync_b  <= vs_out;
end

short_picture short_picture
(
	.clk(clk), .mode(short_mode), .fast(quick),
	.ce_in(ce_dot), .rgb_in(rgb_b), .hblank_in(hblank_b), .vblank_in(vblank_b), .hsync_in(hsync_b), .vsync_in(vsync_b),
	.ce_out(ce_pix), .rgb_out(rgb), .hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);

// ---------------------------------------------------------------- sound CPU

wire [15:0] s_a;
wire  [7:0] s_dout, s_ram_q, s_rom_q;
reg   [7:0] s_din, plug[4];
wire        s_we;

cpu6502 sound_cpu
(
	.clk(clk), .reset(reset),
	.AB(s_a), .DI(s_din), .OP(s_din), .DO(s_dout), .WE(s_we),
	.IRQ(sound_irq), .NMI(vs & ~halt), .RDY(s_ce)
);

wire s_wr   = s_ce & s_we;
wire s_low  = s_a[15:13] == 3'd0;
wire s_plug = s_a[15:13] == 3'd3;          // socket 4L with a small sealed board
wire s_io   = s_a[15:13] == 3'd4;
assign sound_ack = s_ce & ~s_we & s_io & (s_a[1:0] == 2'd0);

dpram #(11) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(dl_snd), .a_dout(),
	.b_addr(s_a[10:0]), .b_dout(s_rom_q)
);

dpram #(10) sound_ram
(
	.clk(clk),
	.a_addr(s_a[9:0]), .a_din(s_dout), .a_we(s_wr & s_low), .a_dout(s_ram_q),
	.b_addr(10'd0), .b_dout()
);

always @(posedge clk) begin
	if (s_wr & s_plug) plug[s_a[1:0]] <= s_dout;
	if (s_wr && s_io && s_a[1:0] == 2'd2) from_sound <= s_dout;
	if (reset) from_sound <= 0;
	if (s_ce) begin
		s_din <= 8'h00;
		if (s_low)                       s_din <= s_ram_q;
		if (s_plug)                      s_din <= plug[s_a[1:0]];
		if (s_io && s_a[1:0] == 2'd0)    s_din <= latch_read;
		if (s_a[15:11] == 5'h1F)         s_din <= s_rom_q;
	end
end

// ---------------------------------------------------------------- sound chip and analog part

wire [7:0] ay_a, ay_b, ay_c, pa, pb;
wire       pa_oe, pb_oe;

jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) psg
(
	.rst_n(~reset), .clk(clk), .clk_en(ay_ce), .sel(1'b1),
	.bdir(s_wr & s_io & ~s_a[1]), .bc1(s_wr & ~s_a[0]),
	.din(s_dout), .dout(), .sound(), .A(ay_a), .B(ay_b), .C(ay_c), .sample(),
	.IOA_in(8'hFF), .IOA_out(pa), .IOA_oe(pa_oe), .IOB_in(8'hFF), .IOB_out(pb), .IOB_oe(pb_oe)
);

madalien_sound analog
(
	.clk(clk), .ce_4m(ce_4m & ~halt), .reset(reset),
	.a(ay_a), .b(ay_b), .c(ay_c),
	.pa(pa_oe ? pa : 8'hFF), .pb(pb_oe ? pb : 8'hFF),
`ifdef VERILATOR
	.mame_mix(mame_mix),
`else
	.mame_mix(1'b0),
`endif
	.audio(audio)
);

`ifdef VERILATOR
assign dbg_ce = cpu_ce;
assign dbg_we = cpu_we;
assign dbg_ab = cpu_a;
assign dbg_do = cpu_dout;
assign dbg_di = cpu_din;
assign snd_ce = s_ce;
assign snd_we = s_we;
assign snd_ab = s_a;
assign snd_do = s_dout;
`endif

endmodule
