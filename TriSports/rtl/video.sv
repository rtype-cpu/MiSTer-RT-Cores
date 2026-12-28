//============================================================================
//  Tri-Sports: picture. 10 MHz pixels, 640 for a line of 64 us, 512 x 240 seen
//
//  Background: 32 x 30 cells of 16 x 16 pixels, each an 8 x 8 tile drawn twice
//  as large. Sprites: up to 255 of 32 x 32, put into a line buffer during the
//  line before. The board shows two fields of 262.5 lines; rows of the sprites
//  alternate between them, the background is the same in both.
//
//  The sprite search follows the two PLS153 of the board: a sprite that is not
//  on the line takes two pixel clocks, one that is takes eight and then has to
//  wait for the ROMs, 16 pixel clocks for each. What is not reached before the
//  line is over stays unseen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,          // 40 MHz
	input             rst,

	input             progressive,  // no interlace, 262 lines
	input             flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,      // the picture is sent one line later (shorter.sv)

	// processor side
	input      [15:0] din,
	input      [10:0] a,            // word address
	input             we_spr, we_bg, we_pal,
	output      [7:0] spr_q, bg_q,
	output            spr_busy,     // the list is being copied
	output            bg_busy,      // the picture has the memory

	// tile ROM, loading
	input             ld_we,
	input      [16:0] ld_a,
	input       [7:0] ld_d,

	// sprite ROM
	output            rom_req,
	output     [14:0] rom_a,
	input             rom_ack,
	input             rom_we,
	input       [2:0] rom_n,
	input      [15:0] rom_q,

	output reg        irq,          // two lines before every second vertical blank, for one line
	output            vblnk_n, hblnk_n,
	output            frame,        // one clock at the start of the first field

	output reg        ce_pix,
	output reg  [7:0] r, g, b,
	output reg        hblank, vblank, hsync, vsync, field,

	// for shorter.sv
	output            dot,
	output      [9:0] dot_h,
	output      [8:0] dot_v,
	output reg  [1:0] short_on = 0
);

// ------------------------------------------------------------------ counters
reg  [1:0] cd;
reg  [9:0] h;
reg  [9:0] v;
reg        prog = 1;                // taken over at the start of a frame
reg        fl;
reg  [3:0] ha, va;
wire       ce = cd == 3;
wire [9:0] len0 = prog ? 10'd262 : 10'd263;
wire [9:0] last = prog ? 10'd523 : 10'd524;
wire       fld  = v >= len0;
wire [8:0] gv   = 9'(fld ? v - len0 : v);
wire       eol  = h == 10'd639;
assign frame = ce & eol & (v == last);

