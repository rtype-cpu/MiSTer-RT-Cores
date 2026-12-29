//============================================================================
//  Astro Invader video timing
//
//  Pixel clock 4.9152 MHz, 320 pixels per line, 256 lines: 15.36 kHz, 60 Hz.
//  The counts follow figures 4-2 and 4-3 of the Astro Invader service manual:
//
//    The line has 40 characters of 8 pixels. 32 are read, then the counter
//    goes on to 40. The shift register shows a character one count after it
//    was read, so the picture is at 8-263. The line sync starts in character
//    35, and with it the next line begins.
//    Lines 0-31 are blank, the screen sync is in lines 8-15.
//
//  The line sync of the board is 1.6 us long. It is 4.9 us here, as monitors
//  expect, and starts at the same place.
//
//  Space King 2 and Space Intruder show 224 and 240 other lines. Their sync
//  places are not known, they are put in the middle of the blank lines.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [7:0] v_first,  // first line of the picture
	input      [7:0] v_last,
	input      [7:0] v_sync,   // first line of the screen sync
	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,
	output reg [7:0] v = 0,

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_TOTAL = 9'd320, H_FIRST = 9'd8, H_LAST = 9'd263, HS_START = 9'd280, HS_LEN = 9'd24;

assign hblank = (h < H_FIRST) || (h > H_LAST);
assign vblank = (v < v_first) || (v > v_last);

wire h_end = (h == H_TOTAL - 1'd1);
wire [8:0] h_next = h_end ? 9'd0 : h + 1'd1;
wire       line   = (h_next == HS_START);
wire [7:0] v_next = v + 1'd1;

// Moving the sync later moves the picture earlier on the screen. A new position
// is taken over in the middle of the picture, so that no sync pulse is cut,
// doubled or left out.
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 9'd128) begin
	h_pos <= h_adj;
	if (v == 8'd128) v_pos <= v_adj;
end
wire [8:0] hs_at = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [7:0] vs_at = v_sync - {{4{v_pos[3]}}, v_pos};

reg  [4:0] hs_cnt = 0;
reg [11:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	h <= h_next;
	if (line) v <= v_next;

	if (h_next == hs_at) begin hsync <= 1; hs_cnt <= HS_LEN[4:0] - 1'd1; end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hsync <= 0;

	// 8 lines long
	if (line && v_next == vs_at) begin vsync <= 1; vs_cnt <= 12'd2559; end
	else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
	else vsync <= 0;
end

endmodule
