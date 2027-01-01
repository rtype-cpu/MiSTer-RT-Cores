//============================================================================
//  Vega (Olympia, 1982): the whole board, without the controls and the menu
//
//  Written from the board's schematics (four sheets).
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The background colour PROM r9 is used, from the schematics; MAME does not model it.
//
// The crystal is 10.7 MHz, from the schematics; this differs from MAME, which has 10.92 MHz.
//
// Objects can move in steps of 2 dots over the whole width, from the schematics; this differs
// from MAME, which places them at half scale.
module vega
(
	input             clk,          // 42.8 MHz, four times the crystal
	input             reset,
	input             pause,

	input       [7:0] in_b,         // 8255 port B, active low
	input       [2:0] coin_n,       // tilt, coin 1, coin 2: active low
	input       [6:0] dip,          // 1 = switch on

	input             flip,
	input             hz50,         // the board's own 312 lines instead of 276
	input             slow,         // the board's game speed with 276 lines
	input       [3:0] hpos, vpos,
	input       [1:0] shorter,      // the visible part of a line: 0 as it is, 1 15/16, 2 7/8 of the time

	output            ce_pix,
	output            hblank, vblank, hsync, vsync,
	output     [23:0] rgb,
	output     [15:0] audio,

	input             dl_wr,
	input      [14:0] dl_addr,
	input       [7:0] dl_data

`ifdef SIM
	,output     [7:0] dbg_p2, dbg_a, dbg_do,
	output            dbg_rd, dbg_wr, dbg_frz,
	output     [11:0] dbg_pc,
	output      [9:0] dbg_hc,
	output      [8:0] dbg_vc,
	output      [5:0] dbg_pix,
	output            dbg_vis,
	input             sim_io,       // the test drives both input ports
	input       [7:0] sim_b, sim_c,
	input             sim_skip,     // no picture: 16 clocks for 30 dots
	output            dbg_cyc
`endif
);

//////////////////////////// raster: 700 dots, dot 0 is the first dot of a character

reg  [1:0] div = 0;
reg  [9:0] hc = 0;
reg  [8:0] vc = 0;
reg        lines312 = 0;
wire [8:0] last = lines312 ? 9'd311 : 9'd275;
`ifdef SIM
reg        skip = 0;
reg  [3:0] sk = 0;
wire       ce = div == 3 && !skip;
always @(posedge clk) begin
	sk <= skip ? sk + 1'd1 : 4'd0;
	if (cpu_cen | (frz && ce && hc == 1)) skip <= sim_skip && !frz;
	if (skip && sk == 15) begin
		hc <= hc + 10'd30;
		if (hc >= 670) begin
			hc <= hc - 10'd670;
			vc <= vc + 1'd1;
			if (vc == last) begin vc <= 0; lines312 <= hz50; end
		end
	end
end
wire sk_at = skip && sk == 14 && hc <= 567 && hc > 537;
`else
wire       ce = div == 3;
localparam skip = 0, sk_at = 0;
`endif
always @(posedge clk) begin
	if (!skip) div <= div + 1'd1; else div <= 0;
	if (ce) begin
		hc <= hc + 1'd1;
		if (hc == 699) begin
			hc <= 0;
			vc <= vc + 1'd1;
			if (vc == last) begin vc <= 0; lines312 <= hz50; end
		end
	end
end

// The controller's vertical blanking changes near the start of the horizontal blanking of the line before
reg vbl_b = 0;                                                // VERTICAL BLANKING pin
wire at567 = (ce && hc == 567) | sk_at;
always @(posedge clk) if (at567) begin
	if (vc == 239) vbl_b <= 1;
	if (vc == last) vbl_b <= 0;
end
wire vbl_start = at567 && vc == 239;

//////////////////////////// pause: starts and ends at one point of the picture

reg frz = 0;
always @(posedge clk) begin
	if (ce && hc == 0 && vc == 200) frz <= pause;
	if (reset) frz <= 0;
end

//////////////////////////// clocks: CPU cycle = 30 dots, sound chip = 6 dots

reg [2:0] d6 = 0;
reg [2:0] d5 = 0;
`ifdef SIM
wire ay_cen  = skip ? sk == 3 || sk == 6 || sk == 9 || sk == 12 || sk == 15 : ce && !frz && d6 == 5;
wire cpu_cen = skip ? sk == 15 : ay_cen && d5 == 4;
assign dbg_cyc = cpu_cen;
`else
wire ay_cen  = ce && !frz && d6 == 5;
wire cpu_cen = ay_cen && d5 == 4;
`endif
always @(posedge clk) if (ce && !frz) begin
	d6 <= d6 == 5 ? 3'd0 : d6 + 1'd1;
	if (d6 == 5) d5 <= d5 == 4 ? 3'd0 : d5 + 1'd1;
