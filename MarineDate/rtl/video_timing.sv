//============================================================================
//  Marine Date video timing
//
//  Pixel clock 4.9935 MHz (9.987 MHz / 2), 320 pixels per line, 262 lines:
//  15.605 kHz, 59.56 Hz, as on Taito's Crazy Balloon board, which has the same
//  crystal and the same collision chip. The picture is 256 x 224 on a monitor
//  turned on its side, lines 32 to 255 of the line counter.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            mame,       // simulation only: 328 x 263, the frame length of MAME

	input      [3:0] h_adj,      // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,      // signed, 1 line steps
	input      [1:0] shorter,    // 1, 2: the picture comes one line later from a buffer, see shorter.sv
	output reg [1:0] mode = 0,   // shorter, as it counts now

	output reg [8:0] h = 0,      // 0-319, picture is 0-255
	output reg [8:0] v = 9'd256, // 0-261, picture is 32-255

	output           quiet,      // one clock just after the picture, far from both syncs

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

wire [8:0] h_last = mame ? 9'd327 : 9'd319;
wire [8:0] v_last = mame ? 9'd262 : 9'd261;

// Where the sync pulses sit inside the blanking is not known from the board,
// so they are placed to centre the picture.
localparam [8:0] HS_START = 9'd276;
localparam [8:0] HS_LEN   = 9'd24;     // 4.8 us
localparam [8:0] VS_LEN   = 9'd3;

assign hblank = h[8];
assign vblank = (v < 9'd32) || v[8];

// lines since the start of the vertical blanking (38 lines long)
wire [8:0] vb = v[8] ? {1'b0, v[7:0]} : v + (mame ? 9'd7 : 9'd6);

// New positions count from one point in each picture on, so that no sync pulse is ever cut.
assign quiet = ce_pix && (h == 0) && (v == 9'd258);
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (quiet) begin ha <= h_adj; va <= v_adj; mode <= (shorter == 2'd3) ? 2'd2 : shorter; end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_start = 9'd16 - {{5{va[3]}}, va} + (mode != 0);

always @(posedge clk) if (ce_pix) begin
	if (h == h_last) begin
		h <= 0;
		v <= (v == v_last) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= vblank && (vb >= vs_start) && (vb < vs_start + VS_LEN);
end

endmodule
