//============================================================================
//  Omori Car Jamboree board, video timing
//
//  Pixel clock 6.144 MHz (18.432 MHz crystal / 3), 384 dots per line, 264 lines:
//  16.000 kHz and 60.606 Hz. The counts are those MAME gives for Omori's Popper
//  board of the same year, which has the same crystal and a very similar picture
//  circuit. They are not measured on a Car Jamboree board.
//  The picture is 256 x 224 on a monitor turned on its side.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-255
	output reg [8:0] v = 0,    // 0-263, picture is 16-239

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL  = 9'd384;
localparam [8:0] V_TOTAL  = 9'd264;

// The position of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START = 9'd300;
localparam [8:0] HS_LEN   = 9'd29;
localparam [8:0] VS_START = 9'd252;
localparam [8:0] VS_LEN   = 9'd4;

assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// moving the sync later moves the picture earlier on the screen
// a new position is taken in the middle of the picture, so that no pulse is cut
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 9'd0 && v == 9'd128) begin
	h_pos <= h_adj;
	v_pos <= v_adj;
end
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};
wire [8:0] vs_line  = (v < 9'd16) ? v + V_TOTAL : v;      // so that the pulse may pass line 263

always @(posedge clk) if (ce_pix) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (vs_line >= vs_start) && (vs_line < vs_start + VS_LEN);
end

endmodule
