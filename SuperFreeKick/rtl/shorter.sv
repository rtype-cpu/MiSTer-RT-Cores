//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 256 dots of a line are shown in 15/16 or 7/8 of their time, in the middle
//  of the place where they were, one line later than the board has them. The
//  vertical sync and blank come that line later too, so the picture stays where
//  it was. The length of a line, the horizontal sync, the number of lines and
//  everything the game sees are the same.
//
//  A dot is 8 clocks; here 7 1/2 (7 and 8 in turn) or 7. A line of them is as
//  long as 240 or 224 dots of the board, so it begins and ends together with one.
//  With mode 0 everything goes through, one clock later.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input            clk,
	input            reset,
	input      [1:0] mode,          // 0 off, 1 15/16, 2 and 3 7/8. Taken over in the vertical blank

	input            i_ce,
	input      [8:0] i_rgb,
	input            i_hblank, i_vblank, i_hsync, i_vsync,

	output reg       o_ce,
	output reg [8:0] o_rgb,
	output reg       o_hblank, o_vblank, o_hsync, o_vsync
);

reg  [1:0] use_mode = 0;
reg  [7:0] wx = 0;                  // dot of the line that comes in
reg        bank = 0, hb_old = 1, vs_line = 0;
reg        run = 0;
reg  [7:0] n = 0;                   // dot that is shown
reg  [2:0] c = 0;
wire       last = c == ((use_mode[1] | n[0]) ? 3'd6 : 3'd7);
wire       next = run & last;
wire       go   = i_ce && !i_hblank && use_mode != 0 && wx == (use_mode[1] ? 8'd16 : 8'd8);
wire [7:0] ra   = run ? n + 1'd1 : 8'd0;
wire [8:0] q;
wire       hs_rise = i_hsync & ~o_hsync;

dpram #(9, 9) line (.clk(clk), .a_addr({bank, wx}), .a_din(i_rgb), .a_we(i_ce & ~i_hblank), .a_dout(), .b_addr({~bank, ra}), .b_dout(q));

always @(posedge clk) begin
	// one line comes in while the one before is shown
	if (i_ce) begin
		hb_old <= i_hblank;
		if (!i_hblank) wx <= wx + 1'd1;
		if (i_hblank && !hb_old) begin bank <= ~bank; wx <= 0; end
	end

	o_hsync <= i_hsync;
	if (hs_rise) begin
		vs_line <= i_vsync;
		if (i_vblank && o_vblank && !i_vsync && !vs_line && !o_vsync) use_mode <= mode;
	end

	c <= (go | last) ? 3'd0 : c + 1'd1;
	if (use_mode == 0) begin
		{o_ce, o_rgb, o_hblank, o_vblank, o_vsync} <= {i_ce, i_rgb, i_hblank, i_vblank, i_vsync};
		run <= 0; n <= 0;
	end
	else begin
		o_ce <= run ? last : i_ce;
		if (go) begin run <= 1; n <= 0; o_rgb <= q; o_hblank <= 0; end
		if (next) begin
			n <= n + 1'd1; o_rgb <= q;
			if (n == 8'd255) begin run <= 0; o_hblank <= 1; end
		end
		if (i_ce && i_hblank && !hb_old) o_vblank <= i_vblank;
		if (hs_rise) o_vsync <= vs_line;
	end
	if (reset) begin run <= 0; wx <= 0; end
end

endmodule
