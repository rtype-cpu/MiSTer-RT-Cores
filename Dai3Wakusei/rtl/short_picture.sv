//============================================================================
//  Added function, not on the board: a shorter picture for CRTs
//
//  The board draws its 256 pixels over 51 of the 64 microseconds of a line,
//  and many tubes cut off one end of that. Here each line is stored and shown
//  one line later with a faster pixel clock (40 MHz / 7 instead of / 8), so all
//  pixels fit in 45 microseconds around the same middle. Line and screen rate
//  do not change. Switched off, everything passes straight through. It is only
//  switched in the 17th line after the picture, where all syncs are quiet.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module short_picture
(
	input             clk,          // 40 MHz
	input             enable,

	input             ce_in,        // every 8 clocks
	input       [2:0] color_in,
	input             hblank_in,
	input             vblank_in,
	input             hsync_in,
	input             vsync_in,

	output            ce_out,
	output      [2:0] color_out,
	output            hblank_out,
	output            vblank_out,
	output            hsync_out,
	output            vsync_out
);

// 256 * 8 clocks become 256 * 7, half of the difference goes in front
localparam [11:0] START = 12'd128, LENGTH = 12'd1792;

reg        hb_old = 1, bank = 0, line_vb = 1, line_vs = 0, vb = 1, vs = 0;
reg [11:0] cnt = 0;
reg  [2:0] div = 0;
reg  [7:0] wr_x = 0, rd_x = 0;
wire       line_start = ce_in & hb_old & ~hblank_in;

wire [2:0] rd_color;
dpram #(9, 3) lines
(
	.clk(clk),
	.a_addr({bank ^ line_start, line_start ? 8'd0 : wr_x}), .a_din(color_in), .a_we(ce_in & ~hblank_in), .a_dout(),
	.b_addr({~bank, rd_x}), .b_dout(rd_color)
);

wire show = (cnt >= START) && (cnt < START + LENGTH);
wire ce   = (div == 3'd0);

reg       ce_r = 0, hb_r = 1, hs_r = 0, vb_r = 1, vs_r = 0;
reg [2:0] color_r = 0;
reg       on = 0;
reg [4:0] blank_lines = 0;

always @(posedge clk) begin
	if (ce_in) hb_old <= hblank_in;
	cnt <= cnt + 1'd1;
	div <= (div == 3'd6) ? 3'd0 : div + 1'd1;
	if (ce_in & ~hblank_in) wr_x <= wr_x + 1'd1;

	if (line_start) begin
		bank    <= ~bank;
		wr_x    <= 8'd1;
		cnt     <= 0;
		div     <= 3'd5;            // 128 is 7 * 18 + 2, so a pixel begins at START
		line_vb <= vblank_in;
		line_vs <= vsync_in;
		vb      <= line_vb;
		vs      <= line_vs;
		blank_lines <= !vblank_in ? 5'd0 : blank_lines + 1'd1;
		if (blank_lines == 5'd16) on <= enable;
	end

	ce_r <= ce;
	if (ce) begin
		hb_r    <= ~show;
		color_r <= (show & ~vb) ? rd_color : 3'd0;
		rd_x    <= show ? rd_x + 1'd1 : 8'd0;
		hs_r    <= hsync_in;
		vb_r    <= vb;
		vs_r    <= vs;
	end
end

assign {ce_out, color_out, hblank_out, vblank_out, hsync_out, vsync_out} = on ?
	{ce_r,  color_r,  hb_r,      vb_r,      hs_r,     vs_r} :
	{ce_in, color_in, hblank_in, vblank_in, hsync_in, vsync_in};

endmodule
