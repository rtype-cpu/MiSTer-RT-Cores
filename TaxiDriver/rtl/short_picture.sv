//============================================================================
//  Shorter picture: additional functionality, not on the original board
//
//  Some tubes hide the ends of the 256 dots. With this on, every line is stored
//  and sent one line later in less time: 7.5 clocks for a dot (7 and 8 in turn,
//  6 % shorter) or 7 clocks (12 % shorter) in place of 8. Line rate, picture rate
//  and sync pulses stay as they are. With this off, all signals pass unchanged.
//
//  The horizontal sync always stays in its middle place while this is on, and H
//  Position moves the picture inside its line, 2 dots of the normal size for each
//  step. The picture starts and ends on the normal dot grid, where the clock
//  enable goes over from one spacing to the other.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module short_picture
(
	input             clk,
	input             ce,           // last clock of a normal dot
	input       [8:0] h,            // 0-319, picture is 0-255
	input       [8:0] v,

	input       [1:0] want,         // 0 off, 1 6 %, 2 or 3 12 %
	input       [3:0] h_adj,        // signed
	output            h_mid,        // the horizontal sync belongs in its middle place
	output            take,         // take a new place for the sync now, one clock with ce

	input      [23:0] colour,       // of dot h, line v
	input             vb,
	input             hs,
	input             vs,

	// the normal signals, one dot later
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

// ---------------------------------------------------------------- settings
// They change once in a picture: at the end of the second dark line both kinds of
// picture are dark, no line is being sent and no sync pulse is near.

reg  [1:0] size = 0;
reg  [8:0] col = 0;                             // where the picture starts, 312-319 is in the line before
wire       now = ce && (h == 9'd304) && (v == 9'd217);
wire       on  = |size;
assign     take  = now & (|want ^ on);
assign     h_mid = now ? |want : on;

// half of the time saved, 16 or 8 dots, brings the picture to the middle of its old place
wire signed [9:0] start = (want[1] ? 10'sd16 : 10'sd8) + {{5{h_adj[3]}}, h_adj, 1'b0};
always @(posedge clk) if (now) begin
	size <= want;
	col  <= start[9] ? 9'd320 + start[8:0] : start[8:0];
end

// ---------------------------------------------------------------- store
// Two lines. `full` is the last one that is complete.

reg         full = 0, full_vb = 1;
reg         bank = 0, run = 0;
reg   [8:0] n = 0;                              // the dot that is being sent
wire  [8:0] next = n + 1'd1;
wire [23:0] q;
dpram #(9, 24) store
(
	.clk(clk), .a_addr({v[0], h[7:0]}), .a_din(colour), .a_we(ce & ~h[8]), .a_dout(),
	.b_addr(run ? {bank, next[7:0]} : {full, 8'd0}), .b_dout(q)
);
always @(posedge clk) if (ce && h == 9'd256) {full, full_vb} <= {v[0], vb};

// ---------------------------------------------------------------- send
// After the 256 dots some dark ones follow with the same spacing, because the
// video output of the framework is some dots behind. The last ones reach the
// normal grid again: 264 x 7 = 231 x 8 clocks, 130 x 15 + 2 x 9 = 246 x 8.

reg   [3:0] c = 0;
reg  [23:0] rgb7 = 0;
reg         hb7 = 1, vb7 = 1;
wire  [3:0] len  = size[1] ? 4'd7 : (n >= 9'd260) ? 4'd9 : n[0] ? 4'd8 : 4'd7;
wire        last = (n == (size[1] ? 9'd263 : 9'd261));
wire        ce7  = (c == len - 1'd1);
wire        go   = ce & on & ~run & (h == col);
always @(posedge clk) begin
	if (go) begin
		run <= 1; n <= 0; c <= 0; bank <= full;
		hb7 <= 0; vb7 <= full_vb; rgb7 <= full_vb ? 24'd0 : q;
	end
	else if (run) begin
		c <= c + 1'd1;
		if (ce7) begin
			c <= 0; n <= next; run <= ~last;
			hb7 <= next[8]; rgb7 <= (next[8] | vb7) ? 24'd0 : q;
		end
	end
	if (now) vb7 <= 1;
end

// The picture is one line later, so the vertical sync is too. It changes where a
// horizontal sync pulse starts.
reg vs_line = 0, vs7 = 0;
always @(posedge clk) if (ce & hs & ~hsync_in) {vs7, vs_line} <= {vs_line, vs};

assign ce_out     = run ? ce7 : ce;
assign rgb_out    = on ? rgb7 : rgb_in;
assign hblank_out = on ? hb7  : hblank_in;
assign vblank_out = on ? vb7  : vblank_in;
assign hsync_out  = hsync_in;
assign vsync_out  = on ? vs7  : vsync_in;

endmodule
