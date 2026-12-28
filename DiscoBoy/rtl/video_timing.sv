//============================================================================
//  Disco Boy video timing
//
//  No measurement of this board is known. A board with the same two crystals
//  (12 and 10 MHz) and the same kind of picture gives 59.09 Hz: 264 lines at
//  15.625 kHz come nearest. The picture is 384 x 240 on a monitor turned on its
//  side, lines 8 to 247. The pixels are as wide as on the Mitchell boards this
//  hardware was copied from: 8 MHz, 512 per line.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter [9:0] HT = 10'd512, parameter [8:0] VT = 9'd264)
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [9:0] h = 0,    // picture is 0-383
	output reg [8:0] v = 9'd240,
	output           line_end,

	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// Placed to centre the picture
localparam [9:0] HS_LEN   = 10'd38;
localparam [9:0] HS_START = 10'd384 + (HT - 10'd384 - HS_LEN) / 10'd2;
localparam [8:0] VS_LEN   = 9'd3;
localparam [8:0] VS_START = 9'd248 + (VT - 9'd240 - VS_LEN) / 9'd2 - 9'd1;

assign line_end = ce_pix && (h == HT - 10'd1);
assign vblank = (v < 9'd8) || (v >= 9'd248);

// moving the sync later moves the picture earlier on the screen
wire [9:0] hs_start = HS_START - {{5{h_adj[3]}}, h_adj, 1'b0};
wire [8:0] vs_first = VS_START - {{5{v_adj[3]}}, v_adj};
wire [8:0] vs_line  = (v < 9'd8) ? v + VT - vs_first : v - vs_first;   // lines since the start of the pulse
wire       vs_on    = (vs_line < VS_LEN);

always @(posedge clk) if (ce_pix) begin
	if (line_end) begin
		h <= 0;
		v <= (v == VT - 9'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= vs_on;
end

endmodule
