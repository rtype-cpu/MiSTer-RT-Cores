//============================================================================
//  Merlin's Money Maze: characters, objects and colours
//
//  One layer of 32 x 32 characters without scroll, 24 objects of 16 x 16 on top
//  of it, two bits for each dot.
//
//  The board reads the 24 objects of a line one after the other, 0 first, for 16
//  dots each, and draws them into a line memory that is shown on the next line.
//  An object drawn earlier covers a later one. The byte with the colour comes too
//  late: it sits in a latch until the next object, so object n gets byte 3 of
//  object n-1, and object 0 that of object 23.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video #(parameter AS_MAME = 0)      // simulation: 20 objects, cut at lines 32 and 231 and at the right edge
(
	input             clk,
	input             ce_pix,
	input       [8:0] h, v,
	input             line_start,
	input             turn,

	output reg [10:0] vram_a,              // bit 10: character, else its colour
	input       [7:0] vram_q,
	output      [6:0] oram_a,
	input       [7:0] oram_q,

	input             rom_wr,
	input      [15:0] rom_addr,            // 4000 characters, 6000 objects, 8000 colours, 8020 and 8120 tables
	input       [7:0] rom_data,

	output reg  [7:0] prom_q               // BBGGGRRR
);

// ---------------------------------------------------------------- characters

// Eight dots for a character: colour, code, left half, right half. Shown in the next eight.
wire [7:0] cx = h[7:0] ^ {8{turn}};
wire [7:0] cy = v[7:0] ^ {8{turn}};
always @(*) vram_a = {h[1], cy[7:3], cx[7:3]};

reg  [7:0] attr, code, half;
wire       right = h[1] ^ attr[6] ^ turn;
wire [2:0] row   = cy[2:0] ^ {3{attr[7]}};
wire [7:0] chr_q;
dpram #(13) chr_rom
(
	.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:13] == 3'd2), .a_dout(),
	.b_addr({attr[5], code, right, row}), .b_dout(chr_q)
);

reg [15:0] sh;                             // both halves, first dot in bits 4 and 0
reg  [4:0] color;
reg        rev;
always @(posedge clk) if (ce_pix) begin
	case (h[2:0])
		1: attr <= vram_q;
		3: code <= vram_q;
		5: half <= chr_q;
		default: ;
	endcase
	if (h[2:0] == 7) begin sh <= {chr_q, half}; color <= attr[4:0]; rev <= attr[6] ^ turn; end
end
wire [2:0] n   = h[2:0];
wire [1:0] bitn = n[1:0] ^ {2{rev}};       // the halves are already in the right order
wire [7:0] now = n[2] ? sh[15:8] : sh[7:0];
wire [1:0] dot = {now[{1'b0, bitn}], now[{1'b1, bitn}]};

