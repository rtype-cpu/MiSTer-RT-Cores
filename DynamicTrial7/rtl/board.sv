//============================================================================
//  Dynamic Trial 7 (Toaplan, 1993, prototype): the board
//
//  clk is 81 MHz: two 68000 at 16 MHz, V25 at 16 MHz, pixels 6.75 MHz,
//  2 YM2151 at 3.375 MHz, 2 OKI M6295 at 1.125 MHz.
//
//  Everything that belongs to the game stands still when "run" is low. The
//  picture goes on. Reset ends and a pause starts and ends at one point of the
//  raster, so the processors always begin in the same phase.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter SOUND = 1)
(
	input             clk,
	input             reset,
	input             pause,
	output reg        frame,         // one clock in each picture while the game runs

	input             trom_we,       // text ROM, loading
	input      [14:0] trom_wa,
	input       [7:0] trom_wd,

	output            main_req,
	output     [17:0] main_a,
	input      [15:0] main_q,
	input             main_ok,
	output            sub_req,
	output     [17:0] sub_a,
	input      [15:0] sub_q,
	input             sub_ok,
	output            oki_req,
	output     [17:3] oki_a,
	input      [63:0] oki_q,
	input             oki_ok,
	output      [1:0] gfx_req,
	output     [19:0] gfx_a0, gfx_a1,
	input       [1:0] gfx_ack, gfx_we,
	input      [31:0] gfx_q,
	output            refresh,

	input       [7:0] in1, in2, sys, sys2,   // active high
	input             scr_sel, flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] snd_sel,       // 0 shown player, 1 both mixed, 2 player 1 left and player 2 right

	input             nv_wr,         // settings memory
	input       [8:0] nv_a,
	input       [7:0] nv_d,
	output      [7:0] nv_q,
	output            nv_changed,

	output            ce_pix,
	output      [7:0] r, g, b,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio_l, audio_r
`ifdef SIMLOG
	, output reg [1:0] dbg_as, dbg_rw, output reg [23:0] dbg_a0, dbg_a1, output reg [15:0] dbg_d0, dbg_d1, output reg [1:0] dbg_be0, dbg_be1,
	output dbg_run, output [8:0] dbg_count, dbg_h, output [3:0] dbg_sub, output dbg_v25_start, output [19:0] dbg_v25_pc, output dbg_odd,
	output dbg_ywr, output [2:0] dbg_ya, output [7:0] dbg_yd, output dbg_p2wr, output [7:0] dbg_p2, output [15:0] dbg_late, output dbg_rst
`endif
);

// ------------------------------------------------------------------ raster, reset, pause
wire [8:0] h, count;
wire [3:0] sub;
wire       point = count == 9'd248 && h == 9'd200 && sub == 4'd0;    // nothing is drawn or copied here
reg        rst = 1, run = 1;
always @(posedge clk) begin
	frame <= point & run & ~rst;
	if (point) begin rst <= 0; run <= ~pause; end
	if (reset) begin rst <= 1; run <= 1; end
end

// ------------------------------------------------------------------ clocks
reg [6:0] acc;                          // 16 MHz in halves: 32 of 81
reg       ph;
reg [6:0] vacc;
reg [6:0] odiv;
reg [5:0] ydiv;
wire      half = run && acc >= 7'd49;   // 81 - 32
wire      phi1 = half & ~ph, phi2 = half & ph;
wire      ce16 = run && vacc >= 7'd65;
wire      cen_y  = run && (ydiv == 6'd0 || ydiv == 6'd24);
wire      cen_y1 = run && ydiv == 6'd0;
wire      cen_o  = run && odiv == 7'd0;
always @(posedge clk) begin
	if (run) begin
		acc  <= half ? acc - 7'd49 : acc + 7'd32; if (half) ph <= ~ph;
		vacc <= ce16 ? vacc - 7'd65 : vacc + 7'd16;
		ydiv <= ydiv == 6'd47 ? 6'd0 : ydiv + 1'd1;
		odiv <= odiv == 7'd71 ? 7'd0 : odiv + 1'd1;
	end
	if (rst) begin acc <= 0; ph <= 0; vacc <= 0; ydiv <= 0; odiv <= 0; end
