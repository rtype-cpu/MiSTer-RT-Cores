//============================================================================
//  Data East BAC06, the background, as far as this board uses it
//
//  512 x 512 pixels of 16 x 16 tiles, one word per tile (colour 4, number 12),
//  with a scroll value for the picture, for rows and for columns.
//  Draws one line ahead into a line buffer, 8 pixels at a time.
//
//  Not made: 8 x 8 tiles, the 1024 pixel shapes and the column order of the
//  map (bit 1 of the first register clear). The program sets none of them.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module bac06
(
	input             clk,
	input             reset,
	input             start,        // begin with the line
	input       [7:0] line,
	input             flip,

	// registers, bytes. 00: mode, 06: shape, 10-13: scroll, 15 and 17: shifts
	input             reg_wr,
	input       [4:0] reg_a,
	input       [7:0] reg_d,

	// F000-FFFF: map in the lower half, scroll values in the upper one
	output reg [11:0] ram_a,
	input       [7:0] ram_q,

	output reg [15:0] rom_a,        // {tile, half, row}
	output reg        rom_rd = 0,
	input             rom_ok,
	input      [31:0] rom_q,        // four planes of 8 pixels, the first one is bit 3

	output reg        buf_we = 0,
	output      [7:0] buf_x,
	output reg  [7:0] buf_d
);

reg  [7:0] mode;
reg [15:0] scroll_x, scroll_y;
reg  [3:0] col_shift, row_shift;
always @(posedge clk) begin
	if (reg_wr) casez (reg_a)
		5'b0000?: mode           <= reg_d;
		5'b10000: scroll_x[7:0]  <= reg_d;
		5'b10001: scroll_x[15:8] <= reg_d;
		5'b10010: scroll_y[7:0]  <= reg_d;
		5'b10011: scroll_y[15:8] <= reg_d;
		5'b1010?: col_shift      <= reg_d[3:0];
		5'b1011?: row_shift      <= reg_d[3:0];
		default: ;
	endcase
	if (reset) {mode, scroll_x, scroll_y, col_shift, row_shift} <= '0;
end
wire row_on = mode[2], col_on = mode[3];

reg  [4:0] state = 0;
reg  [9:0] mx;                      // place in the map
reg  [8:0] my, my_col;
reg  [8:0] x;                       // place in the picture, begins left of it
reg  [7:0] low;
reg  [3:0] colour;
reg [31:0] pix;
reg  [2:0] n;
reg        drawing = 0;

wire [8:0] row_index = my >> row_shift;
wire [5:0] col_index = mx[8:3] >> col_shift;
// in a table's turned picture everything is mirrored
assign buf_x = buf_flip ? ~buf_n : buf_n;
reg  [7:0] buf_n;
reg        buf_flip;

always @(posedge clk) begin
	rom_rd <= 0;
	buf_we <= 0;

	// drawing goes on while the next eight pixels are fetched
	if (drawing) begin
		buf_we   <= ~x[8];
		buf_n    <= x[7:0];
		buf_flip <= flip;
		buf_d    <= {colour, pix[0], pix[8], pix[16], pix[24]};
		pix      <= {1'b0, pix[31:1]};
		x        <= x + 1'd1;
		n        <= n + 1'd1;
		if (n == 3'd7) drawing <= 0;
	end

	case (state)
	5'd0: ;
	// row scroll
	5'd1: begin ram_a <= {2'b11, row_index, 1'b0}; state <= 5'd2; end
	5'd2: begin ram_a[0] <= 1; state <= 5'd3; end
	5'd3: begin low <= ram_q; state <= 5'd4; end
	5'd4: begin
		if (row_on) mx <= mx + {ram_q[1:0], low};
		state <= 5'd5;
	end
	5'd5: begin x <= 9'd0 - {6'd0, mx[2:0]}; mx[2:0] <= 0; state <= 5'd6; end
	// column scroll
	5'd6: begin ram_a <= {5'b10000, col_index, 1'b0}; state <= 5'd7; end
	5'd7: begin ram_a[0] <= 1; state <= 5'd8; end
	5'd8: begin low <= ram_q; state <= 5'd9; end
	5'd9: begin my_col <= col_on ? my + {ram_q[0], low} : my; state <= 5'd10; end
	// tile
	5'd10: begin ram_a <= {1'b0, mx[8], my_col[8:4], mx[7:4], 1'b0}; state <= 5'd11; end
	5'd11: begin ram_a[0] <= 1; state <= 5'd12; end
	5'd12: begin low <= ram_q; state <= 5'd13; end
	5'd13: begin
		rom_a  <= {ram_q[2:0], low, mx[3], my_col[3:0]};
		rom_rd <= 1;
		low[3:0] <= ram_q[7:4];
		state  <= 5'd14;
	end
	5'd14: if (rom_ok) state <= 5'd15;
	5'd15: if (!drawing) begin
		pix <= rom_q; colour <= low[3:0]; drawing <= 1; n <= 0;
		mx  <= mx + 10'd8;
		state <= (x[8] | (x[7:0] < 8'd248)) ? 5'd6 : 5'd0;
	end
	default: state <= 5'd0;
	endcase

	if (start) begin
		mx <= scroll_x[9:0];
		my <= scroll_y[8:0] + {1'b0, flip ? ~line : line};
		state <= 5'd1; drawing <= 0;
	end
	if (reset) begin state <= 0; drawing <= 0; end
end

endmodule
