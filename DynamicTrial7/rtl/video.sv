//============================================================================
//  Dynamic Trial 7: picture of one of the two screens
//
//  6.75 MHz pixels, 432 x 262, 320 x 240 seen. "count" is the line number that
//  the program reads from the video chip: the interrupt comes at 245, the first
//  seen line is 5.
//
//  Both video chips (GP9001) have their own memory and registers on the board,
//  the drawing is here once and works for the chosen one. A line is drawn
//  during the line before: the three tile layers into one line buffer, the
//  sprites into another one. The text layer has no buffer.
//
//  The rules for places, priorities and mirrored pictures are those of MAME's
//  gp9001.cpp and dt7.cpp.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,           // 81 MHz

	input             scr_sel, flip_sel,
	input       [3:0] h_adj, v_adj,  // signed: 2 pixels, 1 line for each step

	output reg  [8:0] h,             // raster
	output reg  [8:0] count,
	output reg  [3:0] sub,
	output            refresh,       // one clock, 9 in each line

	input     [135:0] regs0, regs1,  // 8 times {mirrored, value}

	output     [12:0] vram_a,
	input             vram_en,       // no write in this clock
	input      [15:0] vram_q0, vram_q1,

	output reg [14:0] shr_a,         // text and line table in the memory of the 68000s
	input      [15:0] shr_q,
	output reg [14:0] trom_a,
	input       [7:0] trom_q,
	output reg [10:0] pal_a,
	input      [15:0] pal_q0, pal_q1,

	output      [1:0] gfx_req,
	output     [19:0] gfx_a0, gfx_a1,
	input       [1:0] gfx_ack, gfx_we,
	input      [31:0] gfx_q,

	output reg        ce_pix,
	output reg  [7:0] r, g, b,
	output reg        hblank, vblank, hsync, vsync
`ifdef VERILATOR
	, output reg [15:0] late         // lines that were not ready in time
`endif
);

