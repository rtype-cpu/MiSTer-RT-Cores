//============================================================================
//  Omori Car Jamboree board, picture
//
//  - 32 x 32 characters of 8 x 8 dots, 4 colours each, over one background colour
//  - 24 sprites of 16 x 16 dots, 3 colours each
//  - 64 colours from two 32 byte PROMs
//
//  Everything is worked out from the position on the screen (px, py). The
//  menu's Flip Screen turns that position, so the picture is the same in both
//  directions. The board's own flip bit (player 2 of a cocktail cabinet) is
//  kept apart from it.
//
//  Four clocks per dot. The sprites of a line are put into a line memory while
//  the line before is on the screen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,
	input             osd_flip,

	input       [8:0] h,
	input       [8:0] v,

	input             flip,           // the board's register 8807
	input       [1:0] bg_pen,         // colour behind everything, 0-3

	// 0000-0FFF, 1000-1FFF characters   2000-5FFF sprites   6000-603F colours
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	output      [9:0] vram_a,
	input       [7:0] vram_q,         // character
	input       [7:0] attr_q,         // bit 7 character bank, bits 0-3 colour
	output      [6:0] obj_a,          // sprite memory: y, character, attributes, x
	input       [7:0] obj_q,

	output reg [23:0] rgb             // valid one dot after h
);

// ---------------------------------------------------------------- characters

wire [7:0] px = h[7:0] ^ {8{osd_flip}};
wire [7:0] py = v[7:0] ^ {8{osd_flip}};
wire [7:0] tx = px ^ {8{flip}};
wire [7:0] ty = py ^ {8{flip}};
assign vram_a = {ty[7:3], tx[7:3]};

wire [11:0] char_a = {attr_q[7], vram_q, ty[2:0]};
wire  [7:0] char_q0, char_q1;
wire  [1:0] char_dot = {char_q1[~tx[2:0]], char_q0[~tx[2:0]]};

// ---------------------------------------------------------------- sprites

// The program moves its first sprite to the end of the list (05D6-05EA), so number
// 23 is in front, then 0, 1 ... 22. They are drawn from the back: 22 ... 1, 0, 23.
wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
reg  [7:0] ly;                       // py of the next line
reg        busy = 0;
reg  [4:0] n;
reg  [4:0] step;
reg  [7:0] oy, code, col, ox;
assign obj_a = {n, step[1:0]};

wire  [8:0] top   = flip ? {1'b0, oy} + 9'd1 : 9'd241 - {1'b0, oy};
wire  [8:0] left  = flip ? 9'd233 - {1'b0, ox} : {1'b0, ox} - 9'd7;
wire  [8:0] row   = {1'b0, ly} - top;
wire        hit   = row[8:4] == 0;
wire        rev_x = col[6] ^ flip;
wire        rev_y = col[7] ^ flip;
wire [11:0] obj_rom_a = {code, row[3:0] ^ {4{rev_y}}};
wire [31:0] obj_rom_q;               // left low, right low, left high, right high

wire [3:0] i       = step[3:0] - 4'd6;    // 0-15 from left to right in steps 6-21
wire [3:0] sx      = i ^ {4{rev_x}};
wire [1:0] obj_dot = {obj_rom_q[{1'b1, sx[3], ~sx[2:0]}], obj_rom_q[{1'b0, sx[3], ~sx[2:0]}]};
wire [8:0] at      = left + {5'd0, i};
wire       obj_we  = busy && (step >= 5'd6) && !at[8] && (obj_dot != 0);

always @(posedge clk) begin
	if (ce_pix && h == 9'd0) begin
		busy <= 1;
		n    <= 5'd22;
		step <= 0;
		ly   <= v_next[7:0] ^ {8{osd_flip}};
	end
	else if (busy) begin
		step <= step + 1'd1;
		case (step)
			5'd1: oy   <= obj_q;
			5'd2: code <= obj_q;
			5'd3: col  <= obj_q;
			5'd4: ox   <= obj_q;
			default: ;
		endcase
		if ((step == 5'd2 && !hit) || step == 5'd21) begin
			step <= 0;
			n    <= (n == 0) ? 5'd23 : n - 1'd1;
			if (n == 5'd23) busy <= 0;
		end
	end
end

// Two line memories. The one on the screen is cleared behind the beam.
wire       show = v[0];
reg        clear;
reg  [7:0] clear_a;
always @(posedge clk) begin
	clear   <= ce_pix & ~h[8];
	clear_a <= px;
end
wire [5:0] line_q0, line_q1;
wire [5:0] line_d = {col[3:0], obj_dot};
dpram #(8, 6) line0
(
	.clk(clk), .a_addr(show ? at[7:0] : clear_a), .a_din(show ? line_d : 6'd0),
	.a_we(show ? obj_we : clear), .a_dout(), .b_addr(px), .b_dout(line_q0)
);
dpram #(8, 6) line1
(
	.clk(clk), .a_addr(show ? clear_a : at[7:0]), .a_din(show ? 6'd0 : line_d),
	.a_we(show ? clear : obj_we), .a_dout(), .b_addr(px), .b_dout(line_q1)
);
wire [5:0] line_q = show ? line_q1 : line_q0;

// ---------------------------------------------------------------- ROMs

wire [6:0] rom_sel = {6'd0, rom_wr} << rom_addr[14:12];
// the second ROM of each pair holds the higher bit
dpram #(12) char_rom0 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_sel[0]), .a_dout(), .b_addr(char_a), .b_dout(char_q0));
dpram #(12) char_rom1 (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_sel[1]), .a_dout(), .b_addr(char_a), .b_dout(char_q1));
genvar k;
generate for (k = 0; k < 4; k = k + 1) begin : objs
	dpram #(12) rom (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_sel[2 + k]), .a_dout(), .b_addr(obj_rom_a), .b_dout(obj_rom_q[k * 8 +: 8]));
end endgenerate

reg [7:0] prom[0:63];
always @(posedge clk) if (rom_sel[6]) prom[rom_addr[5:0]] <= rom_data;

// ---------------------------------------------------------------- mixer

// Resistors 1K, 470, 220 for red and green, 470, 220 for blue, as MAME gives
// them from the schematic of Popper
function [7:0] dac3(input [2:0] b);
	dac3 = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
function [7:0] dac2(input [1:0] b);
	dac2 = (b[0] ? 8'h52 : 8'h00) + (b[1] ? 8'hAD : 8'h00);
endfunction

// Characters 00-3F and 100-13F (score panel, letters) are in front of the sprites, as in
// MAME's source of December 2026. How the board does this is not known.
wire       front = (vram_q[7:6] == 0) && (char_dot != 0);
wire [5:0] pen = (line_q[1:0] != 0 && !front) ? line_q : (char_dot != 0) ? {attr_q[3:0], char_dot} : {4'd0, bg_pen};
wire [7:0] c   = prom[pen];

always @(posedge clk) if (ce_pix) rgb <= {dac3(c[2:0]), dac3(c[5:3]), dac2(c[7:6])};

endmodule