end

// ------------------------------------------------------------------ 68000 times two
reg  [7:0] rst_cnt = 0;                 // the processors need some clocks of reset
wire       cpu_rst = ~&rst_cnt;
always @(posedge clk) if (rst) rst_cnt <= 0; else if (phi1 & cpu_rst) rst_cnt <= rst_cnt + 1'd1;

wire  [1:0] asn, udsn, ldsn, rwn, fc0, fc1, fc2, orst;
wire [23:1] ea[0:1];
wire [15:0] cdo[0:1];
reg  [15:0] cdi[0:1];
wire  [1:0] dtackn;
reg         irq;
wire  [1:0] iack = fc0 & fc1 & fc2 & ~asn;
wire  [1:0] as   = ~asn & ~(fc0 & fc1 & fc2);
genvar gi;
generate for (gi = 0; gi < 2; gi = gi + 1) begin : c
`ifdef VERILATOR
// quicker to simulate: the processor's clock comes only when it has something to do
reg         gate;
always_latch if (~clk) gate = phi1 | phi2 | rst;
wire        cclk = clk & gate;
`else
wire        cclk = clk;
`endif
fx68k cpu
(
	.clk(cclk), .HALTn(1'b1), .extReset(cpu_rst | (gi == 1 && ~orst[0])), .pwrUp(rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn[gi]), .ASn(asn[gi]), .LDSn(ldsn[gi]), .UDSn(udsn[gi]), .E(), .VMAn(), .FC0(fc0[gi]), .FC1(fc1[gi]), .FC2(fc2[gi]), .BGn(),
	.oRESETn(orst[gi]), .oHALTEDn(), .DTACKn(dtackn[gi]), .VPAn(~iack[gi]), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(1'b1), .IPL1n(1'b1), .IPL2n(~irq), .iEdb(cdi[gi]), .oEdb(cdo[gi]), .eab(ea[gi])
);
end endgenerate

wire  [1:0] ds = as & ~(udsn & ldsn);
reg   [1:0] as_o, ds_o, wr_done;
always @(posedge clk) if (run) begin as_o <= as; ds_o <= ds; end
wire  [1:0] wr = ds & ~rwn & ~wr_done & {2{run}};       // one clock in each access
always @(posedge clk) if (run) wr_done <= ds & (wr_done | wr);
wire  [1:0] be0 = {~udsn[0], ~ldsn[0]}, be1 = {~udsn[1], ~ldsn[1]};

wire  [4:0] m = ea[0][23:19];
wire cs_rom  = m == 5'h00;                              // 000000
wire cs_ram  = ea[0][23:16] == 8'h10;
wire cs_pal0 = ea[0][23:12] == 12'h200;
wire cs_pal1 = ea[0][23:12] == 12'h280;
wire cs_ctl  = ea[0][23:1] == 23'h180000;
wire cs_cnt  = ea[0][23:1] == 23'h1C0000;
wire cs_vdp0 = ea[0][23:4] == 20'h40000;
wire cs_vdp1 = ea[0][23:4] == 20'h48000;
wire cs_shr0 = ea[0][23:16] == 8'h50;
wire cs_snd  = ea[0][23:16] == 8'h61;
wire cs_srom = ea[1][23:20] == 4'h0;
wire cs_shr1 = ea[1][23:16] == 8'h50;

assign main_req = as[0] & ~as_o[0] & cs_rom & run;
assign sub_req  = as[1] & ~as_o[1] & cs_srom & run;
assign main_a = ea[0][18:1];
assign sub_a  = ea[1][18:1];

// ------------------------------------------------------------------ memory of the 68000s
wire [15:0] ram_q, shr_q, sv_q, pal0_q, pal1_q, pv0_q, pv1_q, vdp0_q, vdp1_q;
wram2 #(15) ram(.clk(clk), .a_addr(ea[0][15:1]), .a_din(cdo[0]), .a_we({2{wr[0] & cs_ram}} & be0), .a_dout(ram_q), .b_addr(15'd0), .b_en(1'b0), .b_dout());

// memory of both: they take turns at one port, a write waits for its turn, the picture has the other port
reg         turn;                                       // whose address is there
reg   [1:0] sreq, sdone;                                // access waits, access done
wire  [1:0] scs = {as[1] & cs_shr1, as[0] & cs_shr0};
wire [15:1] shr_a = turn ? ea[1][15:1] : ea[0][15:1];
wire  [1:0] shr_we = turn ? {2{ds[1] & cs_shr1 & ~rwn[1] & ~sdone[1] & run}} & be1 : {2{ds[0] & cs_shr0 & ~rwn[0] & ~sdone[0] & run}} & be0;
reg         turn1;                                      // whose data comes out
reg  [15:0] shr_r[0:1];
always @(posedge clk) begin
	turn <= ~turn; turn1 <= turn;
	shr_r[turn1] <= shr_q;
	if (run) for (int i = 0; i < 2; i++) begin
		if (~ds[i]) sdone[i] <= 0; else if (turn == i[0]) sdone[i] <= 1;
	end
	if (rst) turn <= 0;
end
wire [14:0] sv_a;
wram2 #(15) shr(.clk(clk), .a_addr(shr_a), .a_din(turn ? cdo[1] : cdo[0]), .a_we(shr_we), .a_dout(shr_q), .b_addr(sv_a), .b_en(~|shr_we), .b_dout(sv_q));

wire [10:0] pv_a;
wram2 #(11) pal0(.clk(clk), .a_addr(ea[0][11:1]), .a_din(cdo[0]), .a_we({2{wr[0] & cs_pal0}} & be0), .a_dout(pal0_q), .b_addr(pv_a), .b_en(~(wr[0] & cs_pal0)), .b_dout(pv0_q));
wram2 #(11) pal1(.clk(clk), .a_addr(ea[0][11:1]), .a_din(cdo[0]), .a_we({2{wr[0] & cs_pal1}} & be0), .a_dout(pal1_q), .b_addr(pv_a), .b_en(~(wr[0] & cs_pal1)), .b_dout(pv1_q));

// ------------------------------------------------------------------ video chips
wire [12:0]  vv_a;
wire  [1:0]  vv_en, iclr;
wire [15:0]  vv_q0, vv_q1;
wire [135:0] regs0, regs1;
wire         rd_end = run & ds_o[0] & ~ds[0] & rwn_o;
reg          rwn_o;
reg   [1:0]  va_o;
reg          v0_o, v1_o;
always @(posedge clk) if (run && ds[0]) begin rwn_o <= rwn[0]; va_o <= ea[0][3:2]; v0_o <= cs_vdp0; v1_o <= cs_vdp1; end
wire         status = count >= 9'd245;
vdp_mem vdp0(.clk(clk), .reset(cpu_rst), .sel(rd_end ? v0_o : cs_vdp0), .wr(wr[0]), .rd_end(rd_end), .a(rd_end ? va_o : ea[0][3:2]), .be(be0), .din(cdo[0]), .line_status(status), .dout(vdp0_q),
	.v_a(vv_a), .v_en(vv_en[0]), .v_rd(&vv_en), .v_q(vv_q0), .regs(regs0), .irq_clr(iclr[0]));
vdp_mem vdp1(.clk(clk), .reset(cpu_rst), .sel(rd_end ? v1_o : cs_vdp1), .wr(wr[0]), .rd_end(rd_end), .a(rd_end ? va_o : ea[0][3:2]), .be(be0), .din(cdo[0]), .line_status(status), .dout(vdp1_q),
	.v_a(vv_a), .v_en(vv_en[1]), .v_rd(&vv_en), .v_q(vv_q1), .regs(regs1), .irq_clr(iclr[1]));

wire hs_n = ~(h > 9'd325 && h < 9'd380), vs_n = ~(count >= 9'd247 && count <= 9'd260);
reg [15:0] cnt_q;
always @(posedge clk) cnt_q <= {hs_n, vs_n, 5'h1F, hs_n & vs_n, count[8] ? 8'hFF : count[7:0]};

always @(posedge clk) begin
	if (run) begin
		if (iclr[0]) irq <= 0;
		if (count == 9'd245 && h == 0 && sub == 0) irq <= 1;
	end
	if (cpu_rst) irq <= 0;
end

wire [14:0] trom_a;
wire  [7:0] trom_q;
ram1 #(15, 8) trom(.clk(clk), .addr(trom_we ? trom_wa : trom_a), .din(trom_wd), .we(trom_we), .dout(trom_q));

video video
(
	.clk(clk), .scr_sel(scr_sel), .flip_sel(flip), .h_adj(h_adj), .v_adj(v_adj), .h(h), .count(count), .sub(sub), .refresh(refresh),
	.regs0(regs0), .regs1(regs1), .vram_a(vv_a), .vram_en(&vv_en), .vram_q0(vv_q0), .vram_q1(vv_q1),
	.shr_a(sv_a), .shr_q(sv_q), .trom_a(trom_a), .trom_q(trom_q), .pal_a(pv_a), .pal_q0(pv0_q), .pal_q1(pv1_q),
	.gfx_req(gfx_req), .gfx_a0(gfx_a0), .gfx_a1(gfx_a1), .gfx_ack(gfx_ack), .gfx_we(gfx_we), .gfx_q(gfx_q),
	.ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
`ifdef VERILATOR
	, .late(late)
