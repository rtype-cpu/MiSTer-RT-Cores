//============================================================================
//  Video timing of the Space Guerrilla boards
//
//  Dot clock 5 MHz (20 MHz crystal / 4), 320 dots per line, 262 lines:
//  15.625 kHz, 59.64 Hz. NOT MEASURED: only the crystal, the 256 x 224 picture
//  and the interrupt of about 60 Hz are known. These are the round numbers
//  that fit them.
//
//    line    0-255 picture, 264-287 sync, back to 0 at 320
//    screen  32-255 picture, 256-261 and 0-31 blank, 5-7 sync
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps, 4 to 7 are taken as 3
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [8:0] v = 0,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_TOTAL = 9'd320, HS_START = 9'd264, HS_LEN = 9'd24;
localparam [8:0] V_TOTAL = 9'd262, VS_START = 9'd5, VS_LEN = 9'd3;

assign hblank = h[8];
assign vblank = v[8] || (v[7:5] == 3'd0);

wire h_end = (h == H_TOTAL - 1'd1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;
wire [8:0] v_next = !h_end ? v : (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;

// Moving the sync later moves the picture earlier on the screen. The places
// are 258-280 in the line, and 260 to 261 and 0 to 13 in the screen. More than
// 3 would leave no room between the picture and the sync, so 3 is the limit.
// A new place is taken over in the middle of the picture, away from all of
// these, so that no pulse is lost, doubled or cut.
reg [3:0] h_set = 0, v_set = 0;
always @(posedge clk) if (ce_pix && h == 9'd128 && v == 9'd144) begin
	h_set <= (h_adj[3:2] == 2'b01) ? 4'd3 : h_adj;
	v_set <= v_adj;
end
wire [8:0] hs_at = HS_START - {{4{h_set[3]}}, h_set, 1'b0};
wire [8:0] vs_up = VS_START - {{5{v_set[3]}}, v_set};
wire [8:0] vs_at = vs_up[8] ? vs_up + V_TOTAL : vs_up;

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
