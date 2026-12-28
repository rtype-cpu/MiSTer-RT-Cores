//============================================================================
//  Data East 18 Holes Pro Golf boards GGM-01 (DE-0086) and GGM-02 (DE-0087)
//
//  6502 at 1.324 MHz with scrambled opcodes, 6502 at 441 kHz with two
//  AY-3-8910, a scrolling map of 128 x 32 characters and a 256 x 256 bitmap
//  with three planes over it.
//
//  Memory map, colours and clocks are documented by the BSD-3-Clause driver
//  progolf.cpp (Angelo Salese, Roberto Zandona', and the board notes by Guru).
//  Where this core reads the board differently, README tells why.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module progolf_board
(
	input             clk,          // 42.38 MHz, 4 x the 10.595 MHz crystal
	input             reset,
	input             pause,

	input             cpu6,         // the version with the DECO CPU-6 module

	// Program B000-FFFF at 0000, sound program at 5000, characters at 6000, colours at 9000
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] p1,           // start, -, -, fire, down, up, right, left
	input       [7:0] p2,
	input       [1:0] coin,         // both together: service credit
	input       [7:0] dsw1,
	input       [7:0] dsw2,

	input             osd_flip,
	input             short_frame,
	input             narrow,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio

`ifdef VERILATOR
	, output dbg_stop, output dbg_ce, output dbg_we, output [15:0] dbg_ab, output [7:0] dbg_do, output [7:0] dbg_di
	, output snd_ce, output snd_we, output [15:0] snd_ab, output [7:0] snd_do
	, input rep_en, input rep_vbl
`endif
);

// ---------------------------------------------------------------- clocks

`ifdef SIM_FAST
localparam STEP = 2;   // simulation with half of the clocks
`else
localparam STEP = 1;
`endif
reg [4:0] div  = 5'd31;    // one clock of the main CPU, four dots
reg [6:0] sdiv = 7'd95;    // one clock of the sound CPU
always @(posedge clk) begin
	div  <= div + STEP[4:0];
	if (~stop) sdiv <= (sdiv == 7'd95) ? STEP[6:0] - 1'd1 : sdiv + STEP[6:0];
end

assign ce_pix = &div[2:0];
wire   cpu_ce = &div & ~stop;
wire   s_ce   = (sdiv == 7'd95) & ~stop;

// Pause starts and ends at one place of the picture, so the program goes on as if nothing had been
reg  stop = 0;
wire mark;
always @(posedge clk) if (ce_pix & mark) stop <= pause;

// ---------------------------------------------------------------- main CPU

wire [15:0] cpu_a;
wire  [7:0] cpu_dout;
reg   [7:0] cpu_din;
reg         cpu_a0;       // address line 0 of the byte in cpu_din
wire        cpu_we;
reg         coin_nmi;

// First version: D5 and D6 of the opcodes are swapped (as in the DECO 222).
// CPU-6 module: a rotation of D4-D7, at odd addresses only. In addition its program has
// opcodes x7 and xB, which the 6502 doesn't know, at the three places where the first
// version has LDA abs,X (BD) and at the three where it has BEQ (F0). Nothing else differs.
wire [7:0] op6 = cpu_a0 ? {cpu_din[6], cpu_din[4], cpu_din[7], cpu_din[5], cpu_din[3:0]} : cpu_din;
reg  [7:0] opcode;
always @(*) begin
	if (~cpu6)                  opcode = {cpu_din[7], cpu_din[5], cpu_din[6], cpu_din[4:0]};
	else if (op6[3:0] == 4'h7)  opcode = 8'hBD;
	else if (op6[3:0] == 4'hB)  opcode = 8'hF0;
	else                        opcode = op6;
end

cpu6502 cpu
(
	.clk(clk), .reset(reset),
	.AB(cpu_a), .DI(cpu_din), .OP(opcode), .DO(cpu_dout), .WE(cpu_we),
	.IRQ(1'b0), .NMI(coin_nmi), .RDY(cpu_ce)
);

wire wr = cpu_ce & cpu_we;

wire cs_ram  = cpu_a[15:13] < 3'd3;                       // 0000-5FFF
wire cs_bmp  = cpu_a[15:13] == 3'd3;                      // 6000-7FFF
wire cs_map  = cpu_a[15:12] == 4'h8;
wire cs_io   = cpu_a[15:12] == 4'h9;
wire cs_rom  = cpu_a[15:12] >= 4'hB;
wire [2:0] io = cpu_a[11:9];

// ---------------------------------------------------------------- registers

reg  [6:0] bank;        // 6:4 character ROM instead of the map, 2:0 planes of the bitmap
reg  [9:0] scroll;
reg        flip;
reg  [7:0] sound_latch;
reg        sound_irq;
wire       sound_ack;
reg  [1:0] coin_d;

always @(posedge clk) begin
	coin_d <= coin;
	if (|(coin & ~coin_d)) coin_nmi <= 1;

	if (wr & cs_io) case (io)
		3'd0: bank         <= cpu_dout[6:0];
		3'd1: scroll[9:8]  <= cpu_dout[1:0];
		3'd2: scroll[7:0]  <= cpu_dout;
		3'd3: flip         <= cpu_dout[0];
		3'd5: {sound_irq, sound_latch} <= {1'b1, cpu_dout};
		3'd7: coin_nmi     <= 0;
		default: ;
	endcase
	if (sound_ack) sound_irq <= 0;

	if (reset) begin
		bank        <= 0;
		scroll      <= 0;
		flip        <= 0;
		sound_irq   <= 0;
		sound_latch <= 0;
		coin_nmi    <= 0;
	end
end

// ---------------------------------------------------------------- memory

wire  [7:0] prg_q, ram_q, map_q, chr_q, tile;
wire [23:0] bmp_q, bmp_dots, tile_dots;
wire [12:0] bmp_addr;
wire [11:0] map_addr;
wire [10:0] tile_addr;

wire dl_prg = rom_wr && rom_addr[15:12] < 4'd5;
wire dl_snd = rom_wr && rom_addr[15:12] == 4'd5;
wire dl_chr = rom_wr && rom_addr[15:12] >= 4'd6 && rom_addr[15:12] < 4'd9;
wire dl_pal = rom_wr && rom_addr[15:4] == 12'h900;

dpram #(15) prg_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(dl_prg), .a_dout(),
	.b_addr(cpu_a[14:0] - 15'h3000), .b_dout(prg_q)
);

dpram #(15) work_ram
(
	.clk(clk),
	.a_addr(cpu_a[14:0]), .a_din(cpu_dout), .a_we(wr & cs_ram), .a_dout(ram_q),
	.b_addr(15'd0), .b_dout()
);

dpram #(12) map_ram
(
	.clk(clk),
	.a_addr(cpu_a[11:0]), .a_din(cpu_dout), .a_we(wr & cs_map), .a_dout(map_q),
	.b_addr(map_addr), .b_dout(tile)
);

// One write goes to all selected planes. With none selected, all three are cleared.
// Each character ROM is a plane: 0000-07FF for the map, all of it for the CPU.
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : plane
	dpram #(13) bitmap
	(
		.clk(clk),
		.a_addr(cpu_a[12:0]), .a_din(cpu_dout & {8{|bank[2:0]}}),
		.a_we(wr & cs_bmp & (bank[i] | ~|bank[2:0])), .a_dout(bmp_q[8*i +: 8]),
		.b_addr(bmp_addr), .b_dout(bmp_dots[8*i +: 8])
	);
end endgenerate

// The character ROMs have one port more than a block RAM: loading and the CPU share one.
wire [23:0] chr_all;
generate for (i = 0; i < 3; i = i + 1) begin : chars
	dpram #(12) rom
	(
		.clk(clk),
		.a_addr(dl_chr ? rom_addr[11:0] : cpu_a[11:0]), .a_din(rom_data),
		.a_we(dl_chr && rom_addr[13:12] == 2'd2 + i[1:0]), .a_dout(chr_all[8*i +: 8]),
		.b_addr({1'b0, tile_addr}), .b_dout(tile_dots[8*i +: 8])
	);
end endgenerate

// ---------------------------------------------------------------- reads

wire crt_vbl;
`ifdef VERILATOR
wire vbl_read = rep_en ? rep_vbl : crt_vbl;     // can be replayed from a log
`else
wire vbl_read = crt_vbl;
`endif

