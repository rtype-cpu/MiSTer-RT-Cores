//============================================================================
//  Marks the tile a stick has chosen: a yellow box with its letter, in the
//  place where the game shows the letters of the panel
//
//  Added, not part of the board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module marker
(
	input             clk, ce_pix,
	input             telephone,
	input             turned,
	input       [3:0] tile,         // A 0 to N 13, 15 none
	input       [9:0] h,            // dot of the board, one before rgb_in
	input       [8:0] v,
	input      [11:0] rgb_in,
	output     [11:0] rgb_out
);

// position in the upright picture
wire [8:0] uy = ~(h[8:0] ^ {9{turned}});
wire [7:0] ux = v[7:0] ^ {8{turned}};

// Middle of the letters. N is apart from the others: the tile just drawn.
reg [7:0] cx;
reg [8:0] cy;
always @(posedge clk) begin
	cx <= telephone ? (tile == 13 ? 8'd234 : 8'd21 + 8'd18 * tile) : (tile == 13 ? 8'd228 : 8'd28 + 8'd15 * tile);
	cy <= telephone ? (tile == 13 ? 9'd406 : 9'd501) : 9'd454;
end

wire [7:0] x = ux - cx + 8'd7;      // 0-13 in the box
wire [8:0] y = uy - cy + 9'd10;     // 0-19
wire       box = x < 8'd14 && y < 9'd20;
wire       rim = x == 0 || x == 8'd13 || y < 9'd2 || y >= 9'd18;
wire [2:0] col = 3'((x[3:0] - 4'd2) >> 1);
wire [2:0] row = 3'((y[4:0] - 5'd3) >> 1);
wire       ink_box = x >= 8'd2 && x < 8'd12 && y >= 9'd3 && y < 9'd17;

reg [34:0] font;
always @(*) case (tile)
	0:  font = 35'b01110_10001_10001_11111_10001_10001_10001;
	1:  font = 35'b11110_10001_10001_11110_10001_10001_11110;
	2:  font = 35'b01110_10001_10000_10000_10000_10001_01110;
	3:  font = 35'b11110_10001_10001_10001_10001_10001_11110;
	4:  font = 35'b11111_10000_10000_11110_10000_10000_11111;
	5:  font = 35'b11111_10000_10000_11110_10000_10000_10000;
	6:  font = 35'b01110_10001_10000_10111_10001_10001_01110;
	7:  font = 35'b10001_10001_10001_11111_10001_10001_10001;
	8:  font = 35'b01110_00100_00100_00100_00100_00100_01110;
	9:  font = 35'b00111_00010_00010_00010_00010_10010_01100;
	10: font = 35'b10001_10010_10100_11000_10100_10010_10001;
	11: font = 35'b10000_10000_10000_10000_10000_10000_11111;
	12: font = 35'b10001_11011_10101_10101_10001_10001_10001;
	13: font = 35'b10001_11001_10101_10011_10001_10001_10001;
	default: font = 0;
endcase
wire [5:0] dot = 6'd34 - {3'd0, row} * 3'd5 - {3'd0, col};

reg show = 0, dark = 0;
always @(posedge clk) if (ce_pix) begin
	show <= box & tile < 4'd14;
	dark <= rim | (ink_box & font[dot]);
end
assign rgb_out = ~show ? rgb_in : dark ? 12'h000 : 12'hff0;

endmodule
