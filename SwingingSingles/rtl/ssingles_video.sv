//============================================================================
//  Swinging Singles: one layer of 18 x 14 characters, 16 x 16 dots, 2 bits
//
//  The place of a character is counted by the 6845, 18 characters in a row
//  without a gap. The flip output of the board turns the picture by inverting
//  all these address lines, so the program then starts 4 characters later.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ssingles_video
(
	input             clk,
	input             ce_pix,
	input       [8:0] h,
	input       [7:0] v,
	input             flip,           // of the board
	input             turn,           // added: the whole picture by 180 degrees
	input       [7:0] start,          // first character, from the 6845

	output      [7:0] vram_a,
	input       [7:0] code_q, attr_q,
	output     [14:0] gfx_a,
	input       [7:0] gfx0_q, gfx1_q,
	output reg  [4:0] pen
);

// place in the picture
wire [8:0] px = turn ? 9'd287 - h : h;
wire [7:0] py = turn ? 8'd223 - v : v;

wire [7:0] cell_n = start + {py[7:4], 4'd0} + {3'd0, py[7:4], 1'b0} + {3'd0, px[8:4]};
assign vram_a = cell_n ^ {8{flip}};

wire [3:0] fx = px[3:0] ^ {4{flip}};
wire [3:0] fy = py[3:0] ^ {4{flip}};

// attribute: bits 0 1 character, bits 4 to 6 colour. The right half of a character lies 4000 behind the left
assign gfx_a = {fx[3], attr_q[1:0], code_q, fy};

always @(posedge clk) if (ce_pix) pen <= {attr_q[6:4], gfx1_q[~fx[2:0]], gfx0_q[~fx[2:0]]};

endmodule
