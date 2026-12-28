//============================================================================
//  Video timing: 10 MHz dots, 640 x 264, 512 x 240 visible
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// 20 MHz / 2 dots, 15.625 kHz lines (the NMI of the board, 7812.5 Hz, is half
// of that), 59.19 Hz. The number of lines is not measured.
module video_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,         // signed, steps of 2 dots
	input      [3:0] v_adj,         // signed, lines
	input      [1:0] shorten,       // 0 off, 1 6 % shorter, 2 12 %
	output           ce_out,        // for the picture: the same as ce_pix when shorten is 0
	output     [9:0] x,             // the dot shown
	output reg [9:0] h = 0,         // 0-511 visible
	output reg [8:0] v = 9'd248,    // 8-247 visible
	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0,
	output           vbl_tick       // one clock, start of the vertical blanking
);

wire h_end = h == 10'd639;
assign vbl_tick = ce_pix & h_end & (v == 9'd247);

// new values count from line 5 on: after the sync of any position and before the picture
reg [3:0] ha = 0, va = 0;
reg [1:0] mode = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 9'd5) begin ha <= h_adj; va <= v_adj; mode <= shorten; end
shorter shorter (.clk(clk), .ce(ce_pix), .h(h), .mode(mode), .ce_pix(ce_out), .x(x));

wire [9:0] hs = 10'd540 - {{5{ha[3]}}, ha, 1'b0};
// 248 to 263: all 16 values are in the blanking, the sync may go on in lines 0 and 1
wire [8:0] vs = 9'd255 - {{5{va[3]}}, va};
reg  [1:0] vs_left = 0;

always @(posedge clk) if (ce_pix) begin
	h <= h_end ? 10'd0 : h + 1'd1;
	if (h_end) v <= (v == 9'd263) ? 9'd0 : v + 1'd1;

	// one dot after v, like the picture
	vblank <= v < 9'd8 || v >= 9'd248;
	if (h == hs) begin
		hsync <= 1;
		if (v == vs) begin vsync <= 1; vs_left <= 2'd2; end
		else if (vs_left != 0) vs_left <= vs_left - 1'd1;
		else vsync <= 0;
	end
	if (h == hs + 10'd47) hsync <= 0;
end
always @(posedge clk) if (ce_out) hblank <= x >= 10'd512;

endmodule