always @(posedge clk) begin
	cd <= cd + 1'd1; ce_pix <= ce;
	if (ce) begin
		h <= eol ? 10'd0 : h + 1'd1;
		if (eol) v <= v == last ? 10'd0 : v + 1'd1;
		if (eol && v == last) begin prog <= progressive; ha <= h_adj; va <= v_adj; short_on <= shorter; end
		if (eol && gv == 9'd250) fl <= flip;
	end
	irq <= fld && gv == 9'd238;
end
assign vblnk_n = gv < 9'd240;
assign hblnk_n = h < 10'd512;
assign dot = ce, dot_h = h, dot_v = gv;

// ------------------------------------------------------------------ sync
// The horizontal pulse has 47 pixels = 4.7 us, the vertical one three lines. The second field
// begins half a line early, so its lines fall between those of the first.
wire [9:0] hs0 = 10'd536 + {{5{ha[3]}}, ha, 1'b0};      // 520-550
wire [9:0] vs0 = 10'd244 + {{6{va[3]}}, va} + (short_on != 0);
wire [9:0] hsh = hs0 - 10'd320;                         // half a line after hs0, in the next line
reg  [6:0] hsc;
reg  [1:0] vsl;
reg        vsr = 0, half;
always @(posedge clk) if (ce) begin
	if (h == hs0) hsc <= 7'd47; else if (hsc != 0) hsc <= hsc - 1'd1;
	// start in the first field at the half of the line (interlaced), in the second at its hsync
	if (!vsr) begin
		if (fld | prog ? (h == hs0 && gv == vs0[8:0]) : (h == hsh && gv == vs0[8:0] + 1'd1)) begin vsr <= 1; vsl <= 0; half <= ~(fld | prog); end
	end
	else if (h == (half ? hsh : hs0)) begin
		vsl <= vsl + 1'd1;
		if (vsl == 2'd2) vsr <= 0;
	end
end

// ------------------------------------------------------------------ memories
wire [7:0] bg_lo, bg_hi, bg_ql, bg_qh;
reg  [9:0] bg_va;
dpram #(10, 8) bgl (.clk(clk), .a_addr(a[10:1]), .a_din(din[7:0]), .a_we(we_bg & ~a[0]), .a_dout(bg_ql), .b_addr(bg_va), .b_dout(bg_lo));
dpram #(10, 8) bgh (.clk(clk), .a_addr(a[10:1]), .a_din(din[7:0]), .a_we(we_bg &  a[0]), .a_dout(bg_qh), .b_addr(bg_va), .b_dout(bg_hi));
reg a0_r;
always @(posedge clk) a0_r <= a[0];
assign bg_q = a0_r ? bg_qh : bg_ql;

wire [7:0] sp_q;
reg  [9:0] cp_a;
dpram #(10, 8) spram (.clk(clk), .a_addr(a[9:0]), .a_din(din[7:0]), .a_we(we_spr), .a_dout(spr_q), .b_addr(cp_a), .b_dout(sp_q));

reg  [15:0] ta;
wire  [7:0] e1_q, e2_q;
dpram #(16, 8) rom_e2 (.clk(clk), .a_addr(ld_a[15:0]), .a_din(ld_d), .a_we(ld_we & ~ld_a[16]), .a_dout(), .b_addr(ta), .b_dout(e2_q));
dpram #(16, 8) rom_e1 (.clk(clk), .a_addr(ld_a[15:0]), .a_din(ld_d), .a_we(ld_we &  ld_a[16]), .a_dout(), .b_addr(ta), .b_dout(e1_q));

// ------------------------------------------------------------------ copy of the sprite list, 3072 pixel clocks in every vertical blank
reg [11:0] cpc;
reg        copy;
reg        cw;
reg  [9:0] cwa;
always @(posedge clk) begin
	cw <= 0;
	if (ce && h == 0 && gv == 9'd242) begin copy <= 1; cpc <= 0; end
	else if (ce && copy) begin
		cpc <= cpc + 1'd1;
		if (cpc == 12'd3071) copy <= 0;
	end
	if (ce && copy && cpc < 12'd1024) begin cw <= 1; cwa <= cpc[9:0]; end
	cp_a <= cpc[9:0];
	if (rst) copy <= 0;
end
assign spr_busy = copy;
assign bg_busy  = vblnk_n & hblnk_n & (&h[3:2]);

reg  [7:0] idx;
wire [7:0] s_y, s_f, s_c, s_x;
dpram #(8, 8) sy (.clk(clk), .a_addr(cwa[9:2]), .a_din(sp_q), .a_we(cw & cwa[1:0] == 0), .a_dout(), .b_addr(idx), .b_dout(s_y));
dpram #(8, 8) sf (.clk(clk), .a_addr(cwa[9:2]), .a_din(sp_q), .a_we(cw & cwa[1:0] == 1), .a_dout(), .b_addr(idx), .b_dout(s_f));
dpram #(8, 8) sc (.clk(clk), .a_addr(cwa[9:2]), .a_din(sp_q), .a_we(cw & cwa[1:0] == 2), .a_dout(), .b_addr(idx), .b_dout(s_c));
dpram #(8, 8) sx (.clk(clk), .a_addr(cwa[9:2]), .a_din(sp_q), .a_we(cw & cwa[1:0] == 3), .a_dout(), .b_addr(idx), .b_dout(s_x));

// ------------------------------------------------------------------ sprite search, one line before it is shown
localparam [9:0] SWAP = 10'd531;
wire [8:0] flen = (fld & ~prog) | prog ? 9'd262 : 9'd263;
wire [8:0] g2   = gv + 9'd2;         // the line filled from SWAP on is shown after the next one
wire       vlast = g2 >= flen;
reg  [7:0] n_y;                     // compared with the list
reg        n_fld, wb;               // buffer that is written
reg  [7:0] off;                     // where the display begins
reg  [3:0] st;
reg  [4:0] busy;
wire [8:0] nl   = vlast ? g2 - flen : g2;
wire [7:0] sum  = s_y + n_y;
wire       hit  = &sum[7:4];
localparam [3:0] S_IDLE = 0, S_3 = 1, S_2 = 2, S_6 = 3, S_7 = 4, S_5 = 5, S_4 = 6, S_12 = 7, S_13 = 8, S_15 = 9, S_14 = 10, S_10 = 11, S_11 = 12;

// rows waiting for their pixels: {buffer, colour, flip x, x, code, row}
reg [26:0] fifo[0:7];
reg  [2:0] fw, fr;
wire [4:0] row = {sum[3:0], n_fld} ^ {5{s_f[5]}};
always @(posedge clk) begin
	if (ce) begin
		if (busy != 0) busy <= busy - 1'd1;
		if (h == SWAP) begin
			n_y   <= (fl ? 8'd239 - nl[7:0] : nl[7:0]) - 1'd1;
			n_fld <= ~prog & ((vlast ? ~fld : fld) ^ fl);
			wb <= ~wb; idx <= 0;
			st <= nl < 9'd240 ? S_3 : S_IDLE;
		end
		else case (st)
			S_3:  st <= S_2;
			S_2:  st <= S_6;
			S_6:  begin off <= s_y + 8'd2; idx <= 8'd1; st <= S_7; end
			S_7:  st <= S_5;
			S_5:  st <= S_4;
			S_4:  if (hit) st <= S_12;
			      else begin idx <= idx + 1'd1; st <= &idx ? S_IDLE : S_5; end
			S_12: st <= S_13;
			S_13: st <= S_15;
			S_15: if (busy == 0) st <= S_14;
			S_14: begin
				busy <= 5'd15; fw <= fw + 1'd1;
				fifo[fw] <= {wb, ~s_f[1:0], s_f[4], s_x, s_c[7:0], s_f[3], s_f[6], row};
				st <= S_10;
			end
			S_10: st <= S_11;
			S_11: begin idx <= idx + 1'd1; st <= &idx ? S_IDLE : S_5; end
			default: ;
		endcase
	end
	if (rst) begin st <= S_IDLE; fw <= 0; busy <= 0; end
end

// ------------------------------------------------------------------ rows from the ROM into the line buffer
reg         rq;                     // asked for
reg [127:0] in;
reg         full;
reg  [26:0] job, drw;
reg [127:0] px;
reg   [5:0] pc;                     // pixels to go
assign rom_req = rq;
// job: 26 buffer, 25:24 colour, 23 flip, 22:15 x, 14:7 code, 6:5 code bits 8 and 9, 4:0 row
assign rom_a   = {job[5], job[6], job[14:7], job[4:0]};
reg         lw, lwb;
reg   [8:0] lwa;
reg   [5:0] lwd;
wire  [3:0] pen = drw[23] ? px[3:0] : px[127:124];
reg         wait_q;
always @(posedge clk) begin
	lw <= 0;
	if (!rq && !wait_q && !full && fr != fw) begin job <= fifo[fr]; fr <= fr + 1'd1; rq <= 1; end
	if (rq & rom_ack) begin rq <= 0; wait_q <= 1; end
	if (rom_we & wait_q) begin
		in <= {in[111:0], rom_q};
		if (&rom_n) begin wait_q <= 0; full <= 1; end
	end
	if (pc != 0) begin
		lw <= pen != 0; lwb <= drw[26]; lwd <= {drw[25:24], pen};
		lwa <= {drw[22:15], 1'b0} + {4'd0, 5'd0 - pc[4:0]};
		px <= drw[23] ? {4'd0, px[127:4]} : {px[123:0], 4'd0};
		pc <= pc - 1'd1;
	end
	if (full && pc <= 1) begin px <= in; drw <= job; pc <= 6'd32; full <= 0; end
	if (rst) begin rq <= 0; wait_q <= 0; full <= 0; pc <= 0; fr <= 0; end
end

// ------------------------------------------------------------------ line buffers, emptied behind the display
reg        db;                      // buffer that is shown
reg  [8:0] rd_a, cl_a;
reg        cl;
wire [5:0] lb0_q, lb1_q;
dpram #(9, 6) lb0 (.clk(clk), .a_addr(cl & ~db ? cl_a : lwa), .a_din(cl & ~db ? 6'd0 : lwd), .a_we((cl & ~db) | (lw & ~lwb)), .a_dout(), .b_addr(rd_a), .b_dout(lb0_q));
dpram #(9, 6) lb1 (.clk(clk), .a_addr(cl &  db ? cl_a : lwa), .a_din(cl &  db ? 6'd0 : lwd), .a_we((cl &  db) | (lw &  lwb)), .a_dout(), .b_addr(rd_a), .b_dout(lb1_q));

// ------------------------------------------------------------------ pixels
wire       on = h < 10'd512 && gv < 9'd240;
wire [8:0] dx = fl ? 9'd511 - h[8:0] : h[8:0];
wire [7:0] dy = fl ? 8'd239 - gv[7:0] : gv[7:0];
reg        on1, on2;
reg  [3:1] x1;
reg  [2:0] y1;
reg  [1:0] col2;
reg  [1:0] tx2;
reg  [5:0] sp1;
reg  [5:0] pix3;
wire [15:0] cell_d = {bg_hi, bg_lo};
wire [2:0] tx = x1 ^ {3{cell_d[10]}};
wire [2:0] ty = y1 ^ {3{cell_d[11]}};
wire [7:0] n1 = ~e1_q, n2 = ~e2_q;
wire [3:0] bpen = {n1[{~tx2, 1'b1}], n1[{~tx2, 1'b0}], n2[{~tx2, 1'b1}], n2[{~tx2, 1'b0}]};
reg  [8:0] pal[0:63];
wire [8:0] c3 = pal[pix3];
function [7:0] lev(input [2:0] n); lev = {n, n, n[2:1]}; endfunction

reg  [2:1] hb_d, vb_d, hs_d, vs_d, fd_d;
always @(posedge clk) begin
	cl <= 0;
	if (we_pal) pal[a[5:0]] <= din[8:0];
	if (ce) begin
		if (eol) db <= ~wb;
		on1 <= on; x1 <= dx[3:1]; y1 <= dy[2:0];
		sp1 <= db ? lb1_q : lb0_q; cl <= on; cl_a <= rd_a;
		pix3 <= sp1[2:0] != 0 ? sp1 : {col2, bpen}; on2 <= on1;
		{r, g, b} <= on2 ? {lev(c3[8:6]), lev(c3[2:0]), lev(c3[5:3])} : 24'd0;
		hb_d <= {hb_d[1], h >= 10'd512};  hblank <= hb_d[2];
		vb_d <= {vb_d[1], gv >= 9'd240};  vblank <= vb_d[2];
		fd_d <= {fd_d[1], fld & ~prog};   field  <= fd_d[2];
		hs_d <= {hs_d[1], hsc != 0};      hsync  <= hs_d[2];
		vs_d <= {vs_d[1], vsr};           vsync  <= vs_d[2];
	end
	// addresses for the pixel of this ce: valid before the next one
	if (cd == 0) begin bg_va <= {dy[7:3], dx[8:4]}; rd_a <= dx + {off, 1'b0}; end
	// the cell read for the pixel before still stands
	if (cd == 0) begin ta <= {cell_d[15:14], cell_d[9:0], ty, tx[2]}; tx2 <= tx[1:0]; col2 <= ~cell_d[13:12]; end
end

endmodule
