//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 320 pixels of a line are kept and put out during the next line, in 15/16
//  or 7/8 of their time and in the middle of the place where they were. The
//  length of a line, the sync pulses and everything the game sees stay as they
//  are. The picture sync comes one line later as well (video_timing.sv), so the
//  picture does not move the other way.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input            clk,
	input            ce,         // every 8 clocks
	input      [1:0] mode,       // 0 off, 1 15/16, 2 7/8

	input      [8:0] h,          // picture is 96-415
	input      [7:0] v,          // picture is 16-239
	input      [7:0] c,          // colour of the pixel before h
	input            c_hb,       // its blanking
	input            c_vb,

	output           ce_pix,
	output     [7:0] o,          // to be taken with ce_pix
	output           o_hb,
	output           o_vb
);

reg        shown = 0;
reg  [8:0] x = 0;
reg  [2:0] n = 0;
wire [7:0] q;
wire [8:0] x_in = h - 9'd97;
rom #(10) line (.clk(clk), .we(ce & ~c_hb), .waddr({v[0], x_in}), .din(c), .addr({~v[0], x}), .dout(q));

// Pixels of 8 and 7 clocks in turn, or of 7. 320 of them take 300 or 280 ce, so they begin and
// end together with one. In the blanking ce_pix is ce.
wire       last  = (n == ((mode[1] | x[0]) ? 3'd6 : 3'd7));
wire       start = ce && (mode != 0) && (h == (mode[1] ? 9'd116 : 9'd106));

always @(posedge clk) begin
	n <= last ? 3'd0 : n + 1'd1;
	if (shown & last) begin
		x <= x + 1'd1;
		if (x == 9'd319) shown <= 0;
	end
	if (start) begin shown <= 1; x <= 0; n <= 0; end
end

assign ce_pix = shown ? last : ce;
assign o      = (mode != 0) ? q : c;
assign o_hb   = (mode != 0) ? ~shown : c_hb;
assign o_vb   = (mode != 0) ? (v < 8'd17) || (v >= 8'd241) : c_vb;

endmodule
