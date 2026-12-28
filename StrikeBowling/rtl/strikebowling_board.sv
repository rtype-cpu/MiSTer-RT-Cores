//============================================================================
//  Taito Strike Bowling board (KBN00001, KBN00002, KBN00003)
//
//  8080 at 1.9968 MHz, a 256 x 256 bitmap of two planes over a background of
//  8 x 8 characters that comes from ROM, colours from two PROMs, AY-3-8910.
//
//  No schematic is known. Memory map, ports and colour circuit: MAME
//  sbowling.cpp (GPL-2.0-or-later, Jarek Burczynski, Tomasz Slanina).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module strikebowling_board
(
	input             clk,          // 39.936 MHz
	input             ce_pix,       // see clocks.sv
	input             cpu_f1,
	input             cpu_f2,
	input             ce_ay,
	input             reset,
	input             pause,        // stops the board, the picture goes on. Only for whole pictures from hold_point
	output            hold_point,   // to hold_point: then the program notices nothing

	// 0000-2FFF program, 3000-3FFF background, 4000-57FF characters, 5800-5FFF colour PROMs
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,
	input       [7:0] in1,
	input       [7:0] dsw0,
	input       [7:0] dsw1,
	input       [7:0] ball_x,
	input       [7:0] ball_y,
	output reg  [7:0] system,       // port 4: 0 player 2's ball, 1 ball up and down, 2 coin slots open, 3 flip
	output reg  [7:0] sounds,       // port 3, analogue sounds: 0 throw, 1 ball rolls, 2 ball falls into the gutter,
	                                // 3 ball in the gutter, 4 and 5 pins, 7 sound on

	input             osd_flip,
	input             wide,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output      [9:0] audio
);

wire [8:0] h;
wire [7:0] v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .hold_point(hold_point), .wide(wide), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .vblank(vb), .hblank(hb), .hsync(hs), .vsync(vs)
);

// ---------------------------------------------------------------- CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        sync, wr_n;
reg         irq;
reg         wdog_reset;
wire        cpu_reset = reset | wdog_reset;

cpu8080 cpu
(
	.clk(clk), .f1(cpu_f1), .f2(cpu_f2), .reset(cpu_reset),
	.a(a), .dout(cpu_do), .din(cpu_di), .sync(sync), .wr_n(wr_n), .irq(irq), .inte()
);

// Status word: bit 0 interrupt acknowledge, bit 4 OUT, bit 6 IN
reg st_inta, st_out, st_in;
always @(posedge clk) if (sync) {st_in, st_out, st_inta} <= {cpu_do[6], cpu_do[4], cpu_do[0]};

reg wr_n_d;
always @(posedge clk) wr_n_d <= wr_n;
wire wr     = wr_n_d & ~wr_n;
wire mem_wr = wr & ~st_out;
wire io_wr  = wr &  st_out;

