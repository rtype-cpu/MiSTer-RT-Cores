//============================================================================
//  Video timing: 10 MHz dots, 640 x 264, 512 x 224 or 512 x 240 visible
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// 20 MHz / 2 dots, 15.625 kHz lines (the NMI of the board, 7812.5 Hz, is half
// of that), 59.19 Hz. The number of lines is not measured.
//
// Shorter picture, not on the board: for monitors that hide the ends of a line.
// The dots are sent in 15/16 or 7/8 of the time, 3 or 4 clocks for each. The
// line stays 2560 clocks long, so the line and picture rates stay as they are,
// and the middle of the picture stays where it was.
//
// Narrow picture, not on the board: for upright monitors that hide the first or
// last lines. A line takes 2488 clocks in place of 2560 (16.077 kHz) and a
// picture has 272 lines in place of 264 (59.11 Hz in place of 59.19), so the
// lines lie 3 % closer together. The middle stays where it was.
module video_timing
(
	input            clk,
	input            ce_dot,        // 10 MHz, the dots of the board
	input            leap,          // for tests: this clock counts for four
	input            tall,          // 240 lines
	input      [3:0] h_adj,         // signed, steps of 2 dots
	input      [3:0] v_adj,         // signed, lines
	input      [1:0] shorter,       // 0 off, 1 15/16, 2 or 3 7/8
	input            narrow,
	output           ce_pix,
	output reg [9:0] h = 0,         // 0-511 visible
	output reg [8:0] v = 9'd248,    // 16-239 or 8-247 visible
	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0,
	output           vbl_tick       // one clock, start of the vertical blanking
);

// The line of the board, 640 dots of 4 clocks
reg  [9:0] bh = 0;
reg        na = 0;
wire line_end = ce_dot & (bh == (na ? 10'd621 : 10'd639));
always @(posedge clk) if (ce_dot) bh <= line_end ? 10'd0 : bh + 1'd1;
wire [8:0] first = tall ? 9'd8 : 9'd16, final_line = tall ? 9'd247 : 9'd239;
assign vbl_tick = line_end & (v == final_line);

// New settings are taken over at the start of a line in the middle of the visible picture, far from
// the vertical sync and before the horizontal sync of that line: every pulse stays whole.
reg [3:0] ha = 0, va = 0;
reg [1:0] sh = 0;
always @(posedge clk) if (line_end && v == 9'd127) begin ha <= h_adj; va <= v_adj; sh <= shorter; na <= narrow; end

reg  [4:0] dot;                     // length of a dot in quarter clocks
reg  [9:0] sync, width, last;       // dots before and in the sync, last dot of the line
always @(*) case ({na, sh})
	3'd0:    {dot, sync, width, last} = {5'd16, 10'd540, 10'd47, 10'd639};
	3'd1:    {dot, sync, width, last} = {5'd15, 10'd559, 10'd50, 10'd681};
	3'd2, 3'd3: {dot, sync, width, last} = {5'd14, 10'd581, 10'd54, 10'd730};
	3'd4:    {dot, sync, width, last} = {5'd16, 10'd531, 10'd47, 10'd621};
	3'd5:    {dot, sync, width, last} = {5'd15, 10'd549, 10'd50, 10'd662};
	default: {dot, sync, width, last} = {5'd14, 10'd571, 10'd54, 10'd709};
endcase

reg  [4:0] part = 0;                // place in the dot
wire [5:0] part_next = part + (leap ? 6'd16 : 6'd4);
wire       dot_end = part_next >= dot;
// the last dot lasts until the end of the line
assign ce_pix = line_end | (dot_end & (h != last));
always @(posedge clk) part <= line_end ? 5'd0 : dot_end ? 5'(part_next - dot) : part_next[4:0];

wire [9:0] hs = sync - {{5{ha[3]}}, ha, 1'b0};
// not before the end of the picture
wire [8:0] vs = na ? (va == 4'd7 ? 9'd248 : 9'd254 - {{5{va[3]}}, va}) : va == 4'd8 ? 9'd0 : 9'd256 - {{5{va[3]}}, va};
reg  [1:0] vs_left = 0;            // lines of the pulse still to come

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 10'd0 : h + 1'd1;
	if (line_end) v <= (v == (na ? 9'd271 : 9'd263)) ? 9'd0 : v + 1'd1;

	// one dot after h and v, like the picture
	hblank <= h >= 10'd512;
	vblank <= v < first || v > final_line;
	if (h == hs) begin
		hsync <= 1;
		vsync <= (v == vs) || (vs_left != 0);
		vs_left <= (v == vs) ? 2'd2 : (vs_left != 0) ? vs_left - 1'd1 : 2'd0;
	end
	if (h == hs + width) hsync <= 0;
end

endmodule
