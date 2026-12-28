//============================================================================
//  Equites video: text, one scrolling background, 56 sprites
//
//  6 MHz pixels, 384 x 264 in all, 256 x 208 visible. The timing is an
//  assumption from the board's 12 MHz crystal. Layers, priorities and colours
//  follow MAME's equites.cpp (BSD-3-Clause, Acho A. Tang, Nicola Salmoria).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,            // 48 MHz
	input             reset,

	input             flip,           // the board's latch
	input             turn,           // exact half turn of the picture (added)
	input       [7:0] bgcolor,
	input       [7:0] scroll_x,
	input       [7:0] scroll_y,

	output reg  [9:0] fg_a,           // both text RAMs
	input       [7:0] fg_tile,
	input       [7:0] fg_attr,
	output reg  [7:0] bg_a,
	input      [15:0] bg_q,
	output      [7:0] sp_a,           // sprite RAM, 16 bits
	input      [15:0] sp_q,

	input             rom_wr,         // download, offsets of the whole image
	input      [17:0] rom_a,
	input       [7:0] rom_d,

	input       [3:0] h_adj, v_adj,

	output reg        irq1, irq2,     // one clk pulses
	output reg        stop_pt,        // one clk pulse in each blank: pause starts and ends here
	output reg        ce_pix,
	output reg        hblank, vblank, hsync, vsync,
	output reg [11:0] rgb
);

// ---------------------------------------------------------------- counters
// hc: 0-255 visible. vc: 24-231 visible, as in MAME.
`ifdef SIM_MAME_TIMING               // simulation only: 60 Hz, 256 lines, 800000 clk
// MAME has irq1 at the start of line 24, the first visible one. Here it comes two lines
// earlier, so that its writes don't land in the picture. The games finish their work just
// before it, so the time from irq2 to irq1 has to be MAME's: 150000 clk in 46 longer lines.
localparam H_LAST = 9'd383, V_LAST = 9'd255, IRQ1 = 9'd21;
`ifdef SIM_MAME_DRAW                 // sprites and scroll as they are at the end of the picture, when MAME draws
localparam COPY = 9'd232;
`else
localparam COPY = 9'd20;
`endif
reg [7:0] ext;                       // clk added to the 3072 of a line
wire [7:0] ext_n = (vc >= 232 || vc < 21) ? 8'd189 : (vc == 21) ? 8'd183 : (vc == 22) ? 8'd73 : 8'd23;
wire stay = (hc == 0) && (sub == 0) && (ext != ext_n);
`else
localparam H_LAST = 9'd383, V_LAST = 9'd263, IRQ1 = 9'd21, COPY = 9'd20;
wire stay = 1'b0;
`endif
reg [2:0] sub = 0;
reg [8:0] hc = 0;
reg [8:0] vc = 0;
always @(posedge clk) begin
	irq1 <= 0; irq2 <= 0;
	stop_pt <= (vc == 240) && (hc == 0) && (sub == 0);
`ifdef SIM_MAME_TIMING
	ext <= stay ? ext + 1'd1 : (hc == H_LAST) ? 8'd0 : ext;
`endif
`ifdef SIM_MAME_TIMING
	if (reset) begin sub <= 0; hc <= 0; vc <= 232; end
	else
`endif
	if (!stay) begin                  // also in reset: a CRT needs its sync all the time
		sub <= sub + 1'd1;
		if (sub == 7) begin
			hc <= hc + 1'd1;
			if (hc == H_LAST) begin
				hc <= 0;
				vc <= (vc == V_LAST) ? 9'd0 : vc + 1'd1;
				if (vc == 231) irq2 <= 1;
				if (vc == IRQ1) irq1 <= 1;
			end
		end
	end
end

// ---------------------------------------------------------------- ROMs
reg [7:0] rom_ch[0:4095];
reg [7:0] rom_b2[0:16383], rom_b1[0:32767];
reg [7:0] rom_s2[0:16383], rom_s1[0:32767];
reg [3:0] pr_r[0:255], pr_g[0:255], pr_b[0:255], pr_c[0:255];

