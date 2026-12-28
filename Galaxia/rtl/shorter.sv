// Added, not on the board: a shorter picture. Each line is stored and sent one
// line later with 11 instead of 12 clk per dot, so that the ends of the lines
// fit on tubes that cut them. Line and screen rate stay the same.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
module shorter
(
	input             clk,
	input             enable,
	input             thirds,       // three samples per dot (Astro Wars)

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

localparam [11:0] START = 12'd843;                 // clk from the end of a line to its copy
localparam  [9:0] DOTS = 10'd232, SAMPLES = 10'd696;

// two lines: one is written while the other is sent
reg        wbank = 0;
reg  [9:0] waddr = 0;
reg [10:0] raddr = 0;
wire [23:0] q;
wire       we = ce_in & ~hblank_in;
dpram #(11, 24) lines
(
	.clk(clk),
	.a_addr({wbank, waddr}), .a_din(rgb_in), .a_we(we), .a_dout(),
	.b_addr(raddr), .b_dout(q)
);

reg        hb_old = 1, hs_old = 0, vb_line = 1, vb_next = 1, vs = 0, vs_line = 0, waiting = 0;
reg [11:0] delay = 0;
reg  [3:0] phase = 0;                              // 11 clk of a dot
reg  [9:0] left = 0;
reg [23:0] rgb = 0;
reg        hb = 1, vb = 1;

wire       ce = (phase == 4'd10) || (thirds && (phase == 4'd3 || phase == 4'd7));

always @(posedge clk) begin
	hb_old <= hblank_in;
	hs_old <= hsync_in;

	if (we) waddr <= waddr + 1'd1;
	if (~hblank_in) vb_line <= vblank_in;
	if (hblank_in & ~hb_old) begin                  // a line is complete
		raddr <= {wbank, 10'd0};
		wbank <= ~wbank;
		waddr <= 0;
		vb_next <= vb_line;
		delay <= START;
		waiting <= 1;
	end

	// The vertical sync goes one line later too.
	if (hsync_in & ~hs_old) begin
		vs <= vs_line;
		vs_line <= vsync_in;
	end

	phase <= (phase == 4'd10) ? 4'd0 : phase + 1'd1;
	if (ce) begin
		hb <= (left == 0);
		rgb <= (left == 0 || vb) ? 24'd0 : q;
		if (left != 0) begin left <= left - 1'd1; raddr <= raddr + 1'd1; end
	end
	if (waiting) begin
		delay <= delay - 1'd1;
		if (delay == 0) begin
			waiting <= 0;
			phase <= 0;
			vb <= vb_next;
			left <= thirds ? SAMPLES : DOTS;
		end
	end
end

assign ce_out     = enable ? ce  : ce_in;
assign rgb_out    = enable ? rgb : rgb_in;
assign hblank_out = enable ? hb  : hblank_in;
assign vblank_out = enable ? vb  : vblank_in;
assign hsync_out  = hsync_in;
assign vsync_out  = enable ? vs  : vsync_in;

endmodule