`endif
);
`ifdef VERILATOR
wire [15:0] late;
`endif

// ------------------------------------------------------------------ memory of main processor and V25: one port, the 68000 first
wire        x_req, x_wr;
wire [19:0] xa;
wire  [7:0] xd;
reg   [7:0] xq;
reg         x_ack;
wire        k_as = as[0] & cs_snd;
reg         k_as1, x_sel, x_dly;
wire  [7:0] snd_q;
reg   [7:0] snd_r;
wire        x_ram = ~(xa[19:16] == 4'h5);                // the rest is this memory: 0, 4, 6, 7, F
wire        x_go  = x_req & x_ram & ~k_as & ~x_sel & ~x_dly & ~x_ack & run;
ram1 #(15, 8) snd(.clk(clk), .addr(k_as ? ea[0][15:1] : xa[14:0]), .din(k_as ? cdo[0][7:0] : xd), .we(k_as ? wr[0] & be0[0] : x_go & x_wr), .dout(snd_q));
always @(posedge clk) begin
	k_as1 <= k_as; if (k_as1) snd_r <= snd_q;
end

// ------------------------------------------------------------------ V25
reg         snd_run;
always @(posedge clk) begin
	if (wr[0] & cs_ctl & be0[1]) snd_run <= cdo[0][15];
	if (cpu_rst) snd_run <= 0;
end
wire  [7:0] p0_o, p1_o, p2_o, p2_i;
wire        p2_wr, ee_do;
wire  [7:0] y0_q, y1_q, o0_q, o1_q;
`ifdef VERILATOR
// the same for this one: between two instructions only its timers count
reg         vgate;
wire        vrest = v25.st == 2 && v25.debt > 0 && ~v25.qrun && v25.mst == 0 && irq == v25.p0_old && {v25.irq, v25.q_lvl, v25.q_src, v25.q_vec} == {v25.i_any, v25.i_lvl, v25.i_src, v25.i_vec} && ~v25.dbg_start && ~v25.odd;
always_latch if (~clk) vgate = run & (~vrest | ce16) | cpu_rst | ~snd_run;
wire        vclk = clk & vgate;
`else
wire        vclk = clk;
`endif
v25 v25
(
	.clk(vclk), .run(run), .reset(cpu_rst | ~snd_run), .ce16(ce16), .x_req(x_req), .x_wr(x_wr), .x_a(xa), .x_d(xd), .x_q(xq), .x_ack(x_ack),
	.intp0(irq), .pt_in(p0_o == 0 ? 8'h0F : 8'h00), .p1_in({ee_do, p1_o[6:4], 4'h0}), .p2_in(p2_i), .p0_out(p0_o), .p1_out(p1_o), .p2_out(p2_o), .p2_wr(p2_wr),
`ifdef SIMLOG
	.dbg_start(dbg_v25_start), .dbg_pc(dbg_v25_pc), .odd(dbg_odd)
`else
	.dbg_start(), .dbg_pc(), .odd()
`endif
);

// 58000 chips: 0, 1 YM2151, 2 M6295, 4, 5 second YM2151, 6 second M6295, 8, A inputs that nobody knows
reg         io_wr;
always @(posedge clk) if (run) begin
	x_ack <= 0; x_sel <= 0; x_dly <= 0; io_wr <= 0;
	if (x_req & ~x_ack & ~x_sel & ~x_dly) begin
		if (x_ram) x_sel <= ~k_as; else begin x_sel <= 1; io_wr <= x_wr; end
	end
	if (x_sel) begin x_dly <= 1; end
	if (x_dly) begin
		x_ack <= 1;
	end
	if (x_sel) xq <= x_ram ? snd_q : xa[3:1] == 0 ? y0_q : xa[3:0] == 2 ? o0_q : xa[3:1] == 2 ? y1_q : xa[3:0] == 6 ? o1_q : 8'h00;
end

// inputs through two shift registers of 24 bits
reg   [7:0] p2_old;
reg  [23:0] ch0, ch1;
always @(posedge clk) begin
	if (run & p2_wr) begin
		p2_old <= p2_o;
		if (~p2_old[2] & p2_o[2]) begin
			ch0 <= ~{in2[7], 7'd0, sys,  in1};
			ch1 <= ~{in1[7], 7'd0, sys2, in2};
		end
		else if (~p2_old[3] & p2_o[3]) begin ch0 <= {1'b1, ch0[23:1]}; ch1 <= {1'b1, ch1[23:1]}; end
	end
	if (cpu_rst) begin p2_old <= 0; ch0 <= '1; ch1 <= '1; end
end
assign p2_i = {p2_old[7:2], ch1[0], ch0[0]};

eeprom93c66 eeprom(.clk(clk), .ce(run & sub == 0), .reset(cpu_rst), .cs(p1_o[4]), .sk(p1_o[5]), .di(p1_o[6]), .dout(ee_do),
	.l_wr(nv_wr), .l_a(nv_a), .l_d(nv_d), .l_q(nv_q), .changed(nv_changed));

// ------------------------------------------------------------------ sound: the same chips for each player
wire signed [15:0] yl[0:1], yr[0:1], ok[0:1];
wire         [1:0] okr, okok;
wire        [17:3] oka[0:1];
reg                osel;
generate if (SOUND) begin : on
	for (gi = 0; gi < 2; gi = gi + 1) begin : s
		reg wr_h;                          // a write stays until the chip has seen it: its registers and busy flag work on every second clock only
		reg a0_h; reg [7:0] d_h;
		wire hit_y = io_wr & run & xa[3:1] == {1'b0, gi == 1, 1'b0} , hit_o = io_wr & run & xa[3:0] == (gi == 1 ? 4'd6 : 4'd2);
		always @(posedge clk) begin
			if (hit_y) begin wr_h <= 1; a0_h <= xa[0]; d_h <= xd; end else if (cen_y1) wr_h <= 0;
			if (cpu_rst) wr_h <= 0;
		end
		wire [7:0] dout;
		jt51 ym(.rst(cpu_rst), .clk(clk), .cen(cen_y), .cen_p1(cen_y1), .cs_n(1'b0), .wr_n(~wr_h), .a0(a0_h), .din(d_h), .dout(dout), .ct1(), .ct2(), .irq_n(), .sample(), .left(), .right(), .xleft(yl[gi]), .xright(yr[gi]));
		wire [7:0] oq;
		oki6295 oki(.clk(clk), .reset(cpu_rst), .cen(cen_o), .wr(hit_o), .din(xd), .dout(oq), .rom_req(okr[gi]), .rom_addr(oka[gi]), .rom_q(oki_q), .rom_ok(okok[gi]), .audio(ok[gi]));
	end
	assign y0_q = s[0].dout; assign y1_q = s[1].dout; assign o0_q = s[0].oq; assign o1_q = s[1].oq;
end else begin : off
	assign y0_q = 0; assign y1_q = 0; assign o0_q = 8'hF0; assign o1_q = 8'hF0; assign okr = 0;
	assign yl[0] = 0; assign yl[1] = 0; assign yr[0] = 0; assign yr[1] = 0; assign ok[0] = 0; assign ok[1] = 0; assign oka[0] = 0; assign oka[1] = 0;
end endgenerate
always @(posedge clk) if (~oki_req | oki_ok) osel <= okr[0] ? 1'b0 : okr[1];
assign oki_req = okr[osel];
assign oki_a   = oka[osel];
assign okok    = {oki_ok & osel, oki_ok & ~osel};

function signed [15:0] sat(input signed [18:0] v); sat = v > 19'sd32767 ? 16'sh7FFF : v < -19'sd32768 ? 16'sh8000 : v[15:0]; endfunction
reg signed [18:0] mx[0:1], both;
always @(posedge clk) begin
	for (int i = 0; i < 2; i++) mx[i] <= ($signed({{3{yl[i][15]}}, yl[i]}) + $signed({{3{yr[i][15]}}, yr[i]}) + $signed({{3{ok[i][15]}}, ok[i]})) >>> 1;
	both <= (mx[0] + mx[1]) >>> 1;
	audio_l <= sat(snd_sel == 1 ? both : snd_sel == 2 ? mx[0] : mx[scr_sel]);
	audio_r <= sat(snd_sel == 1 ? both : snd_sel == 2 ? mx[1] : mx[scr_sel]);
	if (~run) begin audio_l <= 0; audio_r <= 0; end
end

// ------------------------------------------------------------------ answers to the 68000s
reg [1:0] pend;                                          // the ROM has been asked for
always @(posedge clk) if (run) pend <= as & (pend | {sub_req, main_req});
assign dtackn[0] = ~(as[0] & (cs_rom ? pend[0] & main_ok : 1'b1));
assign dtackn[1] = ~(as[1] & (cs_srom ? pend[1] & sub_ok : 1'b1));
always @(posedge clk) begin
	if (as[0]) cdi[0] <=
		cs_rom ? main_q : cs_ram ? ram_q : cs_shr0 ? shr_r[0] : cs_pal0 ? pal0_q : cs_pal1 ? pal1_q :
		cs_cnt ? cnt_q : cs_vdp0 ? vdp0_q : cs_vdp1 ? vdp1_q : cs_snd ? {8'd0, snd_r} : 16'd0;
	if (as[1]) cdi[1] <= cs_srom ? sub_q : cs_shr1 ? shr_r[1] : 16'd0;
end

`ifdef SIMLOG
assign dbg_run = run; assign dbg_count = count; assign dbg_h = h; assign dbg_sub = sub; assign dbg_late = late; assign dbg_rst = cpu_rst;
assign dbg_ywr = io_wr & run; assign dbg_ya = xa[2:0]; assign dbg_yd = xd; assign dbg_p2wr = p2_wr & run; assign dbg_p2 = p2_o;
always @(posedge clk) begin
	dbg_as <= as_o & ~as & {2{run}};
	if (run) begin dbg_a0 <= {ea[0], 1'b0}; dbg_a1 <= {ea[1], 1'b0}; dbg_rw <= rwn; end
	if (ds[0]) begin dbg_d0 <= rwn[0] ? cdi[0] : cdo[0]; dbg_be0 <= be0; end
	if (ds[1]) begin dbg_d1 <= rwn[1] ? cdi[1] : cdo[1]; dbg_be1 <= be1; end
end
`endif
endmodule
