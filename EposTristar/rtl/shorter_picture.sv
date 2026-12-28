//============================================================================
//  Shorter picture (added, the original board has nothing like it)
//
//  Some monitors show the ends of the lines outside the glass. This draws the
//  same 272 pixels of a line faster, in the middle of the same line time, so
//  that every pixel stays visible. Line rate and frame rate don't change.
//
//  A pixel takes 8 clocks. Mode 1 draws it in 7.5 (6% shorter), mode 2 in
//  7 (12% shorter). Mode 0 passes everything on as it is.
//
//  The line goes through a buffer. Drawing starts late enough never to
//  overtake the board and the syncs are moved so that the picture stays in
//  the middle.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter_picture
(
	input             clk,          // 8 times ce_in
	input       [1:0] mode,

	input             ce_in,
	input      [23:0] rgb_in,
	input             hblank_in, vblank_in, hsync_in, vsync_in,

	output            ce,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync
);

reg [1:0] now = 0;                      // the mode in use
wire      m2 = now[1];

// ---------------------------------------------------------------- write

reg [23:0] line[512];
reg  [8:0] wr = 0;
reg [11:0] t = 0;                       // clocks since the first pixel
wire       first = ce_in & ~hblank_in & (wr == 0);
always @(posedge clk) begin
	if (ce_in) begin
		if (!hblank_in) line[wr] <= rgb_in;
		wr <= hblank_in ? 9'd0 : wr + 1'd1;
	end
	t <= first ? 12'd1 : (&t) ? t : t + 1'd1;
end

// ---------------------------------------------------------------- syncs

reg [16:0] hs = 0, vs = 0, vb = 0;
always @(posedge clk) if (ce_in) begin
	hs <= {hs[15:0], hsync_in};
	vs <= {vs[15:0], vsync_in};
	vb <= {vb[15:0], vblank_in};
end

// A new mode is taken over in the middle of a line without a picture and
// without a sync, so that no pulse is cut.
always @(posedge clk) if (t == 12'd1000 && vblank_in && !vsync_in && !vs[16]) now <= mode;

// ---------------------------------------------------------------- read

// The drawing clock starts afresh with every line and leaves out what doesn't
// fit before the next one.
wire [11:0] start = m2 ? 12'd276 : 12'd140;
reg   [2:0] wait_ce = 0;
reg   [8:0] rd = 0;                     // the pixel that the next ce takes
reg         ce_s = 0;
wire        go   = (t == start - 1'd1);
wire        late = (t > start - 4'd8) && (t < start);
wire        tick = go | (wait_ce == 0 && !late);
reg         hb_s = 1, vb_s = 1, hs_s = 0, vs_s = 0;
reg  [23:0] q;
reg   [8:0] ra = 0;
always @(posedge clk) begin
	ce_s <= tick;
	if (tick) begin
		rd      <= go ? 9'd1 : (&rd) ? rd : rd + 1'd1;
		wait_ce <= (m2 | go | ~rd[0]) ? 3'd6 : 3'd7;
	end
	else if (wait_ce != 0) wait_ce <= wait_ce - 1'd1;

	// what the ce took has been seen, now the next one
	if (ce_s) begin
		ra   <= rd;
		hb_s <= (rd > 9'd271);
		vb_s <= m2 ? vb[16] : vb[8];
		hs_s <= m2 ? hs[16] : hs[8];
		vs_s <= m2 ? vs[16] : vs[8];
	end
	if (t == start - 3'd4) begin ra <= 0; hb_s <= 0; end
	q <= line[ra];
end

// ---------------------------------------------------------------- output

// When a new mode is taken over, a ce that comes too soon after the last one
// is left out.
wire      on = |now;
reg [2:0] age = 7;
always @(posedge clk) age <= ce ? 3'd1 : (&age) ? age : age + 1'd1;

assign ce     = (on ? ce_s : ce_in) & (&age);
assign rgb    = on ? ((hb_s | vb_s) ? 24'd0 : q) : rgb_in;
assign hblank = on ? hb_s : hblank_in;
assign vblank = on ? vb_s : vblank_in;
assign hsync  = on ? hs_s : hsync_in;
assign vsync  = on ? vs_s : vsync_in;

endmodule
