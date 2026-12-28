//============================================================================
//  Video timing of the Sun Electronics SIV-01 board
//
//  Pixel clock is crystal / 2 (5 MHz), 320 pixels per line, 260 lines:
//  15.625 kHz, 60.10 Hz. The picture is 256 x 240 on a monitor on its side.
//  No schematic of this board is known. The counts are those of Route 16 and
//  Kangaroo, later boards of the same maker with the same crystal, processor
//  clock and picture size.
//
//    line    0-255 picture, 264-287 sync, back to 0 at 320
//    screen  8-247 picture, 251-253 sync, back to 0 at 260
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [8:0] v = 0,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_TOTAL = 9'd320, H_VISIBLE = 9'd256, HS_START = 9'd264, HS_LEN = 9'd24;
localparam [8:0] V_TOTAL = 9'd260, V_FIRST = 9'd8, V_LAST = 9'd247, VS_START = 9'd251, VS_LEN = 9'd3;

assign hblank = (h >= H_VISIBLE);
assign vblank = (v < V_FIRST) || (v > V_LAST);

wire h_end = (h == H_TOTAL - 1'd1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;
wire [8:0] v_next = !h_end ? v : (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;

// New positions are taken over in line 5, where neither sync can be active, so
// that changing them never cuts or doubles a sync pulse.
reg [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h_next == 0 && v_next == 9'd5) begin
	h_pos <= h_adj;
	v_pos <= v_adj;
end

// Moving the sync later moves the picture earlier on the screen. Neither
// place can leave its line or screen: 248-280 and 244-259.
wire [8:0] hs_at = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_at = VS_START - {{5{v_pos[3]}}, v_pos};

reg [4:0] hs_cnt = 0;
reg [9:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	h <= h_next;
	v <= v_next;

	if (h_next == hs_at) begin hsync <= 1; hs_cnt <= HS_LEN[4:0] - 1'd1; end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hsync <= 0;

	if (h_next == 0 && v_next == vs_at) begin vsync <= 1; vs_cnt <= 10'(H_TOTAL * VS_LEN - 1); end
	else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
	else vsync <= 0;
end

endmodule