// Bits 4 and 5 put a character ROM into the half of the map that bit 6 names
wire map_rom = |bank[5:4] && (cpu_a[11] == bank[6]);
assign chr_q = chr_all[8*(bank[5:4] - 2'd1) +: 8];

always @(posedge clk) if (cpu_ce) begin
	cpu_a0  <= cpu_a[0];
	cpu_din <= 8'h00;
	if (cs_ram) cpu_din <= ram_q;
	if (cs_bmp) cpu_din <= (bmp_q[7:0] & {8{bank[0]}}) | (bmp_q[15:8] & {8{bank[1]}}) | (bmp_q[23:16] & {8{bank[2]}});
	if (cs_map) cpu_din <= map_rom ? chr_q : map_q;
	if (cs_rom) cpu_din <= prg_q;
	if (cs_io) case (io)
		3'd0: cpu_din <= {coin, 6'd0};
		3'd1: cpu_din <= p1;
		3'd2: cpu_din <= p2;
		3'd3: cpu_din <= {vbl_read, 7'd0};
		3'd4: cpu_din <= dsw1;
		3'd5: cpu_din <= dsw2;
		default: ;
	endcase
end

// ---------------------------------------------------------------- picture

wire  [2:0] dot;
wire [13:0] ma;
wire  [4:0] ra;
wire hbl, hs, vs;

