//============================================================================
//  Mighty Guy video timing
//
//  Pixel clock 6 MHz (12 MHz / 2), 384 pixels per line, 263 lines: 15.625 kHz,
//  59.41 Hz, as measured on the sister boards Galivan and Terra Cresta.
//  The picture is 256 x 224 on a monitor turned on its side, lines 16 to 239.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter [8:0] HT = 9'd384, VT = 9'd263)
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // picture is 0-255
	output reg [8:0] v = 9'd230,
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// Where the sync pulses sit inside the blanking is not known from the board,
// so they are placed to centre the picture.
localparam [8:0] HS_START = 9'd305;
localparam [8:0] HS_LEN   = 9'd29;
localparam [8:0] VS_START = 9'd254;
localparam [8:0] VS_LEN   = 9'd3;

assign line_end = ce_pix && (h == HT - 9'd1);
assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// A new position is taken over on one line in the middle of the picture, far
// from both pulses, so that no pulse is cut or sent twice.
reg [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && v == 9'd100 && h == 9'd0) begin
	h_pos <= h_adj;
	v_pos <= v_adj;
end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_first = VS_START - {{5{v_pos[3]}}, v_pos};
wire [8:0] vs_line  = (v < 9'd16) ? v + VT - vs_first : v - vs_first;   // lines since the start of the pulse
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
