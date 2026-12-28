//============================================================================
//  Fail Gate video timing
//
//  Pixel clock 6 MHz (12 MHz / 2), 392 pixels per line, 256 lines: 15.31 kHz,
//  59.8 Hz. Not measured on this board: two boards of the same maker and years
//  are known to have 256 lines, 15.37 kHz / 60 Hz (Dead Angle) and
//  15.258 kHz / 59.6 Hz (Cabal). The picture is 256 x 224, lines 16 to 239.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,         // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,         // signed, 1 line steps

	output reg [8:0] h = 0,         // picture is 0-255
	output reg [7:0] v = 8'd239,
	output           line_end,
	output           pre_end,       // 4 pixels before the end of the line

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

`ifdef MAME_RULES
// 256 lines in exactly 1/60 s, as in MAME: 390.625 pixels per line
reg  [2:0] frac = 0;
wire [3:0] sum  = frac + 4'd5;
wire [8:0] last = sum[3] ? 9'd390 : 9'd389;
always @(posedge clk) if (line_end) frac <= (v == 8'd255) ? 3'd0 : sum[2:0];
`else
localparam [8:0] last = 9'd391;
`endif

// The place of the sync pulses is not known. They are placed to centre the picture.
localparam [8:0] HS_START = 9'd302, HS_LEN = 9'd28;
localparam [7:0] VS_START = 8'd248, VS_LEN = 8'd3;

assign line_end = ce_pix && (h == last);
assign pre_end  = ce_pix && (h == last - 9'd4);
assign hblank   = h[8];
assign vblank   = (v < 8'd16) || (v >= 8'd240);

// New positions are taken over in the middle of the picture, far from both sync
// pulses, so that a change never cuts a pulse.
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_end && v == 8'd120) {ha, va} <= {h_adj, v_adj};

// a later sync moves the picture back on the screen
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [7:0] vs_line  = v - (VS_START - {{4{va[3]}}, va});     // lines since the start of the pulse

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 9'd0 : h + 1'd1;
	if (line_end) v <= v + 1'd1;
	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (vs_line < VS_LEN);
end

endmodule
