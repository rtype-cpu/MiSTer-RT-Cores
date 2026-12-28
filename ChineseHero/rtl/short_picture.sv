//============================================================================
//  Shorter picture: additional functionality, not on the original boards
//
//  Some tubes cut off the ends of the 288 dots. With this on, every line is
//  stored and sent one line later with 7 clocks for a dot in place of 8, in
//  the middle of the same line time. All dots stay equally wide, and the line
//  and picture rates do not change. With this off, the signals pass unchanged.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module short_picture
(
	input             clk,
	input             on,

	input             ce_in,        // every 8th clock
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

localparam [11:0] LINE  = 12'd3072;        // clocks in a line, 384 x 8
localparam [11:0] START = 12'd144;         // half of the time saved, 288 clocks
localparam  [8:0] DOTS  = 9'd288;

// ce_in comes just before the inputs change: `first` marks the clock in which
// the first dot of a line is there.
reg         hb_old = 1;
reg  [11:0] t = 0;                         // clocks since the start of the line
reg   [8:0] wa = 0;
reg         bank = 0;
reg         vb_line = 1, vb_out = 1, vs_line = 0, vs_out = 0, vb_seen = 1;
reg         active = 0, hs_old = 0;
wire        first = hb_old & ~hblank_in;

always @(posedge clk) begin
	hb_old <= hblank_in;
	t      <= first ? 12'd1 : (t == LINE - 1'd1) ? 12'd0 : t + 1'd1;
	if (first) begin
		bank    <= ~bank;
		vb_line <= vblank_in;
		vb_out  <= vb_line;
	end
	// changes at the end of the second dark line, where both pictures are dark and
	// no sync pulse is near
	if (t == 12'd2400) begin
		vb_seen <= vb_out;
		if (vb_out & ~vb_seen) active <= on;
	end
	if (hblank_in) wa <= 0;
	else if (ce_in) wa <= wa + 1'd1;
	// the vertical sync changes in the horizontal sync; it is sent a line later as well
	if (hsync_in & ~hs_old) begin vs_line <= vsync_in; vs_out <= vs_line; end
	hs_old <= hsync_in;
end

(* ramstyle = "no_rw_check" *) reg [23:0] store[0:1023];
reg  [23:0] q;
reg   [8:0] ra = 0;
always @(posedge clk) begin
	if (ce_in & ~hblank_in) store[{bank, wa}] <= rgb_in;
	q <= store[{~bank, ra}];
end

// 438 dots of 7 clocks and 6 clocks more at the end of the line
reg   [2:0] div = 0;
reg   [8:0] dot = 0;
reg         hb7 = 1, hs7 = 0, vs7 = 0, vb7 = 1;
reg  [23:0] rgb7 = 0;
wire        restart = (t == START);
wire        ce7 = (div == 3'd6);
always @(posedge clk) begin
	if (restart) begin div <= 0; dot <= 0; end
	else if (dot != 9'd437 || div != 3'd6) begin
		div <= ce7 ? 3'd0 : div + 1'd1;
		if (ce7) dot <= dot + 1'd1;
	end
	else div <= 3'd7;                      // wait for the next line
	ra <= (dot < DOTS) ? dot : 9'd0;
	if (ce7) begin
		hb7  <= (dot >= DOTS);
		rgb7 <= (dot < DOTS && !vb_out) ? q : 24'd0;
		vb7  <= vb_out;
		hs7  <= hsync_in;
		vs7  <= vs_out;
	end
end

assign ce_out     = active ? ce7  : ce_in;
assign rgb_out    = active ? rgb7 : rgb_in;
assign hblank_out = active ? hb7  : hblank_in;
assign vblank_out = active ? vb7  : vblank_in;
assign hsync_out  = active ? hs7  : hsync_in;
assign vsync_out  = active ? vs7  : vsync_in;

endmodule