crtc6845 crtc
(
	.clk(clk), .ce_dot(ce_pix),
	.wr(wr & cs_io & (io == 3'd4)), .rs(cpu_a[0]), .din(cpu_dout),
	.h_adj(h_adj), .v_adj(v_adj), .short_frame(short_frame), .narrow(narrow),
	.dot(dot), .ma(ma), .ra(ra), .hblank(hbl), .vblank(crt_vbl), .mark(mark), .hsync(hs), .vsync(vs)
);

// x and y count in the direction of the memory. The beam runs from high to low x.
// Turned by the program (cocktail table, player 2) the map is 7 dots further: the program
// takes just that off the scroll position.
wire       turn = flip ^ osd_flip;
wire [7:0] x    = {ma[4:0], dot} ^ {8{~turn}};
wire [7:0] y    = {ma[9:5], ra[2:0]} ^ {8{turn}};
wire [9:0] mx   = {2'd0, x} + scroll - (flip ? 10'd7 : 10'd0);

// Everything for the dot is read in the 8 clocks before the next ce_pix
assign bmp_addr  = {x[7:3], y};
assign map_addr  = {mx[9:3], y[7:3]};
assign tile_addr = {tile, y[2:0]};

wire [2:0] bmp_pen  = {bmp_dots[8'd16 + x[2:0]],  bmp_dots[8'd8 + x[2:0]],  bmp_dots[{2'd0, x[2:0]}]};
wire [2:0] tile_pen = {tile_dots[8'd16 + mx[2:0]], tile_dots[8'd8 + mx[2:0]], tile_dots[{2'd0, mx[2:0]}]};
wire [3:0] pen      = |bmp_pen ? {1'b0, bmp_pen} : {1'b1, tile_pen};

wire [7:0] colour;
dpram #(4) colour_prom
(
	.clk(clk),
	.a_addr(rom_addr[3:0]), .a_din(rom_data), .a_we(dl_pal), .a_dout(),
	.b_addr(pen), .b_dout(colour)
);

// 1k, 470 and 220 ohm, blue without the first
function [7:0] level(input [2:0] b);
	level = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hbl | crt_vbl) ? 24'd0 : {level(colour[2:0]), level(colour[5:3]), level({colour[7:6], 1'b0})};
	hblank <= hbl;
	vblank <= crt_vbl;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound CPU

wire [15:0] s_a;
wire  [7:0] s_dout, s_ram_q, s_rom_q, ay1_q, ay2_q;
reg   [7:0] s_din;
wire        s_we;

cpu6502 sound_cpu
(
	.clk(clk), .reset(reset),
	.AB(s_a), .DI(s_din), .OP(s_din), .DO(s_dout), .WE(s_we),
	.IRQ(sound_irq), .NMI(1'b0), .RDY(s_ce)
);

wire s_wr = s_ce & s_we;
assign sound_ack = s_wr && s_a[15:12] == 4'h8;

dpram #(12) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(dl_snd), .a_dout(),
	.b_addr(s_a[11:0]), .b_dout(s_rom_q)
);

dpram #(10) sound_ram
(
	.clk(clk),
	.a_addr(s_a[9:0]), .a_din(s_dout), .a_we(s_wr && s_a[15:12] == 4'h0), .a_dout(s_ram_q),
	.b_addr(10'd0), .b_dout()
);

always @(posedge clk) if (s_ce) begin
	case (s_a[15:12])
		4'h0:    s_din <= s_ram_q;
		4'h4:    s_din <= ay1_q;
		4'h6:    s_din <= ay2_q;
		4'h8:    s_din <= sound_latch;
		4'hF:    s_din <= s_rom_q;
		default: s_din <= 8'h00;
	endcase
end

// ---------------------------------------------------------------- sound chips

wire [9:0] ay1, ay2;
wire       ay_ce = &div & ~stop;

jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) chip1
(
	.rst_n(~reset), .clk(clk), .clk_en(ay_ce), .sel(1'b1),
	.bdir(s_wr && s_a[15:13] == 3'd2), .bc1(s_a[15:12] == 4'h5 ? s_wr : ~s_we && s_a[15:12] == 4'h4),
	.din(s_dout), .dout(ay1_q), .sound(ay1), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) chip2
(
	.rst_n(~reset), .clk(clk), .clk_en(ay_ce), .sel(1'b1),
	.bdir(s_wr && s_a[15:13] == 3'd3), .bc1(s_a[15:12] == 4'h7 ? s_wr : ~s_we && s_a[15:12] == 4'h6),
	.din(s_dout), .dout(ay2_q), .sound(ay2), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The mean of 16 clocks of the chips: a tone of period 0 or 1 lies above hearing and would come back
// as a whistle when the sound is sampled for the output. The mean takes exactly that tone out.
wire [10:0] mix = ay1 + ay2;
reg  [10:0] past[16];
reg   [3:0] past_n = 0;
reg  [14:0] sum = 0;
always @(posedge clk) begin
	if (ay_ce) begin
		past[past_n] <= mix;
		past_n       <= past_n + 1'd1;
		sum          <= sum + mix - past[past_n];
	end
	if (reset) begin
		sum <= 0;
		for (int k = 0; k < 16; k = k + 1) past[k] <= 0;
	end
end
assign audio = {1'b0, sum};

`ifdef VERILATOR
assign dbg_stop = stop;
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
