//============================================================================
//  Nichibutsu Wiping video timing
//
//  Pixel clock 6.144 MHz (18.432 MHz / 3), 384 pixels per line, 264 lines:
//  16.0 kHz, 60.6 Hz. The picture is 288 x 224 on a monitor turned on its side.
//
//  From the Rug Rats schematics (Nichibutsu WP-2, sheet 2): the counters 4C, 4B
//  and 5A run from 128 to 511, and 4C, 3C and 3B from 248 to 511. The picture is
//  288 x 224, H SYNC lasts 32 pixels and V SYNC 8 lines, and the line counter
//  steps at the end of H SYNC. No schematics are known for the two later boards,
//  they are taken to have the same timing.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The counters give 384 x 264 and the sync pulses 32 pixels and 8 lines, from the Rug Rats
// schematics (WP-2).
module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-287
	output reg [8:0] v = 0,    // 0-263, picture is 0-223

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd288;
localparam [8:0] H_TOTAL   = 9'd384;
localparam [8:0] V_VISIBLE = 9'd224;
localparam [8:0] V_TOTAL   = 9'd264;

localparam [8:0] HS_START  = 9'd312;
localparam [8:0] HS_LEN    = 9'd32;
localparam [8:0] VS_START  = 9'd239;
localparam [8:0] VS_LEN    = 9'd8;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// moving the sync later moves the picture earlier on the screen; a new position
// waits for the top of the picture, so that it never cuts a sync pulse
reg  [3:0] h_pos = 0, v_pos = 0;
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

always @(posedge clk) if (ce_pix) begin
	if (!v && !h) {h_pos, v_pos} <= {h_adj, v_adj};

	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start + HS_LEN) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
