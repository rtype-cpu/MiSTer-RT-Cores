//============================================================================
//  Shorter picture for a 15 kHz screen
//
//  NOT a part of the original board. The 256 dots of a line take 51.3 us,
//  more than some tubes show. This sends the same dots in 44.9 us (7 clocks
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
// late enough never to pass the writing: 280 + 7 * 255 > 8 * 255.
// The middle of the picture is then 280 + 128 * 7 - 128 * 8 = 152 clocks or
// 19 dots late, and the syncs wait as long.
localparam [11:0] START = 12'd280;
localparam        SYNC_DOTS = 19;

reg [23:0] line[0:255];
reg [23:0] line_q;
reg  [7:0] wr_x = 0, rd_x = 0;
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
		wr_x      <= hblank_in ? 8'd0 : wr_x + 1'd1;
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
		if (first)        {showing, rd_x} <= {1'b1, 8'd1};
		else if (showing) {showing, rd_x} <= (rd_x == 8'd255) ? 9'd0 : {1'b1, rd_x + 8'd1};
	end
end

// switched in the middle of a line of the picture, where neither has a sync
reg on_now = 0;
always @(posedge clk) if (ce_in && !vblank_in && wr_x == 8'd128) on_now <= on;

always @(posedge clk) begin
	ce  <= on_now ? tick : ce_in;
	rgb <= on_now ? s_rgb : rgb_in;
	{hblank, vblank, hsync, vsync} <= on_now ? {s_hb, s_vb, s_hs, s_vs} : {hblank_in, vblank_in, hsync_in, vsync_in};
end

endmodule
