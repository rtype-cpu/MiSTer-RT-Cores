//============================================================================
//  Beam Invader / Dora-chan video timing
//
//  Pixel clock 4.866 MHz (9.732 MHz / 2), 312 pixels per line, 260 lines:
//  15.596 kHz, 59.99 Hz. The number of pixels and lines is a guess: only the
//  crystal and "about 60 Hz" are known. The picture is 256 pixels wide on a
//  monitor turned on its side; lines 8 to 247 (Dora-chan) or 16 to 231.
//
//  h and v are always this timing, and the game only sees these. The dots of the
//  picture have a counter of their own, x. Normally it runs along with h.
//  "Shorter picture" is not on the board: the 256 dots are sent faster, in 15/16
//  or 7/8 of the time, in the middle of the place where they were. The sync
//  pulses and the length of a line stay the same.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter [3:0] STEP = 4'd1)
(
	input            clk,
	input            ce,         // every 8 clocks (8 / STEP)
	input            restart,    // simulation only: go to the first line after the picture

	input            tall,       // 240 lines instead of 216
	input      [3:0] h_adj,      // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,      // signed, 1 line steps
	input      [1:0] shorter,    // 0 board, 1 15/16, 2 7/8. Not 0 needs STEP 1

	output reg [8:0] h = 0,      // 0-311, picture is 0-255
	output reg [8:0] v = 9'd248, // 0-259
	output           line_end,

	output           ce_pix,     // dot clock of the picture
	output reg [7:0] x = 0,      // dot of the picture
	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// Where the sync pulses sit inside the blanking is not known from the board,
// so they are placed to centre the picture. For every setting they stay
// inside the blanking.
localparam [8:0] HS_START = 9'd271;
localparam [8:0] HS_LEN   = 9'd23;
localparam [8:0] VS_START = 9'd255;
localparam [8:0] VS_LEN   = 9'd3;
localparam [8:0] LINES    = 9'd260;

assign line_end = ce && (h == 9'd311);
assign vblank = tall ? (v < 9'd8 || v >= 9'd248) : (v < 9'd16 || v >= 9'd232);

// New settings are taken over once per picture at the end of line 128: after the last dot,
// before any hsync and far from vsync. No pulse and no line of dots is ever cut.
reg [3:0] ha = 0, va = 0;
reg [1:0] mode = 0;
always @(posedge clk) if (ce && v == 9'd128 && h == 9'd256) begin
	ha   <= h_adj;
	va   <= v_adj;
	mode <= (shorter == 2'd3) ? 2'd2 : shorter;
end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_first = VS_START - {{5{va[3]}}, va};             // 248-263
wire [8:0] v_long   = (v < 9'd16) ? v + LINES : v;                   // 16-275
wire       vs_on    = (v_long >= vs_first) && (v_long < vs_first + VS_LEN);

always @(posedge clk) begin
	if (ce) begin
		if (line_end) begin
			h <= 0;
			v <= (v == LINES - 1'd1) ? 9'd0 : v + 1'd1;
		end
		else h <= h + 1'd1;

		hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
		if (h == hs_start) vsync <= vs_on;
	end
	if (restart) begin h <= 0; v <= tall ? 9'd248 : 9'd232; end
end

// Dots of the picture: 8 clocks, 8 and 7 in turn, or 7. They begin with h = 0, 8 or 16 and end
// together with a ce again. In the blanking ce_pix is ce.
reg        shown = 0;
reg  [3:0] n = 0;
wire [3:0] len   = 4'd8 - {3'd0, mode[1] | (mode[0] & x[0])};
wire       last  = (n == len - STEP);
wire       start = ce && (h == ((mode == 0) ? 9'd311 : (mode == 2'd1) ? 9'd7 : 9'd15));

assign ce_pix = shown ? last : ce;
assign hblank = ~shown;

always @(posedge clk) begin
	if (start) begin shown <= 1; x <= 0; n <= 0; end
	else if (shown) begin
		n <= last ? 4'd0 : n + STEP;
		if (last) begin
			x <= x + 1'd1;
			if (&x) shown <= 0;
		end
	end
end

endmodule
