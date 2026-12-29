//============================================================================
//  Added, not on the board: a shorter picture
//
//  Each line is stored and sent one line later with 9 instead of 10 clk per
//  dot, around the same middle, so that both ends of the lines fit on tubes
//  that cut them. Line and screen rate stay the same.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input             clk,
	input             enable,

	input             ce_in,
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

localparam [9:0] START = 10'd757;   // clk from the end of a line to its copy
localparam [9:0] VS_AT = 10'd599;   // the vertical sync changes on the way
localparam [8:0] DOTS  = 9'd256;

// Two lines, one is written while the other is sent. Black, red, green and
// blue are on or off on these boards.
reg        wbank = 0;
reg  [7:0] waddr = 0;
reg  [8:0] raddr = 0;
wire [2:0] q;
wire       we = ce_in & ~hblank_in;
dpram #(9, 3) lines
(
	.clk(clk),
	.a_addr({wbank, waddr}), .a_din({rgb_in[23], rgb_in[15], rgb_in[7]}), .a_we(we), .a_dout(),
	.b_addr(raddr), .b_dout(q)
);

reg        on = 0;
reg  [6:0] line = 0;
reg        hb_old = 1, vb_line = 1, vb_next = 1, vs = 0, vs_line = 0, waiting = 0;
reg  [9:0] delay = 0;
reg  [3:0] phase = 0;               // 9 clk of a dot
reg  [8:0] left = 0;
reg  [2:0] dot = 0;
reg        hb = 1, vb = 1;

wire       ce = (phase == 4'd8);

always @(posedge clk) begin
	hb_old <= hblank_in;

	if (we) waddr <= waddr + 1'd1;
	if (!hblank_in) vb_line <= vblank_in;
	if (hblank_in && !hb_old) begin                 // a line is complete
		raddr   <= {wbank, 8'd0};
		wbank   <= ~wbank;
		waddr   <= 0;
		vb_next <= vb_line;
		vs_line <= vsync_in;
		delay   <= START;
		waiting <= 1;

		// Switched in the middle of the picture, away from the sync.
		line <= vb_line ? 7'd0 : (line == 7'd127) ? line : line + 1'd1;
		if (line == 7'd100) on <= enable;
	end

	phase <= ce ? 4'd0 : phase + 1'd1;
	if (ce) begin
		hb  <= (left == 0);
		dot <= (left == 0 || vb) ? 3'd0 : q;
		if (left != 0) begin left <= left - 1'd1; raddr <= raddr + 1'd1; end
	end
	if (waiting) begin
		delay <= delay - 1'd1;
		if (delay == VS_AT) vs <= vs_line;
		if (delay == 0) begin
			waiting <= 0;
			phase   <= 0;
			vb      <= vb_next;
			left    <= DOTS;
		end
	end
end

assign ce_out     = on ? ce : ce_in;
assign rgb_out    = on ? {{8{dot[2]}}, {8{dot[1]}}, {8{dot[0]}}} : rgb_in;
assign hblank_out = on ? hb : hblank_in;
assign vblank_out = on ? vb : vblank_in;
assign hsync_out  = hsync_in;
assign vsync_out  = on ? vs : vsync_in;

endmodule
