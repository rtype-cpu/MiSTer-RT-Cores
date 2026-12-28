//============================================================================
//  Metal Freezer, video timing
//
//  Dot clock 6 MHz (12 MHz crystal / 2), 384 dots per line and 262 lines:
//  15.625 kHz and 59.64 Hz. The counts are assumed, not measured on this
//  board. Raiden, Seibu's next board with a 12 MHz crystal, was measured at
//  59.60 Hz, which fits them.
//  The picture is 256 x 224 on a monitor turned on its side.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            mame_rate, // simulation: 256 lines of 390.625 dots, exactly 60 Hz as in MAME

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, picture is 0-255
	output reg [8:0] v = 0,     // 0-261, picture is 16-239

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL = 9'd384, V_TOTAL = 9'd262;

// The place of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START = 9'd300, HS_LEN = 9'd28;
localparam [8:0] VS_START = 9'd251, VS_LEN = 9'd3;

assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};
wire [8:0] vs_wide  = VS_START - {{5{v_adj[3]}}, v_adj};
reg  [1:0] vs_cnt = 0;

wire       longer = (v[2:0] != 3'd0) && (v[2:0] != 3'd3) && (v[2:0] != 3'd6);   // 5 lines of 8
wire [8:0] h_last = !mame_rate ? H_TOTAL - 1'd1 : longer ? 9'd390 : 9'd389;
wire [8:0] v_last = !mame_rate ? V_TOTAL - 1'd1 : 9'd255;

always @(posedge clk) if (ce_pix) begin
	if (h == h_last) begin
		h <= 0;
		v <= (v == v_last) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) begin
		if (v == vs_wide) begin vsync <= 1; vs_cnt <= VS_LEN[1:0]; end
		else if (vs_cnt > 1) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
