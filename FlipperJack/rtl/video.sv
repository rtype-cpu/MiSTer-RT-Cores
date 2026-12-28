//============================================================================
//  Flipper Jack board, picture
//
//  Three layers, all addressed by the CRTC: the table from ROM (3 bits per dot),
//  characters (1 bit, colour per character) and a picture memory (1 bit).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,

	input       [8:0] h,
	input       [7:0] v,

	input      [13:0] start,        // CRTC R12, R13
	input       [6:0] rows,         // CRTC R6
	input             flip,         // the board's own
	input             table_on,
	input             dots_on,
	input       [1:0] bank,
	input             osd_flip,
`ifdef VERILATOR
	input             mame_colours, // picture memory always white, as in MAME
`endif

	output     [12:0] addr,         // picture memory and table
	input       [7:0] table_b,
	input       [7:0] table_r,
	input       [7:0] table_g,
	input       [7:0] dots,
	input       [7:0] code,
	input       [7:0] colour,
	output     [12:0] tile_addr,
	input       [7:0] tile,
	input       [2:0] prom,         // of the address "colour"

	output reg [23:0] rgb
);

// Each character is fetched while the one before it is shown.
wire       ahead  = (h >= 9'd384);
wire [8:0] hn     = ahead ? h - 9'd384 : h + 9'd8;
wire [7:0] vn     = ahead ? v + 1'd1 : v;
wire       active = ~hn[8] && ({2'd0, vn} < {rows, 3'd0});

// Turning the whole picture runs the counters backwards. This is added, the board
// itself only inverts the address (below).
wire [7:0] line   = osd_flip ? {rows[4:0], 3'd0} - 1'd1 - vn : vn;
wire [4:0] column = hn[7:3] ^ {5{osd_flip}};

// The CRTC reads its start address at the start of a picture.
reg [13:0] first = 14'h100;
always @(posedge clk) if (ce_pix && h == 9'd383 && &v) first <= start;

wire [9:0] ma = first[9:0] + {line[7:3], column};
assign addr      = {ma[9:5], line[2:0], ma[4:0]} ^ {13{flip}};
assign tile_addr = {bank, code, addr[7:5]};

wire back = flip ^ osd_flip;
function [7:0] turn(input [7:0] d, input b);
	turn = b ? {d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7]} : d;
endfunction

reg [7:0] s_b, s_r, s_g, s_tile, s_dots;
reg [2:0] c_tile, c_dots;

always @(posedge clk) if (ce_pix) begin
	{s_b, s_r, s_g, s_tile, s_dots} <= {s_b[6:0], 1'b0, s_r[6:0], 1'b0, s_g[6:0], 1'b0, s_tile[6:0], 1'b0, s_dots[6:0], 1'b0};
	if (&h[2:0]) begin
		s_b    <= (active & table_on) ? turn(table_b, back) : 8'd0;
		s_r    <= (active & table_on) ? turn(table_r, back) : 8'd0;
		s_g    <= (active & table_on) ? turn(table_g, back) : 8'd0;
		s_tile <= active ? turn(tile, back) : 8'd0;
		s_dots <= (active & dots_on) ? turn(dots, back) : 8'd0;
		c_tile <= {colour[1], colour[2], colour[0]};             // red, green, blue
		// The colour PROM has a colour only for the codes 01-3F; for the others the dots
		// are white. MAME loads this PROM but does not use it (see README).
		c_dots <= (prom == 3'd0) ? 3'b111 : {prom[0], prom[1], prom[2]};
`ifdef VERILATOR
		if (mame_colours) c_dots <= 3'b111;
`endif
	end
end

wire [2:0] dot = s_dots[7] ? c_dots : s_tile[7] ? c_tile : {s_r[7], s_g[7], s_b[7]};
always @(posedge clk) if (ce_pix) rgb <= {{8{dot[2]}}, {8{dot[1]}}, {8{dot[0]}}};

endmodule