// ------------------------------------------------------------------ raster
initial begin h = 0; count = 0; sub = 0; end
wire eol = h == 9'd431 && sub == 4'd11;
wire sol = h == 0 && sub == 0;
reg        scr = 0, fl = 0;
reg signed [4:0] ha = 0, va = 0;
reg  [5:0] rcnt = 0;
assign refresh = sub == 4'd3 && rcnt == 0;
always @(posedge clk) begin
	sub <= sub == 4'd11 ? 4'd0 : sub + 1'd1;
	if (sub == 4'd11) begin
		h <= h == 9'd431 ? 9'd0 : h + 1'd1;
		rcnt <= rcnt == 6'd47 || h == 9'd431 ? 6'd0 : rcnt + 1'd1;
	end
	if (eol) begin
		count <= count == 9'd261 ? 9'd0 : count + 1'd1;
		if (count == 9'd253) begin scr <= scr_sel; fl <= flip_sel; end
		if (count == 9'd0) begin ha <= $signed({h_adj[3], h_adj}); va <= $signed({v_adj[3], v_adj}); end
	end
end

wire [135:0] regs = scr ? regs1 : regs0;
function [16:0] rg(input [135:0] v, input [2:0] n); rg = v[n * 17 +: 17]; endfunction
wire [15:0] vram_q = scr ? vram_q1 : vram_q0;

// line drawn now, for the next one on the screen
wire       draw  = count >= 9'd4 && count < 9'd244;
wire       start = sol & draw;
wire [7:0] dl    = fl ? 8'(9'd243 - count) : 8'(count - 9'd4);

// ------------------------------------------------------------------ sprites: once a frame places are worked out from
// the copy of the list, then the copy is made again
reg  [2:0] sst = 0;
reg  [9:0] ci;
reg        cw;
reg  [9:0] cwa, bra;
wire [15:0] bq;
ram2 #(10, 16) sbuf(.clk(clk), .a_addr(cwa), .a_din(vram_q), .a_we(cw), .a_dout(), .b_addr(bra), .b_en(1'b1), .b_dout(bq));

wire [16:0] spx = rg(regs, 6), spy = rg(regs, 7);
reg  [8:0] orgx, orgy, oldx, oldy;
reg [15:0] sa, sn, sxw, syw;
wire [8:0] bx = (sa[14] ? oldx : orgx) + sxw[15:7], by = (sa[14] ? oldy : orgy) + syw[15:7];
reg  [8:0] bxr, byr;
function signed [9:0] place(input [8:0] p, input f);
	reg signed [10:0] v;
	begin
		v = $signed({2'b00, p}) - (f ? 11'sd7 : 11'sd0);
		if (v >= (f ? 11'sh1C0 : 11'sh180)) v = v - 11'sh200;
		place = v[9:0];
	end
endfunction
wire signed [9:0] px = place(bxr, sa[12]), py = place(byr, sa[13]);
reg        lw;
reg  [8:0] ln, lcnt;
reg [56:0] ld;
wire [56:0] lq;
wire       ladv;
reg  [8:0] la;
ram2 #(8, 57) slist(.clk(clk), .a_addr(ln[7:0]), .a_din(ld), .a_we(lw), .a_dout(), .b_addr(la[7:0]), .b_en(ladv), .b_dout(lq));

reg  [2:0] ss;
always @(posedge clk) begin
	cw <= 0; lw <= 0;
	if (lw) ln <= ln + 1'd1;
	case (sst)
		0: if (sol && count == 9'd255) begin
			sst <= 1; ci <= 0; bra <= 0; ss <= 0; ln <= 0;
			orgx <= -(spx[8:0] + (spx[16] ? -9'h17B : -9'h1CC));
			orgy <= -(spy[8:0] + (spy[16] ? -9'h108 : -9'h1EF));
		end
		1: begin                                      // eight clocks for each sprite
			ss <= ss + 1'd1;
			if (ci == 0 && ss == 0) begin oldx <= orgx; oldy <= orgy; end
			bra <= bra + (ss < 4);
			case (ss)
				1: sa  <= bq;
				2: sn  <= bq;
				3: sxw <= bq;
				4: syw <= bq;
				5: begin bxr <= bx; byr <= by; if (sa[15]) begin oldx <= bx; oldy <= by; end end
				6: begin
					ld <= {sa[11:8], sa[7:2], sa[12] ^ spx[16], sa[13] ^ spy[16], sa[0], sn, sxw[3:0], syw[3:0],
						spx[16] ? 10'sd320 - px : px, spy[16] ? 10'sd240 - py : py};
					lw <= sa[15];
				end
				7: begin ci <= ci + 1'd1; if (ci == 10'd255) begin sst <= 2; ci <= 0; end end
				default: ;
			endcase
		end
		2: begin lcnt <= ln; sst <= 3; ss <= 0; end
		3: if (vram_en) begin                         // copy: address, data, next one
			ss <= ss == 2 ? 3'd0 : ss + 1'd1;
			if (ss == 2) begin cw <= 1; cwa <= ci; ci <= ci + 1'd1; if (&ci) sst <= 0; end
		end
		default: sst <= 0;
	endcase
end

// search and draw
reg  [2:0] pst = 0;
reg        s_wait = 0;
wire       s_full, s_ready;
reg        s_push, s_new;
reg [19:0] s_a;
reg signed [9:0] s_x, xrun;
reg        s_rev;
reg [10:0] s_info;
reg  [3:0] col;
reg [16:0] tn;
reg  [9:0] drow;
wire signed [9:0] ly = lq[9:0], lx = lq[19:10];
wire [3:0] lh = lq[23:20], lwd = lq[27:24];
wire [16:0] lnum = lq[44:28];
wire       lfy = lq[45], lfx = lq[46];
wire signed [10:0] away = lfy ? $signed({ly[9], ly}) + 11'sd7 - $signed({3'd0, dl}) : $signed({3'd0, dl}) - $signed({ly[9], ly});
wire       hit = ~away[10] && away[9:3] <= {3'd0, lh};
wire       seen = xrun > -10'sd8 && xrun < 10'sd320;
assign ladv = pst == 1 || (pst == 2 && ~hit) || (pst == 4 && col == lwd && (~seen | ~s_full) & ~s_push);
always @(posedge clk) begin
	s_push <= 0;
	if (ladv) la <= la + 1'd1;
	case (pst)
		1: pst <= lcnt == 0 ? 3'd0 : 3'd2;
		2: if (hit) begin pst <= 3; drow <= away[9:0]; end else if (la == lcnt) pst <= 0;
		3: begin pst <= 4; tn <= lnum + drow[6:3] * ({1'b0, lwd} + 5'd1); col <= 0; xrun <= lx; s_new <= 1; end
		4: if ((~seen | ~s_full) & ~s_push) begin
			s_push <= seen; s_a <= {tn, drow[2:0]}; s_x <= xrun; s_rev <= lfx; s_info <= {lq[56:53], 1'b0, lq[52:47]};
			tn <= tn + 1'd1; xrun <= lfx ? xrun - 10'sd8 : xrun + 10'sd8; col <= col + 1'd1;
			if (col == lwd) pst <= la == lcnt ? 3'd0 : 3'd2;
		end
		default: ;
	endcase
	if (s_push) s_new <= 0;
	if (sol) begin pst <= 0; la <= 0; end
	if (sol) s_wait <= draw; else if (s_wait & s_ready) begin s_wait <= 0; pst <= 1; end
end

// ------------------------------------------------------------------ tile layers
reg  [2:0] tst = 0;
wire       t_full, t_ready;
reg        t_push, t_new, t_wait = 0;
reg  [1:0] lay;
reg  [5:0] run8;
reg  [8:0] tsx, tsy;
reg [19:0] t_a;
reg signed [9:0] t_x;
reg        t_rev;
reg [10:0] t_info;
reg [15:0] tattr;
reg [12:0] ta;
wire [16:0] tlx = rg(regs, {lay, 1'b0}), tly = rg(regs, {lay, 1'b1});
wire [8:0] offn = 9'h1D6 + {6'd0, lay, 1'b0}, offf = 9'h02A - {6'd0, lay, 1'b0};
wire       tfx = tlx[16];
assign vram_a = sst == 3 ? {3'b110, ci} : ta;
always @(posedge clk) begin
	t_push <= 0;
	if (vram_en | tst == 5) case (tst)
		1: begin
			tsx <= tfx ? tlx[8:0] - offf : tlx[8:0] - offn;
			tsy <= tly[16] ? tly[8:0] - 9'h011 - {1'b0, dl} : tly[8:0] - 9'h1EF + {1'b0, dl};
			run8 <= 0; t_new <= 1; tst <= 2;
		end
		2: begin ta <= {lay, tsy[8:4], tsx[8:4], 1'b0}; tst <= 3; end
		3: begin ta[0] <= 1; tst <= 4; end
		4: begin tattr <= vram_q; tst <= 5; end
		5: if (~t_full & ~t_push) begin
			t_push <= 1; t_a <= {vram_q[14:0], tsy[3], tsx[3], tsy[2:0]}; t_rev <= tfx;
			t_x <= $signed({1'b0, run8, 3'd0}) - $signed({7'd0, tfx ? ~tsx[2:0] : tsx[2:0]});
			t_info <= {tattr[11:9], 1'b0, tattr[6:0]};
			tsx <= tfx ? tsx - 9'd8 : tsx + 9'd8;
			run8 <= run8 + 1'd1;
			if (run8 == 6'd40) begin lay <= lay + 1'd1; tst <= lay == 2 ? 3'd0 : 3'd1; end else tst <= 2;
		end
		default: ;
	endcase
	if (t_push) t_new <= 0;
	if (sol) begin tst <= 0; lay <= 0; end
	if (sol) t_wait <= draw; else if (t_wait & t_ready) begin t_wait <= 0; tst <= 1; end
end

// ------------------------------------------------------------------ line buffers: {priority, colour, dot}
wire       ld_we, ld_wes;
wire [8:0] te_ra, te_wa, se_ra, se_wa;
wire [14:0] te_q, te_d, se_q, se_d, td_n, sd_n;
reg  [14:0] td_q, sd_q;
reg  [8:0] disp_x;
wire       seen_line = count >= 9'd5 && count < 9'd245;
wire       clr = sub == 4'd8 && h < 9'd320 && seen_line;
wire       bank = count[0];
rowdraw tdraw(.clk(clk), .abort(sol), .ready(t_ready), .push(t_push), .full(t_full), .first(t_new), .a(t_a), .x(t_x), .rev(t_rev), .info(t_info),
	.gfx_req(gfx_req[0]), .gfx_a(gfx_a0), .gfx_ack(gfx_ack[0]), .gfx_we(gfx_we[0]), .gfx_q(gfx_q), .ra(te_ra), .q(te_q), .wa(te_wa), .d(te_d), .we(ld_we));
rowdraw sdraw(.clk(clk), .abort(sol), .ready(s_ready), .push(s_push), .full(s_full), .first(s_new), .a(s_a), .x(s_x), .rev(s_rev), .info(s_info),
	.gfx_req(gfx_req[1]), .gfx_a(gfx_a1), .gfx_ack(gfx_ack[1]), .gfx_we(gfx_we[1]), .gfx_q(gfx_q), .ra(se_ra), .q(se_q), .wa(se_wa), .d(se_d), .we(ld_wes));
linebuf tbuf(.clk(clk), .bank(bank), .e_ra(te_ra), .e_q(te_q), .e_wa(te_wa), .e_d(te_d), .e_we(ld_we),  .d_a(disp_x), .d_q(td_n), .d_clr(clr));
linebuf pbuf(.clk(clk), .bank(bank), .e_ra(se_ra), .e_q(se_q), .e_wa(se_wa), .e_d(se_d), .e_we(ld_wes), .d_a(disp_x), .d_q(sd_n), .d_clr(clr));
`ifdef VERILATOR
initial late = 0;
always @(posedge clk) if (eol && draw && (~t_ready || ~s_ready || tst != 0 || pst != 0)) late <= late + 1'd1;
`endif

// ------------------------------------------------------------------ text: line table at the end of the line before, then dot by dot
wire [8:0] nl  = count - 9'd4;                        // next line
wire [7:0] tl  = fl ? 8'd239 - nl[7:0] : nl[7:0];
reg        tflip;
reg [15:0] lsel, lscr;
wire [8:0] tx_y = lsel[8:0] - 9'h100;                  // less 900h
reg  [8:0] tx_x;
reg  [7:0] tbyte;
reg  [4:0] tcol;
wire [2:0] toff = {scr, 2'b00};
wire [3:0] tdot = tx_x[0] ? tbyte[3:0] : tbyte[7:4];
wire       spr_top = sd_q[3:0] != 0 && sd_q[14:11] >= {td_q[14:12], 1'b0};
always @(posedge clk) begin
	if (h < 9'd320) begin
		case (sub)
			0: disp_x <= fl ? 9'd319 - h : h;
			1: tx_x <= tflip ? 9'h13F - disp_x + 9'h15F - {6'd0, toff} - lscr[8:0] : disp_x + lscr[8:0] - 9'h1E0 - {6'd0, toff};
			2: shr_a <= 15'h4800 + {3'd0, tx_y[8:3], tx_x[8:3]};
			4: begin td_q <= td_n; sd_q <= sd_n; end
			7: begin trom_a <= {shr_q[9:0], tx_y[2:0], tx_x[2:1]}; tcol <= shr_q[15:11]; end
			9: tbyte <= trom_q;
			10: pal_a <= tdot != 0 ? {2'b11, tcol, tdot} : spr_top ? {1'b0, sd_q[9:0]} : td_q[10:0];
			default: ;
		endcase
	end
	else if (sub == 11) case (h)
		400: shr_a <= 15'h7800 + {12'd0, toff};
		401: begin tflip <= ~shr_q[15]; shr_a <= 15'h7800 + {4'd0, tl, toff}; end
		402: begin lsel <= shr_q; shr_a[0] <= 1; end
		403: lscr <= shr_q;
		default: ;
	endcase
end

// ------------------------------------------------------------------ colours and output, one dot later
reg        hb1, vb1, hs1, vs1, hb2, vb2, hs2, vs2;
wire [15:0] pq = scr ? pal_q1 : pal_q0;
wire signed [9:0] hsp = 10'sd352 + {{4{ha[4]}}, ha, 1'b0}, vsp = 10'sd250 + {{5{va[4]}}, va};
always @(posedge clk) begin
	ce_pix <= sub == 0;                                // in the middle of a dot, whose data stands from sub 6 to sub 6
	if (sub == 0) begin
		hb1 <= h >= 9'd320; vb1 <= ~seen_line;
		if (h == hsp[8:0]) begin hs1 <= 1; vs1 <= count >= vsp[8:0] && count < vsp[8:0] + 9'd3; end
		if (h == hsp[8:0] + 9'd32) hs1 <= 0;
	end
	if (sub == 6) begin
		hblank <= hb2; vblank <= vb2; hsync <= hs2; vsync <= vs2;
		{r, g, b} <= hb2 | vb2 ? 24'd0 : {pq[4:0], pq[4:2], pq[9:5], pq[9:7], pq[14:10], pq[14:12]};
	end
	if (sub == 7) begin hb2 <= hb1; vb2 <= vb1; hs2 <= hs1; vs2 <= vs1; end
end

endmodule

//----------------------------------------------------------------------------
// Rows of eight dots: asks the memory for them, up to four on the way, and puts them into the line buffer where the
// new dot is not transparent and its priority is not lower than the old one's.
module rowdraw
(
	input             clk,
	input             abort,         // start of a line: forget what is left
	output            ready,         // nothing to do

	input             push,
	output            full,
	input             first,         // may lie over the row before
	input      [19:0] a,
	input signed [9:0] x,
	input             rev,
	input      [10:0] info,          // priority, colour

	output            gfx_req,
	output     [19:0] gfx_a,
	input             gfx_ack, gfx_we,
	input      [31:0] gfx_q,

	output reg  [8:0] ra,
	input      [14:0] q,
	output reg  [8:0] wa,
	output reg [14:0] d,
	output reg        we
);
reg [42:0] tag[0:3];
reg [31:0] dat[0:3];
reg  [2:0] wp = 0, rp = 0, dp = 0, pp = 0;
reg  [2:0] stop = 0;
reg        kill = 0;
wire [2:0] lvl = wp - pp;
assign full  = lvl >= 3'd4 || kill;
assign ready = ~kill && wp == pp && ~v0 && ~v1 && ~v2;
assign gfx_req = rp != wp && ~kill;
wire [42:0] rt = tag[rp[1:0]];
assign gfx_a = rt[19:0];

reg  [2:0] i = 0;
reg  [1:0] gap = 3;
wire [42:0] pt = tag[pp[1:0]];
wire [31:0] pd = dat[pp[1:0]];
wire [2:0] bitn = pt[30] ? i : ~i;                     // leftmost dot in bit 7
wire signed [9:0] xx = $signed(pt[29:20]) + $signed({7'd0, i});
reg        v0 = 0, v1 = 0, v2 = 0;
reg [14:0] p0, p1, p2;
reg  [8:0] x1, x2;
always @(posedge clk) begin
	if (push) begin tag[wp[1:0]] <= {first, info, rev, x, a}; wp <= wp + 1'd1; end
	if (gfx_ack) rp <= rp + 1'd1;
	if (gfx_we) begin dat[dp[1:0]] <= gfx_q; dp <= dp + 1'd1; end

	v0 <= 0;
	if (pp != dp && ~kill) begin
		if (pt[42] && gap != 0) gap <= gap - 1'd1;
		else begin
			ra <= xx[8:0]; v0 <= ~xx[9] && xx < 10'sd320;
			p0 <= {pt[41:31], pd[{2'b11, bitn}], pd[{2'b10, bitn}], pd[{2'b01, bitn}], pd[{2'b00, bitn}]};
			i <= i + 1'd1;
			if (&i) begin pp <= pp + 1'd1; gap <= 2'd3; end
		end
	end
	v1 <= v0; p1 <= p0; x1 <= ra;
	v2 <= v1; p2 <= p1; x2 <= x1;
	we <= v1 && p1[3:0] != 0 && p1[14:11] >= q[14:11]; wa <= x1; d <= p1;

	if (abort) begin kill <= 1; stop <= 0; end
	else if (kill) begin
		if (stop != 5) stop <= stop + 1'd1;
		else if (rp == dp) begin kill <= 0; wp <= 0; rp <= 0; dp <= 0; pp <= 0; i <= 0; gap <= 3; end
	end
end
endmodule

//----------------------------------------------------------------------------
// Two lines: one is drawn while the other one is shown and emptied
module linebuf
(
	input             clk,
	input             bank,          // line that is shown
	input       [8:0] e_ra, e_wa,
	output     [14:0] e_q,
	input      [14:0] e_d,
	input             e_we,
	input       [8:0] d_a,
	output     [14:0] d_q,
	input             d_clr
);
wire [14:0] q0, q1;
ram2 #(9, 15) m0(.clk(clk), .a_addr(bank ? e_wa : d_a), .a_din(bank ? e_d : 15'd0), .a_we(bank ? e_we : d_clr), .a_dout(), .b_addr(bank ? e_ra : d_a), .b_en(1'b1), .b_dout(q0));
ram2 #(9, 15) m1(.clk(clk), .a_addr(bank ? d_a : e_wa), .a_din(bank ? 15'd0 : e_d), .a_we(bank ? d_clr : e_we), .a_dout(), .b_addr(bank ? d_a : e_ra), .b_en(1'b1), .b_dout(q1));
assign e_q = bank ? q0 : q1;
assign d_q = bank ? q1 : q0;
endmodule
