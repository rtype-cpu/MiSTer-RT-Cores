//============================================================================
//  Video timing: 384 x 264 at 6 MHz, 15.625 kHz and 59.19 Hz
//
//  An assumption. The board has a 24 MHz crystal and Konami's boards of the
//  time use these totals; nobody has published a measurement of this one.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,        // signed, moves the picture by 2 pixels
	input      [3:0] v_adj,        // signed, by 1 line

	output reg [8:0] h = 0,        // 0-383, picture 0-255
	output reg [8:0] v = 0,        // 0-263, picture 0-223

	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_LAST = 9'd383, V_LAST = 9'd263;
localparam [8:0] HS_START = 9'd304, HS_LEN = 9'd32;
localparam [8:0] VS_START = 9'd240;
localparam [3:0] VS_LEN = 4'd8;

// a later sync moves the picture towards the start of the line
// taken between two pictures, so that a change neither loses a sync nor makes an extra one
reg  [3:0] ha = 0, va = 0;
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_start = VS_START - {{5{va[3]}}, va};
reg  [3:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	if (h == H_LAST) begin
		h <= 0;
		v <= (v == V_LAST) ? 9'd0 : v + 1'd1;
		if (v == V_LAST) {ha, va} <= {h_adj, v_adj};
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) begin
		if (v == vs_start) begin
			vsync  <= 1;
			vs_cnt <= VS_LEN - 1'd1;
		end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