wire [7:0] chr_t, obj_t;
wire [7:0] tab_a = rom_addr[7:0] - 8'h20;
dpram #(8) chr_table
(
	.clk(clk), .a_addr(tab_a), .a_din(rom_data), .a_we(rom_wr && rom_addr >= 16'h8020 && rom_addr < 16'h8120), .a_dout(),
	.b_addr({1'b0, color, dot}), .b_dout(chr_t)
);

// ---------------------------------------------------------------- objects

// Drawn from the last to the first, so that the first stays on top
reg  [8:0] next;                           // line that is being drawn
reg  [4:0] obj = 0;
reg  [4:0] step = 5'd31;                   // 31 idle
reg  [7:0] ox, ocode, oattr;
reg  [3:0] orow;
wire [7:0] ny = next[7:0] ^ {8{turn}};
// An object starts at line 241 - y: it is drawn one line before it is shown. The
// line counter of the board steps at the line sync, when objects 0-18 have been
// looked up and 19-23 not yet, so the last five start at line 240 - y.
wire       late = (AS_MAME == 0) && obj >= 5'd19;
wire [7:0] hit = ny + oram_q + (late ? 8'd16 : 8'd15);
wire [4:0] prev = (obj == 0) ? 5'd23 : obj - 1'd1;

assign oram_a = (step == 0) ? {obj, 2'd0} : (step == 1) ? {obj, 2'd1} : (step == 2) ? {obj, 2'd2} : {prev, 2'd3};

wire       cut  = (AS_MAME != 0) && (ny < 8'd32 || ny >= 8'd232);
wire [3:0] col  = step[3:0] - 4'd5;        // 16 dots at steps 5 to 20
wire [3:0] scol = col ^ {4{oattr[6]}};
wire [3:0] srow = orow ^ {4{oattr[7]}};
wire       run1 = step >= 5'd5 && step < 5'd21;
wire [7:0] obj_q;
dpram #(13) obj_rom
(
	.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:13] == 3'd3), .a_dout(),
	.b_addr({ocode[6:0], srow[3], ~scol[3:2], srow[2:0]}), .b_dout(obj_q)
);

reg       run2 = 0, run3 = 0;
reg [1:0] b2;
reg [4:0] c2;
reg [8:0] x2, x3;
wire [1:0] odot = {obj_q[{1'b0, b2}], obj_q[{1'b1, b2}]};
dpram #(8) obj_table
(
	.clk(clk), .a_addr(tab_a), .a_din(rom_data), .a_we(rom_wr && rom_addr >= 16'h8120 && rom_addr < 16'h8220), .a_dout(),
	.b_addr({1'b0, c2, odot}), .b_dout(obj_t)
);
wire [3:0] opix = {obj_t[0], obj_t[1], obj_t[2], obj_t[3]};   // the board has these four lines the wrong way round

always @(posedge clk) begin
	run2 <= run1; b2 <= scol[1:0]; c2 <= oattr[4:0]; x2 <= {1'b0, ox} + col;
	run3 <= run2; x3 <= x2;
	if (step != 5'd31) step <= step + 1'd1;
	case (step)
		1: begin
			orow <= hit[3:0];
			if (hit[7:4] != 0 || cut) begin step <= (obj == 0) ? 5'd31 : 5'd0; obj <= obj - 1'd1; end
		end
		2: ocode <= oram_q;
		3: ox    <= oram_q;
		4: oattr <= oram_q;
		20: begin step <= (obj == ((AS_MAME != 0) ? 5'd1 : 5'd0)) ? 5'd31 : 5'd0; obj <= obj - 1'd1; end
		default: ;
	endcase
	if (AS_MAME != 0 && obj == 0) step <= 5'd31;
	if (line_start) begin
		next <= (v == 9'd262) ? 9'd0 : (v == 9'd263) ? 9'd1 : v + 9'd2;
		obj  <= (AS_MAME != 0) ? 5'd20 : 5'd23;
		step <= 0;
	end
end

// Two line memories: one is drawn while the other is shown and wiped
wire       which = v[0];
wire       draw  = run3 && opix != 0 && !((AS_MAME != 0) && x3[8]);
wire [7:0] sx    = (h[7:0] - 8'd8) ^ {8{turn}};
wire       wipe  = ce_pix && h >= 9'd8 && h < 9'd264;
wire [3:0] line_q[0:1];
generate
	genvar g;
	for (g = 0; g < 2; g = g + 1) begin : lines
		wire shown = (which == g);
		dpram #(8, 4) line
		(
			.clk(clk), .a_addr(shown ? sx : x3[7:0]), .a_din(shown ? 4'd0 : opix), .a_we(shown ? wipe : draw), .a_dout(),
			.b_addr(sx), .b_dout(line_q[g])
		);
	end
endgenerate

// ---------------------------------------------------------------- colours

reg  [3:0] cpix, spix;
wire [7:0] pal_q;
dpram #(5) palette
(
	.clk(clk), .a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:5] == 11'h400), .a_dout(),
	.b_addr(spix != 0 ? {1'b0, spix} : {1'b1, cpix}), .b_dout(pal_q)
);
always @(posedge clk) if (ce_pix) begin
	cpix   <= chr_t[3:0];
	spix   <= line_q[which];
	prom_q <= pal_q;
end

endmodule
