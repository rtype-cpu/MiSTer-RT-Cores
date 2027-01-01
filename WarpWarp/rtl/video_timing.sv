//============================================================================
//  Namco Gee Bee / Warp & Warp video timing
//
//  Pixel clock 6.144 MHz (18.432 MHz / 3), 384 pixels per line, 264 lines:
//  16.0 kHz, 60.6 Hz. The picture is 272 x 224 on a monitor turned on its side.
//
//  From the Warp & Warp schematics (Rock-Ola, sheet 2): the counters 5L and 5N
//  give 384 pixels, 5N and 5K 264 lines. H SYNC lasts 32 pixels and starts 32
//  after the end of the picture. The line counter steps at its start. V SYNC
//  lasts 8 lines. The Gee Bee schematics (Gremlin 825-0001, sheet 8) show the
//  same circuit.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

// H SYNC is 32 pixels long and V SYNC 8 lines, from the schematics (Warp & Warp sheet 2, Gee
// Bee sheet 8).
module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-271
	output reg [8:0] v = 0,    // 0-263, picture is 0-223

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd272;
localparam [8:0] H_TOTAL   = 9'd384;
localparam [8:0] V_VISIBLE = 9'd224;
localparam [8:0] V_TOTAL   = 9'd264;

localparam [8:0] HS_START  = 9'd304;
localparam [8:0] HS_LEN    = 9'd32;
localparam [8:0] VS_START  = 9'd239;
localparam [8:0] VS_LEN    = 9'd8;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_adj[3]}}, v_adj};

always @(posedge clk) if (ce_pix) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
