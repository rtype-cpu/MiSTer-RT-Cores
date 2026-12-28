//============================================================================
//  Picture output. The TMS34010 makes sync and blanking and says before every
//  line which row of the picture memory it wants (screen refresh cycle).
//
//  Additions that the board does not have: Flip Screen, picture position, and
//  a longer line. Boards of this family were made with two dot crystals,
//  11.2896 and 11.0592 MHz. 15 dots more in the blanking give the line and
//  picture rate of the second one, within 0.06 %.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,          // 4 x dot clock
	input             reset,
	input             long_line,    // this, flip and the position may change at any time
	input             flip,
	input       [3:0] h_adj, v_adj, // signed

	// TMS34010
	output            vclk_en,
	output            at_last,      // start of the blanking of line 234, and of the second line after the picture
	output            at_next,
	input             t_hs, t_vs, t_hb, t_vb, t_blank,
	input             row_wr,       // screen refresh cycle
	input      [13:0] srfaddr,
	input      [15:0] dpytap,
	input             screen_org,
	input             held,         // processor stopped: no refresh cycles

	input             page,
	output reg [17:0] vram_ra,
	input      [14:0] vram_q,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync
);

reg [1:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 0);

// ---- 15 dots without a video clock, 8 dots after the picture ----
reg  [4:0] wait_n = 0;
reg        hb_d = 0;
assign vclk_en = ce_pix & ~(wait_n >= 5'd8 && wait_n < 5'd23);
always @(posedge clk) if (ce_pix) begin
	hb_d <= t_hb;
	if (t_hb & ~hb_d & long_q) wait_n <= 5'd1;
	else if (wait_n != 0) wait_n <= (wait_n == 5'd23) ? 5'd0 : wait_n + 1'd1;
end

// ---- address ----
reg        hb_e = 0, vb_e = 0;
reg  [7:0] row;
reg  [8:0] col0;
reg  [7:0] line;                    // counted here, for when the processor is held
reg        own = 0;
reg  [1:0] below = 0;               // lines after the picture, up to 3
assign at_last = ce_pix & t_hb & ~hb_e & ~t_vb & (line == 8'd234);
assign at_next = ce_pix & t_hb & ~hb_e &  t_vb & (below == 2'd1);
reg  [9:0] x;
wire [13:0] sa = screen_org ? srfaddr : ~srfaddr;
always @(posedge clk) begin
	if (row_wr) begin row <= sa[9:2]; col0 <= {sa[1:0], 7'd0} | {dpytap[7:0], 1'b0}; end
	if (held) own <= 1;
	if (ce_pix) begin
		hb_e <= t_hb; vb_e <= t_vb;
		if (t_vb & ~vb_e) begin if (~held) own <= 0; end
		if (~t_vb) below <= 0; else if (t_hb & ~hb_e & (below != 3)) below <= below + 1'd1;
		if (t_vb) line <= 0;
		else if (t_hb & ~hb_e) line <= line + 1'd1;
		x <= t_hb ? 10'd0 : x + 1'd1;
	end
	if (reset) own <= 0;
end
wire [7:0] y  = own ? line : row;
wire [8:0] xx = (own ? 9'd0 : col0) + x[8:0];
always @(posedge clk) vram_ra <= {page, flip ? 8'd235 - y : y, flip ? ~xx : xx};

// ---- output, one dot later ----
wire       hs_x, vs_x;
always @(posedge clk) if (ce_pix) begin
	rgb    <= t_blank ? 24'd0 : {vram_q[14:10], vram_q[14:12], vram_q[9:5], vram_q[9:7], vram_q[4:0], vram_q[4:2]};
	hblank <= t_hb; vblank <= t_vb;
	hsync  <= hs_x; vsync <= vs_x;
end

// ---- sync, moved by the picture position ----
// New settings are taken over once for each picture, in the middle of line 100, far from both syncs.
reg  [9:0] hc = 0, htot = 0;
reg  [3:0] h_q = 0, v_q = 0;
reg        long_q = 0;
reg  [8:0] vc = 0, vtot = 0;
reg        hs_d = 0, vs_d = 0;
wire       h0 = t_hs & ~hs_d;
wire       v0 = t_vs & ~vs_d;
wire [9:0] hc_n = h0 ? 10'd0 : hc + 1'd1;
wire [9:0] h_at = h_q[3] ? htot + {{6{1'b1}}, h_q} : {6'd0, h_q};
wire [8:0] v_at = v_q[3] ? vtot + {{5{1'b1}}, v_q} : {5'd0, v_q};
reg  [5:0] hs_n = 0;
reg  [2:0] vs_n = 0;
wire       h_go = (hc_n == h_at);
wire [8:0] vc_n = v0 ? 9'd0 : vc + 1'd1;
wire [8:0] vc_x = h0 ? vc_n : vc;
assign hs_x = h_go | (hs_n != 0);
reg        vs_r = 0;
assign vs_x = h_go ? ((vc_x == v_at) | (vs_n != 0)) : vs_r;
always @(posedge clk) if (ce_pix) begin
	hs_d <= t_hs;
	hc   <= hc_n;
	if (h0) begin htot <= hc + 1'd1; vs_d <= t_vs; vc <= vc_n; if (v0) vtot <= vc + 1'd1; end
	else if (hc == 10'd300 && line == 8'd100 && ~t_vb) begin
		h_q <= h_adj; v_q <= v_adj; long_q <= long_line;
		if (long_line & ~long_q) htot <= htot + 10'd15;         // the length of this line changes now
		if (~long_line & long_q) htot <= htot - 10'd15;
	end
	if (h_go) hs_n <= 6'd54; else if (hs_n != 0) hs_n <= hs_n - 1'd1;    // 55 dots, 5 lines, as the program sets them
	if (h_go) begin
		vs_r <= vs_x;
		if (vc_x == v_at) vs_n <= 3'd4; else if (vs_n != 0) vs_n <= vs_n - 1'd1;
	end
end

endmodule
