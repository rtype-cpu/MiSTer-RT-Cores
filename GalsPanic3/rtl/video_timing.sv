//============================================================================
//  Gals Panic 3 video timing
//
//  No measurement of this board is known. Jackie Chan, a Kaneko board of the
//  same year with the same crystal (28.6363 MHz), the same BABY004 timing chip
//  and the same sprite chips, was measured: 15.5561 kHz, 59.601 Hz. With a
//  pixel clock of 28.6363 / 4 MHz that is 460 pixels and 261 lines.
//  The picture is 320 x 240 on a monitor turned on its side.
//
//  The scroll values the program uses show that the counters of the picture
//  chips are at 11 in the first line of the picture, so line 0 is taken to be
//  11 lines before it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter PD = 8, HT = 460, VT = 261, TOP = 11)
(
	input            clk,
	input            stop,           // waits before the first line (comparison with MAME)
	input      [3:0] h_adj,          // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,          // signed, 1 line steps

	output           ce_pix,
	output           line_start,     // one clock at the start of each line
	output reg [9:0] h = 0,          // picture is 0-319
	output reg [9:0] v = 0,          // picture is TOP to TOP + 239

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [9:0] HS_LEN   = 10'd34;
localparam [9:0] HS_START = 10'd320 + (HT - 10'd320 - HS_LEN) / 10'd2;
localparam [9:0] VS_LEN   = 10'd3;
localparam [9:0] VS_START = TOP + 240 + (VT - 240 - VS_LEN) / 2 - 1;

reg  [3:0] div = 0;
assign ce_pix     = (div == 0);
assign line_start = ce_pix && (h == 0);
wire   line_end   = ce_pix && (h == HT - 1);

assign hblank = (h >= 10'd320);
assign vblank = (v < TOP) || (v >= TOP + 240);

// a new position is taken over inside the picture, so that no sync pulse is cut or doubled
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_start && v == TOP + 100) begin ha <= h_adj; va <= v_adj; end
wire [9:0] hs_start = HS_START - {{5{ha[3]}}, ha, 1'b0};
wire [9:0] vs_first = VS_START - {{6{va[3]}}, va};
wire [9:0] vs_next  = vs_first >= VT ? vs_first - VT[9:0] : vs_first;
wire [9:0] vs_line  = v >= vs_next ? v - vs_next : v + VT[9:0] - vs_next;

always @(posedge clk) begin
	div <= div == PD - 1 ? 4'd0 : div + 1'd1;
	if (ce_pix) begin
		if (line_end) begin
			h <= 0;
			v <= v == VT - 1 ? 10'd0 : v + 1'd1;
		end
		else h <= h + 1'd1;
		hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
		if (h == hs_start) vsync <= vs_line < VS_LEN;
	end
	if (stop) begin div <= 4'd1; h <= 0; v <= 0; end
end

endmodule
