//============================================================================
//  Imola Grand Prix: picture
//
//  Two pictures of 256 x 256, one byte for 4 pixels: 4 bits of colour and one
//  bit for each pixel. The background is always there, the other picture (the
//  cars) covers it where its byte is not zero.
//
//  4 MHz pixels (16 MHz crystal / 4), 256 x 256 of them: 15.625 kHz, 61.04 Hz.
//  The first 48 pixels (12 us) and the first 16 lines are the blanking.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,            // 48 MHz
	input             reset,
	input             as_mame,        // simulation: 3125 clocks a line, 60 Hz as in MAME

	input       [7:0] scroll_in,      // port A of the sound chip
	input             back_first,     // the background covers the cars

	output reg [13:0] vram_a,
	input       [7:0] back_d, cars_d,

	output            vblank,
	output            line_start,     // first clock of a line
	output reg  [7:0] v = 0,

	output reg        pix_ce,
	output reg        pix_on,
	output reg  [7:0] pix_x, pix_y,   // 0-207, 0-239
	output reg  [3:0] pix             // bright, red, green, blue
);

reg [11:0] cnt = 0;
reg  [3:0] sub = 0;
reg  [7:0] h = 0;
wire       last = cnt == (as_mame ? 12'd3124 : 12'd3071);
assign     line_start = (cnt == 0);
assign     vblank = v < 8'd16;

always @(posedge clk) begin
	cnt <= cnt + 1'd1;
	if (sub == 4'd11) begin
		if (h != 8'd255) begin sub <= 0; h <= h + 1'd1; end
	end
	else sub <= sub + 1'd1;
	if (last) begin
		cnt <= 0;
		sub <= 0;
		h   <= 0;
		v   <= v + 1'd1;
	end
	if (reset & as_mame) {cnt, sub, h, v} <= 0;
end

// the program inverts the lower two bits of what it writes
reg  [7:0] scroll = 0;
always @(posedge clk) if (line_start && v == 0) scroll <= scroll_in ^ 8'h03;

reg  [7:0] sx;
wire       back_top = back_first && (back_d != 0);
wire [7:0] d = ((cars_d != 0) && !back_top) ? cars_d : back_d;
wire       dot = d[sx[1:0]];

always @(posedge clk) begin
	pix_ce <= 0;
	if (sub == 4'd0) sx <= h + scroll;
	if (sub == 4'd1) vram_a <= {v, sx[7:2]};
	if (sub == 4'd4) begin
		pix_ce <= 1;
		pix_on <= (h >= 8'd48) && !vblank;
		pix_x  <= h - 8'd48;
		pix_y  <= v - 8'd16;
		pix    <= (dot && d[7:5] != 0) ? {d[4], d[7:5]} : 4'd0;
	end
end

endmodule
