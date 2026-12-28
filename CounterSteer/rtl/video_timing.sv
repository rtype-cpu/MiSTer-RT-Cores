//============================================================================
//  Counter Steer video timing
//
//  Pixel clock 6 MHz, 384 pixels per line, 272 lines: 15.625 kHz, 57.445 Hz,
//  the timing of Data East's other boards with a 12 MHz crystal (Chanbara, Burger
//  Time, Break Thru). It was not measured on a Counter Steer. The picture is
//  256 x 240 on a monitor turned on its side. The place of the sync pulses is
//  not known, here they are in the middle of the blanking.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,          // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,          // signed, 1 line steps

	output reg [8:0] h = 0,          // 0-383, picture is 0-255
	output reg [8:0] v = 9'd240,     // 0-271, picture is 8-247
	output           line_end,
	output           frame_end,      // one clock, start of the vertical blanking

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS_START = 9'd304, HS_LEN = 9'd32, VS_START = 9'd255, VS_LEN = 9'd8;

assign line_end  = ce_pix && (h == 9'd383);
assign hblank    = h[8];
assign vblank    = (v < 9'd8) || (v >= 9'd248);
assign frame_end = line_end && (v == 9'd247);

// Moving the sync later moves the picture earlier on the screen. A new place is
// taken over at the start of the blanking, where no sync pulse is under way.
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (frame_end) begin ha <= h_adj; va <= v_adj; end
wire [8:0] hs_pos = h - HS_START + {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_pos = v - VS_START + {{5{va[3]}}, va};

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 9'd0 : h + 1'd1;
	if (line_end) v <= (v == 9'd271) ? 9'd0 : v + 1'd1;

	hsync <= (hs_pos < HS_LEN);
	if (hs_pos == 0) vsync <= (vs_pos < VS_LEN);
end

endmodule
