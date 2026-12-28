//============================================================================
//  Sky Fox, video timing
//
//  7.159 MHz dots (14.31818 MHz crystal / 2), 448 dots per line, 255 lines:
//  15.98 kHz and 62.67 Hz. The picture is 320 x 224 on a monitor turned on
//  its side. Of all this only the picture size and the frame rate (62.65 Hz,
//  measured on a board) are known. The dot clock and the counts are chosen to
//  fit them, see README.
//
//  h and v count in the coordinates of the sprites: the picture starts at 96, 16.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 9'd64,  // 64-511, picture is 96-415
	output reg [7:0] v = 0,      // 0-254, picture is 16-239

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] HS_START = 9'd448, HS_LEN = 9'd34;
localparam [7:0] VS_START = 8'd247, VS_LEN = 8'd3;

assign hblank = h < 9'd96 || h >= 9'd416;
assign vblank = v < 8'd16 || v >= 8'd240;

// a new position is taken in the middle of the picture, away from both syncs
reg  [3:0] h_pos = 0, v_pos = 0;

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [7:0] vs_line  = VS_START - {{4{v_pos[3]}}, v_pos};      // 240-255
wire [7:0] vs_start = (vs_line == 8'd255) ? 8'd0 : vs_line;
reg  [1:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	if (v == 8'd128 && h == 9'd64) begin h_pos <= h_adj; v_pos <= v_adj; end

	if (h == 9'd511) begin
		h <= 9'd64;
		v <= (v == 8'd254) ? 8'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) begin
		if (v == vs_start) begin vsync <= 1; vs_cnt <= VS_LEN[1:0] - 1'd1; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