wire rom_sel  = ~a[15];
wire vram_sel = (a[15:14] == 2'b10);
wire ay_sel   = (a[15:10] == 6'b111110);
wire ram_sel  = (a[15:10] == 6'b111111);

// ---------------------------------------------------------------- interrupts
// One in the middle of the picture and one at its end. The interrupt lasts
// until the processor takes it, and the board then gives it an RST instruction.

reg [7:0] vector;
reg       v7_old, vb_old, inta_old;
always @(posedge clk) begin
	inta_old <= st_inta;
	if (st_inta & ~inta_old) irq <= 0;
	if (ce_pix & ~pause) begin
		v7_old <= v[7];
		vb_old <= vb;
		if (vb & ~vb_old)                    begin irq <= 1; vector <= 8'hCF; end    // RST 1
		else if (~vb & v[7] & ~v7_old)       begin irq <= 1; vector <= 8'hD7; end    // RST 2
	end
	if (cpu_reset) irq <= 0;
end

// ---------------------------------------------------------------- memory

wire [7:0] prg_q, ram_q, vq0, vq1;

dpram #(14) prg
(
	.clk(clk),
	.a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[14] & (rom_addr[13:12] != 2'd3)), .a_dout(),
	.b_addr(a[13:0]), .b_dout(prg_q)
);

dpram #(10) ram
(
	.clk(clk),
	.a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & ram_sel), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

// ---------------------------------------------------------------- ports

// MB14241-style shifter
reg [2:0] shift;
reg [7:0] pix0, pix1;
wire [14:0] shifted = {pix1, pix0[7:1]} >> (3'd7 - shift);

reg [7:0] graph;
reg [7:0] frames;                  // watchdog
reg       vs_old;
always @(posedge clk) begin
	wdog_reset <= 0;
	if (io_wr) case (a[2:0])
		3'd0: frames <= 0;
		3'd1: begin pix0 <= pix1; pix1 <= cpu_do; end
		3'd2: shift  <= cpu_do[2:0];
		3'd3: sounds <= cpu_do;
		3'd4: system <= cpu_do;
		3'd5: graph  <= cpu_do;
		default: ;
	endcase
	vs_old <= vsync;
	if (vsync & ~vs_old & ~pause) begin
		frames <= frames + 1'd1;
		if (frames == 8'd255) wdog_reset <= 1;
	end
	if (cpu_reset) begin
		frames <= 0; system <= 0; graph <= 0; sounds <= 0; shift <= 0; pix0 <= 0; pix1 <= 0;
	end
end

wire [7:0] ay_q;
always @(posedge clk) begin
	if (st_inta) cpu_di <= vector;
	else if (st_in) case (a[2:0])
		3'd0: cpu_di <= in0;
		3'd1: cpu_di <= system[1] ? ball_y : ball_x;
		3'd2: cpu_di <= shifted[7:0];
		3'd3: cpu_di <= in1;
		3'd4: cpu_di <= dsw0;
		3'd5: cpu_di <= dsw1;
		default: cpu_di <= 8'hFF;
	endcase
	else if (vram_sel) cpu_di <= a[13] ? vq1 : vq0;
	else if (ram_sel)  cpu_di <= ram_q;
	else if (ay_sel)   cpu_di <= ay_q;
	else if (rom_sel)  cpu_di <= (a[14:12] < 3'd3) ? prg_q : 8'h00;
	else               cpu_di <= 8'h00;
end

// ---------------------------------------------------------------- picture

wire       flip = system[3] ^ osd_flip;
wire [7:0] vf   = flip ? 8'd31 - v : v;          // line 32 becomes 255
wire [4:0] hf   = h[7:3] ^ {5{flip}};

wire [7:0] dots0, dots1;
dpram #(13) plane0
(
	.clk(clk),
	.a_addr(a[12:0]), .a_din(cpu_do), .a_we(mem_wr & vram_sel & ~a[13]), .a_dout(vq0),
	.b_addr({vf, hf}), .b_dout(dots0)
);
dpram #(13) plane1
(
	.clk(clk),
	.a_addr(a[12:0]), .a_din(cpu_do), .a_we(mem_wr & vram_sel & a[13]), .a_dout(vq1),
	.b_addr({vf, hf}), .b_dout(dots1)
);

wire [7:0] tile;
dpram #(12) background
(
	.clk(clk),
	.a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[14:12] == 3'd3)), .a_dout(),
	.b_addr({~graph[5:4], vf[7:3], hf}), .b_dout(tile)
);

wire [7:0] chr[3];
generate
	genvar i;
	for (i = 0; i < 3; i = i + 1) begin : characters
		dpram #(11) rom
		(
			.clk(clk),
			.a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[14] & (rom_addr[13:11] == i)), .a_dout(),
			.b_addr({tile, vf[2:0]}), .b_dout(chr[i])
		);
	end
endgenerate

reg [7:0] sh[5];
reg       dir;
always @(posedge clk) if (ce_pix) begin
	if (h[2:0] == 3'd7) begin
		sh[0] <= dots0;
		sh[1] <= dots1;
		sh[2] <= chr[2];
		sh[3] <= chr[1];
		sh[4] <= chr[0];
		dir   <= flip;
	end
	else for (int n = 0; n < 5; n = n + 1) sh[n] <= dir ? {sh[n][6:0], 1'b0} : {1'b0, sh[n][7:1]};
end

wire [4:0] dot = dir ? {sh[4][7], sh[3][7], sh[2][7], sh[1][7], sh[0][7]}
                     : {sh[4][0], sh[3][0], sh[2][0], sh[1][0], sh[0][0]};

reg [9:0] col_a;
always @(posedge clk) if (ce_pix) begin
	col_a  <= {graph[2:0], dot[1:0], graph[7:6], dot[4:2]};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

wire [3:0] col_lo, col_hi;
dpram #(10, 4) prom_lo
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & rom_addr[14] & (rom_addr[13:10] == 4'd6)), .a_dout(),
	.b_addr(col_a), .b_dout(col_lo)
);
dpram #(10, 4) prom_hi
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data[3:0]), .a_we(rom_wr & rom_addr[14] & (rom_addr[13:10] == 4'd7)), .a_dout(),
	.b_addr(col_a), .b_dout(col_hi)
);

// Open collector PROMs: 470, 270 and 100 ohm for red and green, 270 and
// 100 ohm for blue, 100 ohm up to the supply. The levels are MAME's. Blue
// doesn't go all the way down as it has one resistor less.
function [7:0] level3(input [2:0] n);
	case (n)
		3'd0: level3 = 8'd0;   3'd1: level3 = 8'd14;  3'd2: level3 = 8'd27;  3'd3: level3 = 8'd47;
		3'd4: level3 = 8'd102; 3'd5: level3 = 8'd143; 3'd6: level3 = 8'd182; 3'd7: level3 = 8'd255;
	endcase
endfunction
function [7:0] level2(input [1:0] n);
	case (n)
		2'd0: level2 = 8'd14; 2'd1: level2 = 8'd47; 2'd2: level2 = 8'd143; 2'd3: level2 = 8'd255;
	endcase
endfunction

assign rgb = (hblank | vblank) ? 24'd0 : {level3(col_hi[3:1]), level3({col_hi[0], col_lo[3:2]}), level2(col_lo[1:0])};

// ---------------------------------------------------------------- sound

// A tone period of 0 counts like 1 on the real chip. The game uses it for rests.
jt49_bus #(.COMP(3'b000), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(~cpu_reset), .clk(clk), .clk_en(ce_ay),
	.bdir(mem_wr & ay_sel), .bc1((mem_wr & ay_sel) ? ~a[0] : (ay_sel & ~st_in & ~st_inta & a[0])),
	.din(cpu_do), .sel(1'b1), .dout(ay_q), .sound(audio),
	.A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

endmodule
