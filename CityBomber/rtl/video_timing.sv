//============================================================================
//  City Bomber picture timing: 384 dots of 6.144 MHz, 264 lines = 16.000 kHz,
//  60.606 Hz. Shown are dots 0-255 of lines 16-239. The sync pulse is on lines
//  256-263, 16 lines after the last shown line and 16 before the first, as
//  measured on the sister boards. The place of the line sync is not known.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 3 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [8:0] v = 9'd240,
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HT = 9'd384, HS_LEN = 9'd29, HS_START = 9'd299;
localparam [8:0] VT = 9'd264, VS_LEN = 9'd8,  VS_START = 9'd256;

assign line_end = ce_pix && (h == HT - 9'd1);
assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// A new setting is taken over in the middle of the picture, one step a picture, so
// that no sync pulse is lost or cut.
reg signed [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_end && v == 9'd128) begin
	if (ha < $signed(h_adj)) ha <= ha + 1'd1; else if (ha > $signed(h_adj)) ha <= ha - 1'd1;
	if (va < $signed(v_adj)) va <= va + 1'd1; else if (va > $signed(v_adj)) va <= va - 1'd1;
end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hx = {{5{ha[3]}}, ha};
wire [8:0] hs_start = HS_START - {hx[7:0], 1'b0} - hx;
wire [8:0] vs_first = VS_START - {{5{va[3]}}, va};
wire [8:0] vs_line  = (v < 9'd16) ? v + VT - vs_first : v - vs_first;  // lines since the start of the pulse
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
