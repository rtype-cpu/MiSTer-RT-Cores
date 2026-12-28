//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 256 pixels of a line are kept and put out during the next line, in 15/16
//  or 7/8 of their time and in the middle of the place where they were. The
//  length of a line, the sync pulses and everything the game sees stay as they
//  are. The picture sync comes one line later as well (video_timing.sv), so the
//  picture does not move the other way.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input             clk,
	input             ce,         // every 8 clocks
	input       [1:0] mode,       // 0 off, 1 15/16, 2 7/8

	input       [8:0] h,          // picture is 0-255
	input       [8:0] v,          // picture is 32-255
	input      [23:0] c,          // colour of the pixel before h
	input             c_hb,       // its blanking and sync
	input             c_vb,
	input             c_hs,
	input             c_vs,

	output            ce_pix,
	output reg [23:0] rgb,        // changes with ce_pix
	output reg        hblank,
	output reg        vblank,
	output reg        hsync = 0,
	output reg        vsync = 0
);

reg         shown = 0;
reg   [7:0] x = 0;
reg   [2:0] n = 0;
wire [23:0] q;
wire  [7:0] x_in = h[7:0] - 8'd1;
rom #(9, 24) line (.clk(clk), .we(ce & ~c_hb & ~c_vb), .waddr({v[0], x_in}), .din(c), .addr({~v[0], x}), .dout(q));

// Pixels of 8 and 7 clocks in turn, or of 7. 256 of them take 240 or 224 ce, so they begin and
// end together with one. In the blanking ce_pix is ce.
wire       last  = (n == ((mode[1] | x[0]) ? 3'd6 : 3'd7));
wire       start = ce && (mode != 0) && (h == (mode[1] ? 9'd16 : 9'd8));

always @(posedge clk) begin
	n <= last ? 3'd0 : n + 1'd1;
	if (shown & last) begin
		x <= x + 1'd1;
		if (x == 8'd255) shown <= 0;
	end
	if (start) begin shown <= 1; x <= 0; n <= 0; end
end

assign ce_pix = shown ? last : ce;

wire hb = (mode != 0) ? ~shown : c_hb;
wire vb = (mode != 0) ? (v < 9'd33) || (v > 9'd256) : c_vb;
always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : (mode != 0) ? q : c;
	hblank <= hb;
	vblank <= vb;
	hsync  <= c_hs;
	vsync  <= c_vs;
end

endmodule
