// the board with its memory controller and a model of the memory chip: four banks, real latency, checks tRCD, tRAS, tRP, tRC, tRRD
module simtop #(parameter SOUND = 1)
(
	input clk, init, reset, pause, fastload,
	input wr_req, input [22:0] wr_a, input [7:0] wr_d, output wr_busy, output sd_ready,
	input [7:0] in1, in2, sys, sys2, input scr_sel, flip, input [3:0] h_adj, v_adj, input [1:0] snd_sel,
	input [31:0] rlat, joy0, joy1, output paused, output frame,
	input nv_wr, input [8:0] nv_a, input [7:0] nv_d, output [7:0] nv_q, output nv_changed,
	output ce_pix, output [7:0] r, g, b, output hblank, vblank, hsync, vsync, output signed [15:0] audio_l, audio_r,
	output [1:0] dbg_as, dbg_rw, output [23:0] dbg_a0, dbg_a1, output [15:0] dbg_d0, dbg_d1, output [1:0] dbg_be0, dbg_be1,
	output dbg_run, output [8:0] dbg_count, dbg_h, output [3:0] dbg_sub, output dbg_v25_start, output [19:0] dbg_v25_pc, output dbg_odd,
	output dbg_ywr, output [2:0] dbg_ya, output [7:0] dbg_yd, output dbg_p2wr, output [7:0] dbg_p2, output [15:0] dbg_late, output dbg_rst,
	output reg [31:0] errors, output reg [31:0] waits0, waits1, acc0, acc1
);
wire main_req, main_ok, sub_req, sub_ok, oki_req, oki_ok, refresh; wire [17:0] main_a, sub_a; wire [15:0] main_q, sub_q; wire [17:3] oki_a; wire [63:0] oki_q;
wire [1:0] gfx_req, gfx_ack, gfx_we; wire [19:0] gfx_a0, gfx_a1; wire [31:0] gfx_q;
// the pads, beside the lines that the scripts set directly
wire [7:0] c1, c2, cs1, cs2;
controls controls(.clk(clk), .reset(reset), .joy0(joy0), .joy1(joy1), .test_menu(1'b0), .frame(frame), .in1(c1), .in2(c2), .sys(cs1), .sys2(cs2), .paused(paused));
board #(SOUND) board(.*, .pause(pause | paused), .in1(in1 | c1), .in2(in2 | c2), .sys(sys | cs1), .sys2(sys2 | cs2), .trom_we(wr_req && wr_a >= 23'h540000), .trom_wa(wr_a[14:0]), .trom_wd(wr_d));
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire ql, qh, cs, ras, cas, we, cke; wire wb; assign wr_busy = wb;
sdram s(.*, .ready(sd_ready), .wr_req(wr_req && wr_a < 23'h540000 && !fastload), .wr_busy(wb), .SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(ql), .SDRAM_DQMH(qh),
	.SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE(cke));
reg [15:0] m[0:8388607] /*verilator public_flat_rw*/;   // {bank, row 11:0, column}
reg [12:0] row[0:3]; reg [3:0] open; integer t, tact[0:3], tpre[0:3], tref, tlast;
reg [15:0] p1, p2; reg o1, o2;
initial begin open = 0; errors = 0; t = 0; tref = -20; tlast = -20; waits0 = 0; waits1 = 0; acc0 = 0; acc1 = 0; for (int i = 0; i < 4; i++) begin tact[i] = -20; tpre[i] = -20; end end
wire [22:0] ad = {ba, row[ba][11:0], a[8:0]};
// the data comes 6 ns after the second clock edge and the ways on the board take some more: the controller takes it at the third edge of its clock
reg [15:0] p3; reg o3;
assign dq = o3 ? p3 : 16'hZZZZ;
always @(negedge clk) begin                 // the chip has the inverted clock
	t <= t + 1; o1 <= 0; o2 <= o1; p2 <= p1; o3 <= o2; p3 <= p2;
	// differences without a sign: a bank can stand still for longer than 2^31 clocks
	case ({ras, cas, we})
		3'b011: begin if (open[ba] || $unsigned(t - tpre[ba]) < 2 || $unsigned(t - tact[ba]) < 5 || $unsigned(t - tref) < 5 || $unsigned(t - tlast) < 2) errors <= errors + 1; open[ba] <= 1; row[ba] <= a; tact[ba] <= t; tlast <= t; end
		3'b101: begin if (!open[ba] || $unsigned(t - tact[ba]) < 2 || a[12:11] != 0) errors <= errors + 1; o1 <= 1; p1 <= m[ad]; if (a[10]) begin open[ba] <= 0; tpre[ba] <= t + 1; if ($unsigned(t + 1 - tact[ba]) < 4) errors <= errors + 1; end end
		3'b100: begin if (!open[ba] || $unsigned(t - tact[ba]) < 2 || {a[12], a[11]} != {qh, ql}) errors <= errors + 1;
			if (!ql) m[ad][7:0] <= dq[7:0]; if (!qh) m[ad][15:8] <= dq[15:8];
			if (a[10]) begin open[ba] <= 0; tpre[ba] <= t + 3; end end
		3'b010: open <= 0;
		3'b001: begin if (open != 0 || $unsigned(t - tref) < 5) errors <= errors + 1; for (int i = 0; i < 4; i++) if ($unsigned(t - tpre[i]) < 2) errors <= errors + 1; tref <= t; end
		default: ;
	endcase
end
// clocks that the processors waited, and their accesses
reg [1:0] first;
always @(posedge clk) if (board.phi2) begin
	first <= board.as;
	if (board.as[0] & first[0] & board.dtackn[0]) waits0 <= waits0 + 1;
	if (board.as[1] & first[1] & board.dtackn[1]) waits1 <= waits1 + 1;
end
always @(posedge clk) begin acc0 <= acc0 + dbg_as[0]; acc1 <= acc1 + dbg_as[1]; end

// Tiles that are read for the picture after one of their two words was written and before the other: such a line shows a mixed tile, MAME never does
integer tf[0:8191], tw[0:16383], now = 0; reg [7:0] tl[0:4095];
wire [12:0] pa = board.video.ta; wire [1:0] pwe = {board.vdp1.we, board.vdp0.we};
integer q; initial for (q = 0; q < 16384; q = q + 1) begin tw[q] = -100000; if (q < 8192) tf[q] = -100000; end
always @(posedge clk) begin
	now <= now + 1;
	if (board.video.tst == 4 && board.video.vram_en) begin tf[{board.video.scr, pa[12:1]}] <= now; tl[pa[12:1]] <= board.video.dl; end
	for (int g = 0; g < 2; g++) if (pwe[g]) begin : w
		reg [12:0] a; a = g ? board.vdp1.ra : board.vdp0.ra; tw[{g[0], a}] <= now;
		if (g[0] == board.video.scr && now - tw[{g[0], a ^ 13'd1}] < 5000 && tf[{g[0], a[12:1]}] > tw[{g[0], a ^ 13'd1}]) $display("mixed tile %0d line %0d layer %0d gap %0d", now, tl[a[12:1]], a[12:11], now - tw[{g[0], a ^ 13'd1}]);
	end
end

// What becomes of the writes to the two YM2151: does each data write start the busy time, and is each one taken over by the operator, channel or
// key-on part before the next one clears it?
generate if (SOUND) for (genvar g = 0; g < 2; g = g + 1) begin : yc
	integer nd = 0, nobusy = 0, lost = 0, whilebusy = 0, polls = 0, ntaken = 0, gapmin = 1 << 30, gap = 1 << 30; reg h1 = 0, a1 = 0, chk = 0, act = 0; reg [10:0] need = 0, done = 0; reg [2:0] kn = 0; reg kon = 0, chan = 0, cdone = 0; reg [7:0] r = 0;
	wire h = board.on.s[g].wr_h, a = board.on.s[g].a0_h, hit = board.on.s[g].hit_y; wire b = board.on.s[g].ym.busy, c = board.cen_y1; wire [7:0] d = board.on.s[g].d_h;
	wire [10:0] op = {board.on.s[g].ym.u_mmr.u_reg.up_dt1_op, board.on.s[g].ym.u_mmr.u_reg.up_mul_op, board.on.s[g].ym.u_mmr.u_reg.up_tl_op, board.on.s[g].ym.u_mmr.u_reg.up_ks_op, board.on.s[g].ym.u_mmr.u_reg.up_ar_op,
		board.on.s[g].ym.u_mmr.u_reg.up_amsen_op, board.on.s[g].ym.u_mmr.u_reg.up_d1r_op, board.on.s[g].ym.u_mmr.u_reg.up_dt2_op, board.on.s[g].ym.u_mmr.u_reg.up_d2r_op, board.on.s[g].ym.u_mmr.u_reg.up_d1l_op, board.on.s[g].ym.u_mmr.u_reg.up_rr_op};
	wire kh = board.on.s[g].ym.u_mmr.u_reg.up_keyon && board.on.s[g].ym.u_mmr.op_din[2:0] == board.on.s[g].ym.u_mmr.u_reg.cur_ch;
	reg first = 0;                                       // the write was put on the pins one clock ago
	wire ends = first & (a | chan);                      // this write clears what the one before left waiting
	always @(posedge clk) begin
		first <= hit; gap <= gap + 1;
		if (act & c) begin done <= done | op; if (kh && kn < 4) kn <= kn + 1; cdone <= 1; end
		if (ends && act) begin
			act <= 0;
			if ((need & ~done) != 0 || (kon && kn < 4) || (chan && !cdone)) begin lost <= lost + 1; if (lost < 5) $display("YM2151 number %0d: write to register %02x lost, next one %0d clocks later", g, r, gap); end else ntaken <= ntaken + 1;
		end
		if (first & a) begin
			nd <= nd + 1; if (b) whilebusy <= whilebusy + 1; if (nd != 0 && gap < gapmin) gapmin <= gap; gap <= 1; chk <= 1; r <= board.on.s[g].ym.u_mmr.reg_sel;
			done <= 0; kn <= 0; cdone <= 0; kon <= 0; chan <= 0; need <= 0;
			case (board.on.s[g].ym.u_mmr.reg_sel[7:5])
				0: begin kon <= board.on.s[g].ym.u_mmr.reg_sel == 8; act <= board.on.s[g].ym.u_mmr.reg_sel == 8; end
				1: begin chan <= 1; act <= 1; end
				default: begin act <= 1; need <= board.on.s[g].ym.u_mmr.reg_sel[7:5] == 3 ? 11'h100 : board.on.s[g].ym.u_mmr.reg_sel[7:5] == 2 ? 11'h600 : 11'h0C0 >> (2 * (board.on.s[g].ym.u_mmr.reg_sel[7:5] - 4)); end
			endcase
		end
		h1 <= h; if (chk & h1 & ~h) begin chk <= 0; if (~b) nobusy <= nobusy + 1; end
	end
	final $display("YM2151 number %0d: %0d data writes, %0d did not start the busy time, %0d came while it was busy, %0d taken over, %0d lost, shortest distance %0d clocks", g, nd, nobusy, whilebusy, ntaken, lost, gapmin);
end endgenerate

`ifdef CHK
// every word that the two 68000s take from the SDRAM against the ROM, with the start of all accesses held back at random (rlat=seed)
reg [63:0] rq = 0; reg [6:0] hold = 0; integer words[0:1], bad[0:1]; initial begin words[0] = 0; words[1] = 0; bad[0] = 0; bad[1] = 0; end
always @(posedge clk) if (rlat != 0) begin
	reg [63:0] q; q = rq == 0 ? {rlat, 32'h9E3779B9} : rq; q = q ^ (q << 13); q = q ^ (q >> 7); q = q ^ (q << 17); rq <= q;
	if (hold != 0) hold <= hold - 1; else if (q[29:20] == 0) hold <= q[36:30];
	s.stall <= hold != 0 || q[40];
end
// the last clocks of the second 68000's bus, printed at its first wrong word
reg [99:0] tr[0:511]; reg [8:0] tp = 0; reg [7:0] after = 0; reg told = 0;
always @(posedge clk) begin
	tr[tp] <= {board.sub_a, board.as[1], board.as_o[1], board.rwn[1], board.pend[1], board.sub_ok, board.dtackn[1], board.sub_req, board.cs_srom, board.cdi[1], board.sub_q, ck[1].c, ck[1].v, board.cpu_rst, board.run, s.stall}; tp <= tp + 1;
	if (ck[1].bad_now & ~told) begin told <= 1; after <= 60; end
	if (after != 0) begin after <= after - 1; if (after == 1) for (int i = 0; i < 400; i = i + 1) begin
		reg [99:0] w; w = tr[9'(tp - 400 + i)]; $display("T%0d a=%05x as=%b as_o=%b rw=%b pend=%b ok=%b dtackn=%b req=%b rom=%b cdi=%04x q=%04x n=%0d took=%04x rst=%b run=%b stall=%b", i - 400 + 60, {w[84:67], 1'b0}, w[66], w[65], w[64], w[63], w[62], w[61], w[60], w[59], w[58:43], w[42:27], w[26:19], w[18:3], w[2], w[1], w[0]); end end
end
generate for (genvar g = 0; g < 2; g = g + 1) begin : ck
	reg bad_now = 0, dt = 1;
	reg got = 0; reg [15:0] val, rom; reg [7:0] cc = 0; reg [17:0] adr, a1; reg r1 = 0;   // a1, r1: as they were when the word was taken
	wire [15:0] v = board.c[g].cpu.excUnit.dataIo.chkv; wire [7:0] c = board.c[g].cpu.excUnit.dataIo.chkc; wire a = board.c[g].cpu.excUnit.dataIo.chka;
	always @(posedge clk) begin
		cc <= c; dt <= board.dtackn[g]; a1 <= g ? board.sub_a : board.main_a; r1 <= board.as[g] & (g ? board.cs_srom : board.cs_rom) & board.rwn[g];
		if (c != cc) begin val <= v; adr <= a1; got <= r1 & ~dt; end   // dt: no answer yet, so the access was broken off (the first 68000 stops the second one by its reset line) and the word is not used
		if (got & ~a) begin
			got <= 0; words[g] <= words[g] + 1;
			rom = m[{g ? 2'd3 : 2'd0, 3'd0, adr}];
			bad_now <= val != rom; if (val != rom) begin bad[g] <= bad[g] + 1; if (bad[g] < 10) $display("68000 number %0d wrong word at %05x: %04x, ROM %04x", g, {adr, 1'b0}, val, rom); end
		end
	end
end endgenerate
final $display("words taken from the ROM: %0d and %0d, wrong: %0d and %0d", words[0], words[1], bad[0], bad[1]);
`endif
endmodule
