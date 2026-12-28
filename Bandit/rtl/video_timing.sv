//============================================================================
//  Bandit picture timing: 256 dots of 384, 240 lines of 272 at 6 MHz dots,
//  which is 15.625 kHz and 57.44 Hz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 4 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps. New values count from line 1 on

	output reg [8:0] h = 0,    // picture is 0-255
	output reg [8:0] v = 9'd248,   // picture is 8-247
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HT = 9'd384, HS_LEN = 9'd28, HS_START = 9'd302;
localparam [8:0] VT = 9'd272, VS_LEN = 9'd4,  VS_START = 9'd259;

assign line_end = ce_pix && (h == HT - 9'd1);
assign hblank = h[8];
assign vblank = (v < 9'd8) || (v >= 9'd248);

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{3{h_adj[3]}}, h_adj, 2'b00};
wire [8:0] vs_first = VS_START - {{5{v_adj[3]}}, v_adj};
reg  [8:0] hs_at = HS_START, vs_at = VS_START;
wire [8:0] vs_line  = v - vs_at;                                   // lines since the start of the pulse
wire       vs_on    = (vs_line < VS_LEN);

always @(posedge clk) if (ce_pix) begin
	if (line_end) begin
		h <= 0;
		v <= (v == VT - 9'd1) ? 9'd0 : v + 1'd1;
		// The menu acts at this one point, in the blanking and far from both sync pulses
		if (v == 0) begin hs_at <= hs_start; vs_at <= vs_first; end
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_at) && (h < hs_at + HS_LEN);
	if (h == hs_at) vsync <= vs_on;
end

endmodule
