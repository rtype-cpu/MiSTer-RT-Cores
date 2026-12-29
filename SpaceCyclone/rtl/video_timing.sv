//============================================================================
//  Space Cyclone picture timing
//
//  The board has a crystal of 9.987 MHz. Half of it is the dot clock of
//  Taito's 8080 boards, whose sync chain is documented: 320 dots x 262 lines,
//  256 x 224 visible. That gives 15.605 kHz and 59.56 Hz.
//
//  h and v are always this timing, and the game only sees these. The dots of
//  the picture have a counter of their own, x. Normally it runs along with h.
//  "Shorter picture" is not on the board: the 256 dots are sent faster, in 15/16
//  or 7/8 of the time, in the middle of the place where they were. The sync
//  pulses and the length of a line stay the same.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing #(parameter [3:0] STEP = 4'd1)
(
	input            clk,
	input            ce,        // every 8 clocks (8 / STEP)
	input            as_mame,   // simulation: 83333 1/3 dots for each picture, 60 Hz as in MAME

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps
	input      [1:0] shorter,   // 0 board, 1 15/16, 2 7/8. Not 0 needs STEP 1

	output reg [8:0] h = 0,     // 0-319
	output reg [8:0] v = 0,     // 0-261, picture is 0-223

	output           ce_pix,    // dot clock of the picture
	output reg [7:0] x = 0,     // dot of the picture
	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] HS_START = 9'd272, HS_LEN = 9'd24;   // 4.8 us
localparam [8:0] VS_START = 9'd236, VS_LEN = 9'd4;

assign vblank = v >= 9'd224;

// New settings are taken over here: after the last dot, before any hsync, after any vsync
wire       take = ce && (h == 9'd256) && (v == 9'd255);
reg  [3:0] h_pos = 0, v_pos = 0;
reg  [1:0] mode = 0;
always @(posedge clk) if (take) begin
	h_pos <= h_adj;
	v_pos <= v_adj;
	mode  <= (shorter == 2'd3) ? 2'd2 : shorter;
end

wire [8:0] v_last   = as_mame ? 9'd259 : 9'd261;
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

reg  [7:0] wait_cnt = 0;
reg  [1:0] third = 0;
wire       hold = as_mame && (v == 9'd250) && (h == 9'd100) && (wait_cnt != ((third == 2) ? 8'd134 : 8'd133));

always @(posedge clk) if (ce) begin
	wait_cnt <= hold ? wait_cnt + 1'd1 : 8'd0;
	if (!hold) begin
		if (h == 9'd319) begin
			h <= 0;
			v <= (v == v_last) ? 9'd0 : v + 1'd1;
			if (v == v_last) third <= (third == 2) ? 2'd0 : third + 1'd1;
		end
		else h <= h + 1'd1;
	end

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

// Dots of the picture: 8 clocks, 8 and 7 in turn, or 7. They begin with h = 0, 8 or 16 and end
// together with a ce again. In the blanking ce_pix is ce.
reg        shown = 1;
reg  [3:0] n = 0;
wire [3:0] len  = 4'd8 - {3'd0, mode[1] | (mode[0] & x[0])};
wire       last = (n == len - STEP);
wire       start = ce && !hold && (h == ((mode == 0) ? 9'd319 : (mode == 2'd1) ? 9'd7 : 9'd15));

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
