//============================================================================
//  Shorter picture: additional functionality, not on the original board
//
//  Some tubes don't show all 256 dots of a line. With this on, every line is
//  stored and sent one line later with 7.5 (mode 1) or 7 clocks (mode 2) for a
//  dot in place of 8, in the middle of the same time. The line and picture
//  rates do not change. With mode 0 the signals pass unchanged.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module short_picture
(
	input             clk,
	input       [1:0] mode,
	input             fast,         // 332 dots in a line in place of 336

	input             ce_in,        // every 8th clock; the inputs change just after it
	input      [23:0] rgb_in,
	input             hblank_in,
	input             vblank_in,
	input             hsync_in,
	input             vsync_in,

	output            ce_out,
	output     [23:0] rgb_out,
	output            hblank_out,
	output            vblank_out,
	output            hsync_out,
	output            vsync_out
);

reg   [1:0] on = 0;                        // the mode in use
reg         hb_old = 1, hs_old = 0;
reg  [11:0] t = 0;                         // clocks since the first dot of the line
reg   [7:0] wa = 0;
reg         bank = 0;
reg         vb_line = 1, vb_late = 1, vb_seen = 1;
reg         vs_line = 0, vs_late = 0;
wire        first = hb_old & ~hblank_in;

always @(posedge clk) begin
	hb_old <= hblank_in;
	hs_old <= hsync_in;
	t      <= first ? 12'd1 : t + 1'd1;
	if (first) begin
		bank    <= ~bank;
		vb_line <= vblank_in;
		vb_late <= vb_line;
	end
	if (hsync_in & ~hs_old) begin          // the vertical sync changes together with the horizontal one
		vs_line <= vsync_in;
		vs_late <= vs_line;
	end
	if (hblank_in) wa <= 0;
	else if (ce_in) wa <= wa + 1'd1;

	// Another mode begins in the middle of the second dark line: no picture and no sync there
	if (t == 12'd1000) begin
		vb_seen <= vb_late;
		if (vb_late & ~vb_seen) on <= mode;
	end
end

(* ramstyle = "no_rw_check" *) reg [23:0] store[0:511];
reg  [23:0] q;
reg   [7:0] ra = 0;
always @(posedge clk) begin
	if (ce_in & ~hblank_in) store[{bank, wa}] <= rgb_in;
	q <= store[{~bank, ra}];
end

wire [11:0] start = on[1] ? 12'd128 : 12'd64;     // half of the time saved
wire  [8:0] last  = on[1] ? (fast ? 9'd378 : 9'd383) : (fast ? 9'd353 : 9'd357);   // the last whole dot of a line
wire  [2:0] len   = 3'd6 + (~on[1] & dot[0]);     // clocks in this dot, less one
reg   [2:0] div  = 0;
reg   [8:0] dot  = 0;
reg         stop = 0;                             // wait for the next line
wire        ce_s = ~stop & (div == len);
reg         hb_s = 1, vb_s = 1, hs_s = 0, vs_s = 0, hs_new = 0;
reg  [23:0] rgb_s = 0;

always @(posedge clk) begin
	if (t == start) {div, dot, stop} <= 0;
	else if (ce_s) begin
		div <= 0;
		dot <= dot + 1'd1;
		if (dot == last) stop <= 1;
	end
	else if (~stop) div <= div + 1'd1;

	ra     <= dot[7:0];
	hs_new <= hs_old;                             // now vs_late is up to date
	if (ce_s) begin
		hb_s  <= dot[8];
		vb_s  <= vb_late;
		rgb_s <= (dot[8] | vb_late) ? 24'd0 : q;
		hs_s  <= hs_new;
		if (hs_new & ~hs_s) vs_s <= vs_late;
	end
end

assign ce_out     = |on ? ce_s  : ce_in;
assign rgb_out    = |on ? rgb_s : rgb_in;
assign hblank_out = |on ? hb_s  : hblank_in;
assign vblank_out = |on ? vb_s  : vblank_in;
assign hsync_out  = |on ? hs_s  : hsync_in;
assign vsync_out  = |on ? vs_s  : vsync_in;

endmodule
