//============================================================================
//  Shorter picture for a 15 kHz screen
//
//  NOT a part of the original board. The 288 dots of a line take 46.9 us,
//  more than some tubes show. This sends the same dots in 41.0 us (7 clocks
//  each in place of 8) with the same line and frame rate and the same centre.
//  Switched off, the signals pass unchanged, one clock later.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module short_picture
(
	input             clk,
	input             on,

	input             ce_in,
	input      [23:0] rgb_in,
	input             hblank_in, vblank_in, hsync_in, vsync_in,

	output reg        ce = 0,
	output reg [23:0] rgb,
	output reg        hblank = 1, vblank, hsync, vsync
);

// The line goes out while it still comes in. Reading is faster, so it starts
// late enough never to pass the writing: 312 + 7 * 287 > 8 * 287.
// The middle of the picture is then 312 + 144 * 7 - 144 * 8 = 168 clocks or
// 21 dots late, and the syncs wait as long.
localparam [11:0] START = 12'd312;
localparam        SYNC_DOTS = 21;

reg [23:0] line[0:511];
reg [23:0] line_q;
reg  [8:0] wr_x = 0, rd_x = 0;
reg [11:0] t = 0;
reg        blank_old = 1;
always @(posedge clk) begin
	if (ce_in & ~hblank_in) line[wr_x] <= rgb_in;
	line_q <= line[rd_x];
end

reg [SYNC_DOTS-1:0] vb_wait, hs_wait, vs_wait;
always @(posedge clk) begin
	if (~&t) t <= t + 1'd1;
	if (ce_in) begin
		blank_old <= hblank_in;
		wr_x      <= hblank_in ? 9'd0 : wr_x + 1'd1;
		if (blank_old & ~hblank_in) t <= 0;
		vb_wait <= {vb_wait[SYNC_DOTS-2:0], vblank_in};
		hs_wait <= {hs_wait[SYNC_DOTS-2:0], hsync_in};
		vs_wait <= {vs_wait[SYNC_DOTS-2:0], vsync_in};
	end
end

// the dot clock starts afresh on every line, so all lines are alike
reg [2:0] div = 0;
wire      first = (t == START);
wire      tick  = first | (div == 3'd6);
reg       showing = 0;
reg       s_hb = 1, s_vb = 1, s_hs = 0, s_vs = 0;
reg [23:0] s_rgb;
always @(posedge clk) begin
	div <= tick ? 3'd0 : div + 1'd1;
	if (tick) begin
		s_rgb <= line_q;
		s_hb  <= ~(first | showing);
		s_vb  <= vb_wait[SYNC_DOTS-1];
		s_hs  <= hs_wait[SYNC_DOTS-1];
		s_vs  <= vs_wait[SYNC_DOTS-1];
		if (first)        {showing, rd_x} <= {1'b1, 9'd1};
		else if (showing) {showing, rd_x} <= (rd_x == 9'd287) ? 10'd0 : {1'b1, rd_x + 9'd1};
	end
end

// it switches between two sync pulses at the bottom of the screen, never inside one
reg  on_q = 0;
wire quiet = vblank_in & s_vb & ~|{hs_wait, vs_wait, hsync_in, vsync_in, s_hs, s_vs};
always @(posedge clk) if (quiet) on_q <= on;

always @(posedge clk) begin
	ce  <= on_q ? tick : ce_in;
	rgb <= on_q ? s_rgb : rgb_in;
	{hblank, vblank, hsync, vsync} <= on_q ? {s_hb, s_vb, s_hs, s_vs} : {hblank_in, vblank_in, hsync_in, vsync_in};
end

endmodule
