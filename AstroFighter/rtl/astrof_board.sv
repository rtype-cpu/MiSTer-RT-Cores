//============================================================================
//  Data East Astro Fighter board
//
//  6502 at 662 kHz, a 256 x 256 one bit picture with a colour for every 8 x 2
//  pixels, discrete sound.
//
//  Three versions of the board:
//    0  Astro Fighter and its copies
//    1  Space Fighter Mark II, Saturn: Space Fighter 3D
//    2  Tomahawk 777
//
//  Memory maps, protection and colours are documented by the BSD-3-Clause driver
//  astrof.cpp (Lee Taylor and others). Timing: Gremlin schematic 800-3014.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module astrof_board
(
	input             clk,          // 42.38 MHz, 4 x the 10.595 MHz crystal
	input             reset,
	input             pause,

	input       [1:0] game,         // see the GAME_ constants
	input             copy_prot,    // the copies answer at A003 and A004
	input             coin_toggle,  // A004 changes at every read instead of every 257th
	input             scrambled,    // program goes through the table at 4000

	// Program C000-FFFF at 0000-3FFF, descrambling table 4000-40FF, colours 4100-411F
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,          // A000
	input       [6:0] dsw,          // A001, bit 7 is the vertical blanking
	input             cocktail,     // lets the program turn the picture
	input             nmi,          // coin
	output            flip_latch,
	input       [1:0] prom_mod,     // wire on the colour PROM: none, inverted, low, high

	input             osd_flip,     // inverts the flip latch, which only the program can set on the board
	input             fire_high,    // player's shot ten times higher, see sound.sv
	input             lines280,     // Tomahawk 777
	input             steps_h0,     // simulation only, see video_timing.sv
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
	, output dbg_ce, output dbg_we, output [15:0] dbg_ab, output [7:0] dbg_din
	, input rep_en, input rep_vbl, input rep_irq, input rep_a3, input rep_a3_en
	, output dbg_wr, output [2:0] dbg_a, output [7:0] dbg_d
`endif
);

localparam [1:0] GAME_ASTROF   = 2'd0;
localparam [1:0] GAME_SPFGHTER = 2'd1;
localparam [1:0] GAME_TOMAHAWK = 2'd2;

// ---------------------------------------------------------------- clocks

reg [5:0] div;   // one CPU clock, eight pixels
`ifdef VERILATOR
always @(posedge clk) div <= div + ((div[2:0] == 3'd2) ? 6'd5 : 6'd1);   // twice as fast, 4 clocks for a pixel
`else
always @(posedge clk) div <= div + 1'd1;
`endif

assign ce_pix   = &div[2:0];
wire   cpu_ce   = &div & ~pause;

// ---------------------------------------------------------------- CPU

wire [15:0] cpu_a;
wire  [7:0] cpu_dout;
reg   [7:0] cpu_din;
wire        cpu_we;
reg         irq, nmi_s;    // both change right after a CPU clock only

always @(posedge clk) if (&div) nmi_s <= nmi & ~pause;

cpu6502 cpu
(
	.clk(clk),
	.reset(reset),
	.AB(cpu_a),
	.DI(cpu_din),
	.DO(cpu_dout),
	.WE(cpu_we),
	.IRQ(irq),
	.NMI(nmi_s),
	.RDY(cpu_ce)
);

wire wr = cpu_ce & cpu_we;
wire rd = cpu_ce & ~cpu_we;

wire cs_ram  = cpu_a[15:13] == 3'd0;
wire cs_vram = cpu_a[15:13] == 3'd2;
wire cs_out  = cpu_a[15:13] == 3'd4;
wire cs_in   = cpu_a[15:13] == 3'd5;
wire cs_rom  = &cpu_a[15:14];

// ---------------------------------------------------------------- memory

wire  [7:0] prg_q, ram_q, vram_q, table_q, pen_q;
wire  [7:0] vid_dots;
wire  [4:0] vid_colour;
wire [12:0] vid_addr;

dpram #(14) prg_rom
(
	.clk(clk),
	.a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[14]), .a_dout(),
	.b_addr(cpu_a[13:0]), .b_dout(prg_q)
);

dpram #(8) table_rom
(
	.clk(clk),
	.a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:8] == 7'b1000000), .a_dout(),
	.b_addr(prg_q), .b_dout(table_q)
);

dpram #(10) work_ram
(
	.clk(clk),
	.a_addr(cpu_a[9:0]), .a_din(cpu_dout), .a_we(wr & cs_ram), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

dpram #(13) video_ram
(
	.clk(clk),
	.a_addr(cpu_a[12:0]), .a_din(cpu_dout), .a_we(wr & cs_vram), .a_dout(vram_q),
	.b_addr(vid_addr), .b_dout(vid_dots)
);

// Two lines share one colour: A0 isn't connected.
reg [4:0] colour_latch;
dpram #(12, 5) colour_ram
(
	.clk(clk),
	.a_addr(cpu_a[12:1]), .a_din(colour_latch), .a_we(wr & cs_vram), .a_dout(),
	.b_addr(vid_addr[12:1]), .b_dout(vid_colour)
);

// ---------------------------------------------------------------- reads

reg [7:0] prot_latch;    // Tomahawk 777
reg [8:0] coin_count;    // copies
reg [7:0] noise;

wire vbl;
`ifdef VERILATOR
reg vbl_long;             // one CPU clock longer
always @(posedge clk) if (&div) vbl_long <= vbl & steps_h0;
`endif

wire [8:0] coin_next = coin_toggle ? {8'd0, ~coin_count[0]} : (coin_count == 9'd256) ? 9'd0 : coin_count + 1'd1;

`ifdef VERILATOR
wire prot_rnd = rep_a3_en ? rep_a3 : noise[0];
wire vbl_read = rep_en ? rep_vbl : vbl | vbl_long;      // the blanking bit can be replayed from a log
`else
wire prot_rnd = noise[0];
wire vbl_read = vbl;
`endif

reg [7:0] in_q;
always @(*) begin
	in_q = 8'h00;
	case (cpu_a[2:0])
		3'd0: in_q = in0;
		3'd1: in_q = {~vbl_read, dsw};
		3'd3: begin
			if (game == GAME_TOMAHAWK)
				in_q = {prot_latch[0], prot_latch[1], prot_latch[2], prot_latch[3],
				        prot_latch[4], prot_latch[5], prot_latch[6], prot_latch[7]};
			else if (copy_prot) in_q = {4'd0, prot_rnd, 3'd0};
		end
		3'd4: if (copy_prot) in_q = |coin_next ? 8'h07 : 8'h00;
		default: ;
	endcase
end

// The value that the CPU reads is taken over at the CPU clock and then held.
always @(posedge clk) if (cpu_ce) begin
	if (cs_rom)       cpu_din <= scrambled ? table_q : prg_q;
	else if (cs_ram)  cpu_din <= ram_q;
	else if (cs_vram) cpu_din <= vram_q;
	else if (cs_in)   cpu_din <= in_q;
	else              cpu_din <= 8'h00;
end

always @(posedge clk) begin
	if (cpu_ce) noise <= {noise[6:0], ~(noise[7] ^ noise[5] ^ noise[4] ^ noise[3])};
	if (rd && cs_in && cpu_a[2:0] == 3'd4) coin_count <= coin_next;
	if (reset) coin_count <= 0;
end

// ---------------------------------------------------------------- registers

reg screen_off, flip_reg, bank, red_on;

`ifdef VERILATOR
assign dbg_ce = cpu_ce;
assign dbg_we = cpu_we;
assign dbg_ab = cpu_a;
assign dbg_din = cpu_din;
assign dbg_wr = wr & cs_out;
assign dbg_a  = cpu_a[2:0];
assign dbg_d  = cpu_dout;
`endif

wire wr_sound1 = wr & cs_out & (cpu_a[2:0] == 3'd6);
wire wr_sound2 = wr & cs_out & (cpu_a[2:0] == 3'd7);

always @(posedge clk) begin
	if (wr & cs_out) case (cpu_a[2:0])
		3'd3: colour_latch <= {cpu_dout[0] & (game == GAME_TOMAHAWK), cpu_dout[3:1], 1'b0};
		3'd4: {screen_off, flip_reg} <= cpu_dout[1:0];
		3'd5: {red_on, bank} <= cpu_dout[3:2];
		3'd7: prot_latch <= cpu_dout;
		default: ;
	endcase
	if (reset) begin
		{screen_off, flip_reg} <= 0;
		{red_on, bank}         <= 2'b11;
		colour_latch           <= 0;
		prot_latch             <= 0;
	end
end

assign flip_latch = flip_reg & cocktail;

// ---------------------------------------------------------------- timing

wire [8:0] h;
wire [7:0] v;
wire hbl, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .lines280(lines280), .steps_h0(steps_h0), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .vblank(vbl), .hblank(hbl), .hsync(hs), .vsync(vs)
);

reg vbl_d;
always @(posedge clk) begin
	vbl_d <= vbl;
`ifdef VERILATOR
	if (rep_en ? rep_irq : (vbl & ~vbl_d)) irq <= 1;
`else
	if (vbl & ~vbl_d) irq <= 1;
`endif
	if (reset || (rd && cs_in && cpu_a[2:0] == 3'd2)) irq <= 0;
end

// ---------------------------------------------------------------- picture
//
// The pixel at h,v is worked out during the 8 clocks before the next ce_pix.

// The board's flip turns the character and the line counter. The program uses it for
// player 2 in a cocktail cabinet; the OSD setting works at the same place.
// The visible lines are 08 to FF, so the board's own flip also moves the picture by 8 lines.
// The OSD setting counts the visible lines from the other end: exactly 180 degrees.
// Tomahawk 777 shows all 256 lines.
wire       turn = flip_latch ^ osd_flip;
wire [7:0] ph   = h[7:0] ^ {8{turn}};
wire [7:0] line = osd_flip ? (lines280 ? 8'hFF : 8'h07) - v : v;
wire [7:0] pv   = line ^ {8{~flip_latch}};

assign vid_addr = {ph[7:3], pv};
wire dot = vid_dots[ph[2:0]] & ~screen_off;

reg [4:0] pen;
always @(*) begin
	pen = {(game == GAME_TOMAHAWK) ? vid_colour[4] : bank, vid_colour[3:1], dot};
	case (prom_mod)
		2'd1: pen[4] = ~pen[4];
		2'd2: pen[4] = 0;
		2'd3: pen[4] = 1;
		default: ;
	endcase
end

dpram #(5) colour_prom
(
	.clk(clk),
	.a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:5] == 10'b1000001000), .a_dout(),
	.b_addr(pen), .b_dout(pen_q)
);

wire red_force = red_on && (game != GAME_SPFGHTER);
wire r1 = pen_q[0] | red_force;
wire r2 = pen_q[1] | red_force;

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hbl | vbl) ? 24'h000000 :
	          {{2{r1}}, {6{r2}}, {2{pen_q[2]}}, {6{pen_q[3]}}, {2{pen_q[4]}}, {6{pen_q[5]}}};
	hblank <= hbl;
	vblank <= vbl;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

sound sound
(
	.clk(clk), .reset(reset), .pause(pause), .game(game), .fire_high(fire_high),
	.wr1(wr_sound1), .wr2(wr_sound2), .din(cpu_dout),
	.audio(audio)
);

endmodule