end

// Interrupt once per picture. For the board's game speed with 276 lines, 3 of 26 pictures get none.
reg [8:0] acc = 0;
reg       irq_ok = 1;
wire      full_speed = lines312 | ~slow;
wire [9:0] acc_n = acc + 10'd276;
always @(posedge clk) begin
	if (vbl_start && !frz) begin
		if (full_speed) irq_ok <= 1;
		else if (acc_n >= 312) begin acc <= 9'(acc_n - 10'd312); irq_ok <= 1; end
		else begin acc <= acc_n[8:0]; irq_ok <= 0; end
	end
	if (reset) begin acc <= 0; irq_ok <= 1; end
end

//////////////////////////// CPU

wire [11:0] pc;
wire  [7:0] prg_q;
wire  [7:0] p1_o, p2_o, io_a, io_do;
reg   [7:0] io_di;
wire        io_rd, io_wr, prog;
wire        t1;

i8035 cpu
(
	.clk(clk), .cen(cpu_cen), .rst(reset),
	.rom_a(pc), .rom_d(prg_q),
	.p1_i({1'b1, dip}), .p1_o(p1_o),
	.p2_i(8'hFF), .p2_o(p2_o),
	.t0(1'b1), .t1(t1),
	.int_n(~(vbl_b & irq_ok)),
	.io_a(io_a), .io_do(io_do), .io_di(io_di), .io_rd(io_rd), .io_wr(io_wr),
	.prog(prog), .pc_o()
);

// 0000-0FFF rom10a (two banks, P1.7), 1000-17FF rom9
wire [12:0] prg_a = pc[11] ? {2'b10, pc[10:0]} : {1'b0, p1_o[7], pc[10:0]};
dpram #(13) prg_rom(.clk(clk), .a_addr(dl_addr[12:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr < 15'h1800), .a_dout(), .b_addr(prg_a), .b_dout(prg_q));

wire [2:0] sel = p2_o[4:2];
wire sel_ppi = sel == 0, sel_ay = sel == 1, sel_riot = sel == 2, sel_vid = sel == 3, sel_obj = sel == 4;

// 8255: port A writes the text RAM (mode 2), B and C are inputs
wire txt_we = io_wr & sel_ppi & p2_o[7:6] == 0;

// port C bits 0-2: a closing switch clears its latch, the end of a PROG pulse sets it
// Added: the program wants a switch closed at two readings in a row, one per picture, so a tap of 20 ms could get lost.
// Every press lasts at least until the fourth picture start after it, also when it came during a pause.
reg  [2:0] coin_q = 7, coin_o = 7;
reg  [2:0] c_n0 = 0, c_n1 = 0, c_n2 = 0;
wire [2:0] coin_h = coin_n & {c_n2 == 0, c_n1 == 0, c_n0 == 0};
always @(posedge clk) begin
	coin_o <= coin_n;
	if (vbl_start && !frz) begin
		if (c_n0 != 0) c_n0 <= c_n0 - 1'd1;
		if (c_n1 != 0) c_n1 <= c_n1 - 1'd1;
		if (c_n2 != 0) c_n2 <= c_n2 - 1'd1;
	end
	if (coin_o[0] & ~coin_n[0]) c_n0 <= 4;
	if (coin_o[1] & ~coin_n[1]) c_n1 <= 4;
	if (coin_o[2] & ~coin_n[2]) c_n2 <= 4;
	if (prog) coin_q <= 7;
	if (!coin_h[0]) coin_q[0] <= 0;
	if (!coin_h[1]) coin_q[1] <= 0;
	if (!coin_h[2]) coin_q[2] <= 0;
	if (reset) begin coin_q <= 7; c_n0 <= 0; c_n1 <= 0; c_n2 <= 0; end
end

// INS8154: 128 bytes of RAM, port A = player X, port B = player type
reg [7:0] ram[0:127];
reg [7:0] ram_q;
reg [7:0] ora, orb, ddra, ddrb;
always @(posedge clk) begin
	ram_q <= ram[io_a[6:0]];
	if (io_wr && sel_riot && p2_o[6]) ram[io_a[6:0]] <= io_do;
	if (io_wr && sel_riot && !p2_o[6]) case (io_a[6:0])
		7'h20: ora  <= io_do;
		7'h21: orb  <= io_do;
		7'h22: ddra <= io_do;
		7'h23: ddrb <= io_do;
		default: ;
	endcase
	if (reset) begin ora <= 0; orb <= 0; ddra <= 0; ddrb <= 0; end
end
wire [7:0] pl_x = (ora & ddra) | ~ddra;
wire [7:0] pl_t = (orb & ddrb) | ~ddrb;

`ifdef SIM
wire [7:0] rd_b = sim_io ? sim_b : in_b;
wire [7:0] rd_c = sim_io ? sim_c : {5'b11011, coin_q};
`else
wire [7:0] rd_b = in_b;
wire [7:0] rd_c = {5'b11011, coin_q};
`endif
always @* begin
	io_di = 8'hFF;
	if (sel_ppi && p2_o[7:6] == 1) io_di = rd_b;
	if (sel_ppi && p2_o[7:6] == 2) io_di = rd_c;
	if (sel_riot) io_di = p2_o[6] ? ram_q : io_a[6:0] == 7'h20 ? pl_x : io_a[6:0] == 7'h21 ? pl_t : 8'hFF;
end

//////////////////////////// sound: a write sets the chip's address, a read writes the data;
//////////////////////////// both come from the CPU's address

reg  [1:0] ay_bus = 0;                                        // {bdir, bc1}, held until the chip's next clock
reg  [7:0] ay_din;
always @(posedge clk) begin
	if (sel_ay && (io_wr | io_rd)) begin ay_bus <= {1'b1, io_wr}; ay_din <= io_a; end
	else if (ay_cen) ay_bus <= 0;
	if (reset) ay_bus <= 0;
end
wire [9:0] snd;
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay
(
	.rst_n(~reset), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_bus[1]), .bc1(ay_bus[0]), .din(ay_din),
	.sel(1'b1), .dout(), .sound(snd), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(),
	.IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
// The drawing ties T1 to port B bit 2 of the sound chip, which the program leaves at 0. With T1 = 0 the MLS counter
// can never rise (the program only counts when T1 = 1), so the machine must read 1 here.
assign t1 = 1'b1;
assign audio = {snd, 6'd0};

//////////////////////////// video registers

reg [7:0] py, by, bxl, bxh, oy0, oy1, oy2;
reg [8:0] ox0, ox1, ox2;
reg [3:0] ot0, ot1, ot2;
always @(posedge clk) if (io_wr) begin
	if (sel_vid) case (io_a[2:0])
		0: py  <= io_do;
		1: by  <= io_do;
		2: bxl <= io_do;
		3: bxh <= io_do;
		4: ox0[7:0] <= io_do;
		5: ox0[8]   <= io_do[0];
		6: oy0 <= io_do;
		7: ot0 <= io_do[3:0];
	endcase
	if (sel_obj) case (io_a[2:0])
		0: ox1[7:0] <= io_do;
		1: ox1[8]   <= io_do[0];
		2: oy1 <= io_do;
		3: ot1 <= io_do[3:0];
		4: ox2[7:0] <= io_do;
		5: ox2[8]   <= io_do[0];
		6: oy2 <= io_do;
		7: ot2 <= io_do[3:0];
	endcase
end

// the player's picture changes with every picture (7493, clocked by the vertical blanking)
reg [1:0] anim = 0;
always @(posedge clk) if (vbl_start && !frz && irq_ok) anim <= anim + 1'd1;

//////////////////////////// lines: the vertical counters are the registers plus the line

// The line being drawn, from dot 568 on: the counters step in the horizontal blanking.
reg  [7:0] ln = 0;
reg        ln_ok = 0;
wire [8:0] vn = vc == last ? 9'd0 : vc + 1'd1;
always @(posedge clk) if (ce && hc == 567) begin
	ln <= flip ? 8'd239 - vn[7:0] : vn[7:0];
	ln_ok <= vn < 240;
end
reg [7:0] ylp, yl0, yl1, yl2, ylb;
always @(posedge clk) begin
	ylp <= py  + ln + 1'd1;
	yl0 <= oy0 + ln + 1'd1;
	yl1 <= oy1 + ln + 1'd1;
	yl2 <= oy2 + ln + 1'd1;
	ylb <= by  + (bxh[4] ? ln + 1'd1 : {1'b0, ln[7:1]} + ln[0]);   // bit 4 low: every line twice
end

wire ce2 = ce & hc[0];                                        // 5.35 MHz, its edges are at the even dots
wire h_ld = hc == 565 || hc == 567;                           // RIGA low

//////////////////////////// background

reg  [11:0] bx;
reg   [5:0] tile;
reg   [4:0] pal_l;
reg   [7:0] bg_l;
wire  [5:0] map_q;
wire  [7:0] g2_q, g3_q, g4_q;
wire  [3:0] bgp_q;
always @(posedge clk) if (ce2) begin
	bx <= h_ld ? {bxh[3:0], bxl} : bx + 1'd1;
	if (bx[4:0] == 31) tile <= map_q;
	if (bx[1:0] == 3) begin
		pal_l <= tile[4:0];
		bg_l  <= tile[1:0] == 0 ? g2_q : tile[1:0] == 1 ? g3_q : tile[1:0] == 2 ? g4_q : 8'hFF;
	end
end
wire [10:0] g_a = {tile[2], tile[3], tile[4], bx[4:2], ylb[4:0] ^ {5{tile[5]}}};
dpram #(11,6) map_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data[5:0]), .a_we(dl_wr && dl_addr[14:11] == 4'hC), .a_dout(), .b_addr({bxh[5], bx[11:5], ylb[7:5]}), .b_dout(map_q));
dpram #(11) g2_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'h5), .a_dout(), .b_addr(g_a), .b_dout(g2_q));
dpram #(11) g3_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'h6), .a_dout(), .b_addr(g_a), .b_dout(g3_q));
dpram #(11) g4_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'h7), .a_dout(), .b_addr(g_a), .b_dout(g4_q));

//////////////////////////// objects

reg        oph;                                               // 2.675 MHz
wire       oph_n = h_ld ? 1'b1 : ~oph;
reg  [7:0] on0, on1, on2;
wire       oload = hc >= 565 && hc < 669;                     // horizontal blanking
wire       ck0 = oph ^ ox0[0], ck1 = oph ^ ox1[0], ck2 = oph ^ ox2[0];
always @(posedge clk) if (ce2) begin
	oph <= oph_n;
	if ((oph_n ^ ox0[0]) & ~ck0) on0 <= oload ? ox0[8:1] : on0 + 1'd1;
	if ((oph_n ^ ox1[0]) & ~ck1) on1 <= oload ? ox1[8:1] : on1 + 1'd1;
	if ((oph_n ^ ox2[0]) & ~ck2) on2 <= oload ? ox2[8:1] : on2 + 1'd1;
end
wire act0 = &on0[7:4] & &yl0[7:5];
wire act1 = &on1[7:4] & &yl1[7:5] & ~act0;
wire act2 = &on2[7:4] & &yl2[7:5] & ~act0 & ~act1;
wire oact = act0 | act1 | act2;
wire       o_ck = act0 ? ck0 : act1 ? ck1 : act2 ? ck2 : 1'b1;
wire [3:0] o_n  = act0 ? on0[3:0] : act1 ? on1[3:0] : act2 ? on2[3:0] : 4'hF;
wire [3:0] o_t  = act0 ? ot0 : act1 ? ot1 : ot2;
wire [4:0] o_y  = act0 ? yl0[4:0] : act1 ? yl1[4:0] : yl2[4:0];
wire [10:0] o_a = {o_t[2:0], o_n[3:1], o_y ^ {5{o_t[3]}}};
wire [7:0] o5_q, o6_q;
dpram #(11) o5_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'h8), .a_dout(), .b_addr(o_a), .b_dout(o5_q));
dpram #(11) o6_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'h9), .a_dout(), .b_addr(o_a), .b_dout(o6_q));
// the pixel latch takes the ROMs' data when the second counter bit falls
reg       o_qa_old, oact_old;
reg [7:0] o5_l, o6_l;
always @(posedge clk) begin
	o_qa_old <= o_n[0]; oact_old <= oact;
	if (o_qa_old & ~o_n[0]) begin
		o5_l <= oact_old ? o5_q : 8'hFF;
		o6_l <= oact_old ? o6_q : 8'hFF;
	end
end
wire [1:0] o_s = ~{o_n[0], ~o_ck};
wire [3:0] o_p = oact ? {o5_l[{1'b0, o_s}], o5_l[{1'b1, o_s}], o6_l[{1'b0, o_s}], o6_l[{1'b1, o_s}]} : 4'hF;

//////////////////////////// player

reg  [7:0] pn;
wire       pwin = &pn[7:6] & pl_t[5];
wire       prom_on = pwin & &ylp[7:5];
wire [3:0] r8_r;
dpram #(8,4) r8_rom(.clk(clk), .a_addr(dl_addr[7:0]), .a_din(dl_data[3:0]), .a_we(dl_wr && dl_addr[14:8] == 7'h68), .a_dout(), .b_addr({anim, pl_t[3:0], pn[5:4]}), .b_dout(r8_r));
wire [3:0] r8_q = pwin ? r8_r : 4'hF;
wire       p_inv = ~(~(pn[4] & &r8_q[3:1]) & (|r8_q[3:2] | pl_t[4]));
wire [10:0] p_a = {r8_q[3], pn[3:2] ^ {2{p_inv}}, r8_q[2:0], ylp[4:0]};
wire [7:0] p11_q, p12_q;
dpram #(11) p11_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'hA), .a_dout(), .b_addr(p_a), .b_dout(p11_q));
dpram #(11) p12_rom(.clk(clk), .a_addr(dl_addr[10:0]), .a_din(dl_data), .a_we(dl_wr && dl_addr[14:11] == 4'hB), .a_dout(), .b_addr(p_a), .b_dout(p12_q));
reg  [7:0] p11_l, p12_l;
reg        inv_l;
always @(posedge clk) if (ce2) begin
	pn <= h_ld ? pl_x : pn + 1'd1;
	if (pn[1:0] == 3) begin
		p11_l <= prom_on ? p11_q : 8'hFF;
		p12_l <= prom_on ? p12_q : 8'hFF;
		inv_l <= p_inv;
	end
end
wire [1:0] p_s = ~(pn[1:0] ^ {2{inv_l}});

//////////////////////////// text: 40 characters of 14 dots from dot 7 on

wire [10:0] tx = {1'b0, hc} - 11'd7;                          // position in the text line
reg   [3:0] td;                                               // dot in the character, 0-13
reg   [5:0] tc;                                               // character whose data is being fetched
reg         t_on;
reg   [6:0] t_sh;
reg   [3:0] t_col;
wire  [7:0] txt_q, chr_q;
wire  [3:0] r10_q;
reg   [9:0] row_a;                                            // address of the row's first character
reg   [3:0] row_l;                                            // line in the character
reg   [7:0] ln_d; reg [4:0] row_c; reg [3:0] mod_l;
// row and line by counting tens after the line number changes
always @(posedge clk) begin
	if (ce && hc == 568) begin ln_d <= ln; row_a <= 0; end
	else if (ln_d >= 10) begin ln_d <= ln_d - 8'd10; row_a <= row_a + 10'd40; end
	row_l <= ln_d[3:0];
end
dpram #(10) txt_ram(.clk(clk), .a_addr({p2_o[1:0], io_a}), .a_din(io_do), .a_we(txt_we), .a_dout(), .b_addr(row_a + tc), .b_dout(txt_q));
dpram #(12) chr_rom(.clk(clk), .a_addr({~dl_addr[11], dl_addr[10:0]}), .a_din(dl_data), .a_we(dl_wr && (dl_addr[14:11] == 4'h3 || dl_addr[14:11] == 4'h4)), .a_dout(),
	.b_addr({txt_q, row_l[0], row_l[1], row_l[2], row_l[3]}), .b_dout(chr_q));
dpram #(8,4) r10_rom(.clk(clk), .a_addr(dl_addr[7:0]), .a_din(dl_data[3:0]), .a_we(dl_wr && dl_addr[14:8] == 7'h6A), .a_dout(), .b_addr(txt_q), .b_dout(r10_q));
always @(posedge clk) if (ce) begin
	if (hc == 6) begin td <= 0; tc <= 1; t_on <= 1; t_sh <= chr_q[6:0]; t_col <= r10_q; end
	else if (t_on) begin
		td <= td + 1'd1;
		if (td[0]) t_sh <= {t_sh[5:0], 1'b1};
		if (td == 13) begin
			td <= 0; tc <= tc + 1'd1;
			if (tc == 40) begin t_on <= 0; tc <= 0; end
			else begin t_sh <= chr_q[6:0]; t_col <= r10_q; end
		end
	end
	else tc <= 0;
end
wire t_pix = t_on ? t_sh[6] : 1'b1;                           // 0 = letter
wire t_c0  = t_on ? t_col[0] : 1'b1;                          // 0 = the player is hidden behind this character

//////////////////////////// priority and mixer, everything active low

wire [3:0] pl_p = t_c0 ? {p12_l[{1'b0, p_s}], p12_l[{1'b1, p_s}], p11_l[{1'b0, p_s}], p11_l[{1'b1, p_s}]} : 4'hF;   // {x, B, V, R}
wire       pl_op = ~&pl_p;
wire [3:0] ob_p = pl_op ? 4'hF : o_p;
wire       ob_op = ~&ob_p;
wire [1:0] bg_p = (t_c0 & t_pix) ? {bg_l[{1'b1, ~bx[1:0]}], bg_l[{1'b0, ~bx[1:0]}]} : 2'b11;
dpram #(8,4) r9_rom(.clk(clk), .a_addr(dl_addr[7:0]), .a_din(dl_data[3:0]), .a_we(dl_wr && dl_addr[14:8] == 7'h69), .a_dout(), .b_addr({bxh[6], pal_l, bg_p}), .b_dout(bgp_q));
wire [3:0] mx = ob_op ? ob_p : pl_op ? 4'hF : bgp_q;          // {normal, B, V, R}
wire [2:0] tx_p = (t_pix | pl_op) ? 3'b111 : t_col[3:1];      // {R, V, B}
wire       tx_o = ~(&t_col[3:1] & ~t_pix & ~pl_op);

wire m_ar = (mx[0] | mx[3]) & (pl_p[0] | pl_p[3]) & tx_o;
wire m_r  = (mx[0] | ~mx[3]) & pl_p[0] & tx_p[2];
wire m_v  = (mx[1] | ~mx[3]) & pl_p[1] & tx_p[1];
wire m_b  = (mx[2] | ~mx[3]) & pl_p[2] & tx_p[0];
wire m_ma = ~(mx[1] | mx[3]);
wire m_gr = ~(mx[2] | mx[3]);

// visible: outside both blankings
reg  [5:0] pix;
always @(posedge clk) if (ce) pix <= ln_ok ? {m_r, m_v, m_b, m_ar, m_ma, m_gr} : 6'b111100;

//////////////////////////// one line of memory: turns the picture for Flip Screen
// dots 670-699 and 0-565 are visible: 596 of them, one line later on the output

localparam [9:0] W = 596;
reg  [9:0] wx = 0;                                            // 0-595 in the visible part
reg        wv = 0;
reg        pg = 0;
always @(posedge clk) if (ce) begin
	if (hc == 670) begin wx <= 0; wv <= 1; pg <= ~pg; end      // pix holds dot 670 while hc is 671
	else if (wx == W - 1'd1) wv <= 0;
	if (hc != 670 && wv) wx <= wx + 1'd1;
end
wire [5:0] lb_q;
dpram #(11,6) linebuf(.clk(clk), .a_addr({pg, flip ? W - 1'd1 - wx : wx}), .a_din(pix), .a_we(ce & wv), .a_dout(), .b_addr({~pg, rx}), .b_dout(lb_q));

// New settings are taken over at one point, between two horizontal syncs and long before the vertical one, so that no pulse
// is cut or doubled and no line is half long, half short.
reg  [3:0] hp = 0, vp = 0;
reg  [1:0] md = 0;
always @(posedge clk) if (ce && hc == 660 && vc == 100) begin hp <= hpos; vp <= vpos; md <= shorter == 3 ? 2'd2 : shorter; end

// Shorter Picture (added), for tubes that hide the ends of a line: the 596 dots take 3 or 4 clocks each instead of 4 and stand
// in the middle of their old place. They fill 559 or 522 places of a dot, so they begin and end together with one.
// Syncs and line length stay as they are.
reg  [9:0] rx = 0;                                            // dot that is read
reg        rv = 0;
reg  [1:0] rdiv = 0;
wire       three = md[1] ? rx[0] & rx != 297 & rx != 595 : rx[1:0] == 3 & rx != 595;
wire       rlast = rdiv == (three ? 2'd2 : 2'd3);
wire       tick  = rv && md != 0 ? rlast : ce;
wire       rgo   = ce && hc == (md == 0 ? 10'd670 : md[1] ? 10'd7 : 10'd688);
always @(posedge clk) begin
	rdiv <= rlast ? 2'd0 : rdiv + 1'd1;
	if (tick && rv) begin
		if (rx == W - 1'd1) rv <= 0; else rx <= rx + 1'd1;
	end
	if (rgo) begin rv <= 1; rx <= 0; rdiv <= 0; end
end

reg  [5:0] out;
reg        hb = 1, vb = 1, hs = 0, vs = 0;
wire [9:0] hs_on = 10'd17 - {{5{hp[3]}}, hp, 1'b0};           // front porch in dots, 1 to 33
wire [9:0] hbc = hc >= 568 ? hc - 10'd568 : 10'd200;          // dots since the picture ended
wire [8:0] vs_on = (lines312 ? 9'd271 : 9'd253) - {{5{vp[3]}}, vp};
always @(posedge clk) begin
	if (tick) begin out <= lb_q; hb <= ~rv; end
	if (ce) begin
		if (hc == 670) vb <= vc >= 240;         // the line buffer is one line behind
		if (hbc == hs_on) begin
			hs <= 1;
			vs <= vc >= vs_on && vc < vs_on + 3;
		end
		if (hbc == hs_on + 10'd50) hs <= 0;
	end
end
assign ce_pix = tick;
assign hblank = hb;
assign vblank = vb;
assign hsync  = hs;
assign vsync  = vs;

//////////////////////////// the resistors of the video output

reg [23:0] col;
always @(posedge clk) begin
`include "vega_colors.vh"
end
assign rgb = col;

`ifdef SIM
assign dbg_p2 = p2_o; assign dbg_a = io_a; assign dbg_do = io_wr ? io_do : io_di;
assign dbg_rd = io_rd; assign dbg_wr = io_wr; assign dbg_pc = pc; assign dbg_frz = frz;
assign dbg_hc = hc; assign dbg_vc = vc; assign dbg_pix = pix; assign dbg_vis = ln_ok;
`endif

endmodule