always @(posedge clk) if (rom_wr) begin
	if (rom_a[17:12] == 6'h1E) rom_ch[rom_a[11:0]] <= rom_d;
	if (rom_a[17:10] == 8'h7C) case (rom_a[9:8])
		0: pr_r[rom_a[7:0]] <= rom_d[3:0];
		1: pr_g[rom_a[7:0]] <= rom_d[3:0];
		2: pr_b[rom_a[7:0]] <= rom_d[3:0];
		3: pr_c[rom_a[7:0]] <= rom_d[3:0];
	endcase
	if (rom_a[17:14] == 4'h8)  rom_b2[rom_a[13:0]] <= rom_d;
	if (rom_a[17:15] == 3'd5)  rom_b1[rom_a[14:0]] <= rom_d;
	if (rom_a[17:14] == 4'hC)  rom_s2[rom_a[13:0]] <= rom_d;
	if (rom_a[17:15] == 3'd7)  rom_s1[rom_a[14:0]] <= rom_d;
end

// ---------------------------------------------------------------- pixel position
wire [7:0] px = turn ? ~hc[7:0] : hc[7:0];
wire [7:0] py = turn ? ~vc[7:0] : vc[7:0];
wire [7:0] fx = flip ? ~px : px;
wire [7:0] fy = flip ? ~py : py;
`ifdef SIM_MAME_DRAW
reg [7:0] bg_sx, bg_sy;
always @(posedge clk) if (vc == 232 && hc == 0) begin bg_sx <= scroll_x; bg_sy <= scroll_y; end
`else
wire [7:0] bg_sx = scroll_x, bg_sy = scroll_y;
`endif
wire [7:0] bx = fx + bg_sx + (flip ? 8'd10 : 8'd0);
wire [7:0] by = fy + bg_sy;

// sub 0: addresses, 2: RAM data ready, 4: ROM data ready, 6: colour ready
reg [11:0] ch_a;
reg [14:0] bt_a;
reg  [7:0] ch_q, b2_q, b1_q;
reg  [1:0] fgx, bgx;
reg  [4:0] fgc;
reg  [3:0] bgc;
always @(posedge clk) begin
	fg_a <= {fx[7:3], fy[7:3]};
	bg_a <= {by[7:4], bx[7:4]};
	if (sub == 3) begin
		ch_a <= {fg_tile, ~fx[2], fy[2:0]};
		fgx  <= fx[1:0];
		fgc  <= fg_attr[4:0];
		bt_a <= {bg_q[8:0], (bg_q[10] ? ~bx[3:2] : bx[3:2]) + 2'd1, bg_q[9] ? ~by[3:0] : by[3:0]};
		bgx  <= bg_q[10] ? ~bx[1:0] : bx[1:0];
		bgc  <= bg_q[15:12];
	end
	ch_q <= rom_ch[ch_a];
	b2_q <= rom_b2[{bt_a[14], bt_a[12:0]}];
	b1_q <= rom_b1[bt_a];
end

wire [1:0] fg_p = {ch_q[{1'b1, fgx}], ch_q[{1'b0, fgx}]};
wire [2:0] bg_p = {b2_q[{bt_a[13], bgx}], b1_q[{1'b1, bgx}], b1_q[{1'b0, bgx}]};

// ---------------------------------------------------------------- sprites
// The sprite RAM is copied at the end of vblank, then each line is drawn one
// line ahead. Three parts of the RAM are shown. A later part covers an earlier
// one, and in each part a lower address covers a higher one.
reg [15:0] shadow[0:255];
reg [15:0] shq;
reg  [8:0] cp;
assign sp_a = cp[7:0];
reg  [7:0] cp_l; reg cp_v;
always @(posedge clk) begin
	cp_l <= cp[7:0]; cp_v <= ~cp[8];
	if (cp_v) shadow[cp_l] <= sp_q;
	if (reset) cp <= 9'h100;
	else if (vc == COPY && hc == 0 && sub == 0 && !stay) cp <= 0;
	else if (!cp[8]) cp <= cp + 1'd1;
end

wire [8:0] vn  = (vc == V_LAST) ? 9'd0 : vc + 1'd1;
wire [7:0] ly  = turn ? ~vn[7:0] : vn[7:0];

reg  [7:0] sidx;                      // word address of the sprite, even
reg  [3:0] sst;
reg [15:0] satt;
reg  [9:0] spos_x;
reg  [4:0] sx;
reg        sbusy;
reg  [3:0] srow;
reg        bank;

wire       s_flx = ~satt[10] ^ flip;
wire       s_fly = ~satt[9]  ^ flip;
wire [7:0] s_top = (flip ? 8'd240 - shq[7:0] : shq[7:0]) + 8'd1;
wire [7:0] s_dy  = ly - s_top;
wire [9:0] s_lft = (flip ? 10'd240 - {2'b00, shq[15:8]} : {2'b00, shq[15:8]});   // can be below 0

// drawing pipeline
reg         p0v, p1v, p2v, p3v;
reg  [3:0]  p0x, p1x;
reg  [9:0]  p0d, p1d, p2d, p3d;
reg  [14:0] st_a;
reg  [7:0]  s2_q, s1_q;
reg  [1:0]  p1n;
reg         p1s;
reg  [3:0]  scol, clut_q;
wire [2:0]  sp_p = {s2_q[{p1s, p1n}], s1_q[{1'b1, p1n}], s1_q[{1'b0, p1n}]};
reg  [3:0]  st_n0; reg st_s0;

wire [3:0] tx = s_flx ? ~sx[3:0] : sx[3:0];
wire [3:0] ty = (s_fly ? 4'd13 - srow : srow) + 4'd1;

reg [7:0] shadow_a;
always @(posedge clk) shq <= shadow[shadow_a];
always @(*) shadow_a = (sst == 0 || sst == 1) ? {sidx[7:1], 1'b1} : {sidx[7:1], 1'b0};

always @(posedge clk) begin
	p0v <= 0;
	if (reset) begin sbusy <= 0; bank <= 0; sst <= 0; end
	else if (hc == H_LAST && sub == 7) begin
		bank  <= ~bank;
		sidx  <= 8'h2E; sst <= 0; sbusy <= 1;
	end
	else if (sbusy) case (sst)
		0: sst <= 1;
		1: sst <= 2;
		2: begin satt <= shq; sst <= shq[11] ? 4'd7 : 4'd3; end
		3: sst <= 4;
		4: begin
			spos_x <= s_lft;
			srow   <= s_dy[3:0];
			sx     <= 0;
			sst    <= (s_dy < 14) ? 4'd5 : 4'd7;
		end
		5: begin
			p0v <= 1;
			sx  <= sx + 1'd1;
			if (sx == 15) sst <= 7;
		end
		default: begin
			sst <= 0;
			case (sidx)
				8'h00:   sidx <= 8'h7E;       // 1000FC
				8'h70:   sidx <= 8'hFE;       // 1001FC
				8'hD2:   sbusy <= 0;          // 1001A4
				default: sidx <= sidx - 8'd2;
			endcase
		end
	endcase

	// p0: ROM address
	st_a <= {satt[8:0], tx[3:2], ty};
	st_n0 <= {2'b00, tx[1:0]};
	scol <= ~satt[15:12];
	p0d  <= spos_x + {5'd0, sx} - 10'd4;
	// p1: ROM data
	p1v  <= p0v; p1d <= p0d; p1n <= st_n0[1:0]; p1s <= st_a[13];
	s2_q <= rom_s2[{st_a[14], st_a[12:0]}];
	s1_q <= rom_s1[st_a];
	// p2: colour table
	p2v  <= p1v; p2d <= p1d;
	clut_q <= pr_c[{1'b1, scol, sp_p}];
end

// two line buffers: one is drawn while the other is shown and cleared
reg  [3:0] lb0[0:255], lb1[0:255];
reg  [3:0] lq0, lq1;
wire       dr   = p2v && clut_q != 0 && p2d[9:8] == 0;
wire       clr  = (sub == 6) && !hc[8];
wire [7:0] lx   = turn ? ~hc[7:0] : hc[7:0];
wire       we0  = bank ? clr : dr;
wire       we1  = bank ? dr  : clr;
wire [7:0] wa0  = bank ? lx : p2d[7:0];
wire [7:0] wa1  = bank ? p2d[7:0] : lx;
always @(posedge clk) begin
	if (we0) lb0[wa0] <= bank ? 4'd0 : clut_q;
	lq0 <= lb0[lx];
end
always @(posedge clk) begin
	if (we1) lb1[wa1] <= bank ? clut_q : 4'd0;
	lq1 <= lb1[lx];
end
wire [3:0] sp_c = bank ? lq0 : lq1;

// ---------------------------------------------------------------- mixing
reg [7:0]  pen;
reg [11:0] col;
always @(posedge clk) begin
	if (sub == 5)
		pen <= (fg_p != 0 || fgc[4]) ? {1'b0, fgc, fg_p}
		     : (sp_c != 0)           ? {4'd0, sp_c}
		     : (bg_p != 0)           ? {1'b1, bgc, bg_p}
		     :                         bgcolor;
	col <= {pr_r[pen], pr_g[pen], pr_b[pen]};
end

// ---------------------------------------------------------------- output
// A new position is taken in mid picture, so that no sync pulse is cut or doubled.
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (vc == 120 && hc == 0) begin h_pos <= h_adj; v_pos <= v_adj; end
wire signed [8:0] hs0 = 9'sd44 + {{5{h_pos[3]}}, h_pos};       // from the end of the picture
wire signed [8:0] vs0 = 9'sd20 + {{5{v_pos[3]}}, v_pos};
wire [8:0] vo = (vc >= 232) ? vc - 9'd232 : vc + 9'd32;        // lines since the end of the picture
always @(posedge clk) begin
	ce_pix <= 0;
	if (sub == 7 && !stay) begin
		ce_pix <= 1;
		rgb    <= reset ? 12'd0 : col;
		hblank <= hc[8];
		vblank <= (vc < 24) || (vc >= 232);
		hsync  <= hc[8] && ({1'b0, hc[7:0]} >= hs0) && ({1'b0, hc[7:0]} < hs0 + 9'd28);
		if (hc == 256 + 40) vsync <= vblank && (vo >= vs0) && (vo < vs0 + 9'd3);
	end
end

endmodule
