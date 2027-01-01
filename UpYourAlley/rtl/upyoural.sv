//
// Cinemat System main board 81-12170 (Cinematronics / Leland 1985-1988) as used by
// Alley Master and Up Your Alley: two Z80 at 6 MHz, 64 KB picture memory, a background made of
// characters, AY-3-8910, two DACs that are fed from the picture memory, 93C46, battery RAM.
//
// clk is any clock that is fast enough: pix_ce = 7.159 MHz, cpu_ce = 6 MHz.
//
// Alley Master reads its sticks through an ADC0832, because the game's own program clocks one
// bit by bit; MAME does not model it and changes the program.
module upyoural #(parameter GAP = 2)    // clk between two steps of a processor, at least
(
	input             clk,
	input             reset,
	input             pause,
	input             pix_ce, ay_ce, ms_ce,
	input             cpu_ce, cpu_ce2,  // master, slave
	input             as_mame,      // simulation only: MAME's rules where they differ from the board

	// program ROMs, background map
	output     [16:0] m_rom_a,
	output            m_rom_rd,
	input       [7:0] m_rom_q,
	input             m_rom_ok,
	output     [16:0] s_rom_a,
	output            s_rom_rd,
	input       [7:0] s_rom_q,
	input             s_rom_ok,
	output reg [16:0] map_a,
	output reg        map_req,      // one clk
	input       [7:0] map_q,        // before 8 dots are over

	// characters
	input             gfx_we,
	input      [15:0] gfx_wa,       // chip, address
	input       [7:0] gfx_wd,

	// what the board keeps without power: 16 KB, then 128 bytes of the 93C46
	input      [14:0] nv_a,
	input       [7:0] nv_d,
	input             nv_we,
	output      [7:0] nv_q,
	output reg        nv_changed,

	// switches, 1 = pressed
	input       [3:0] button,       // pointer left, pointer right, bowler right, bowler left (P1 of the manual's numbers)
	input             start1, start2, coin1, coin2, service,
	input       [7:0] stick_y, stick_x,

	// picture
	output reg        px_we,
	output reg  [8:0] px_x,
	output reg  [7:0] px_y,
	output reg  [7:0] px_c,         // BBGGGRRR
	output            px_end,       // one clk, picture complete

	output      [9:0] snd_ay,
	output reg  [7:0] snd_dac0, snd_dac1
);

////////////////////   BEAM: 424 x 256   ////////////////////

reg [8:0] h /* verilator public_flat_rw */ = 0;
reg [7:0] v /* verilator public_flat_rw */ = 8'd240;
wire      dot    = pix_ce & ~pause;
wire      vblank /* verilator public_flat_rd */ = &v[7:4];
always @(posedge clk) if (dot) begin
	h <= h == 9'd423 ? 9'd0 : h + 1'd1;
	if (h == 9'd423) v <= v + 1'd1;
end
assign px_end = dot & h == 9'd423 & v == 8'd239;

////////////////////   MASTER   ////////////////////

wire [15:0] ma /* verilator public_flat_rd */, sa /* verilator public_flat_rd */;
wire  [7:0] mo /* verilator public_flat_rd */, so /* verilator public_flat_rd */;
reg   [7:0] mi, si;
wire        m_m1, m_mreq, m_iorq, m_rd, m_wr, s_m1, s_mreq, s_iorq, s_rd, s_wr, s_halt;     // all active low
wire        m_step, s_step;
reg         m_int = 0, m_nmi = 0;
reg   [7:0] mcont = 0;

cpu_step #(GAP) mstep (.clk(clk), .reset(reset), .tick(cpu_ce & ~pause), .hold(m_rom_rd & ~m_rom_ok), .step(m_step));
cpu_step #(GAP) sstep (.clk(clk), .reset(reset), .tick(cpu_ce2 & ~pause), .hold(s_rom_rd & ~s_rom_ok), .step(s_step));

z80 #(0) master
(
	.RESET_n(~reset), .CLK(clk), .CEN(m_step), .WAIT_n(m_wait), .INT_n(~m_int), .NMI_n(~m_nmi),
	.M1_n(m_m1), .MREQ_n(m_mreq), .IORQ_n(m_iorq), .RD_n(m_rd), .WR_n(m_wr), .HALT_n(), .A(ma), .DI(mi), .DO(mo)
);
z80 #(1) slave
(
	.RESET_n(mcont[0] & ~reset), .CLK(clk), .CEN(s_step), .WAIT_n(1'b1), .INT_n(mcont[3]), .NMI_n(mcont[2]),
	.M1_n(s_m1), .MREQ_n(s_mreq), .IORQ_n(s_iorq), .RD_n(s_rd), .WR_n(s_wr), .HALT_n(s_halt), .A(sa), .DI(si), .DO(so)
);

// one clk for every access
reg mw_o = 0, mow_o = 0, mor_o = 0, sw_o = 0, sow_o = 0, sor_o = 0;
wire mw0 = ~m_mreq & ~m_wr, mow0 = ~m_iorq & ~m_wr, mor0 = ~m_iorq & ~m_rd & m_m1;
wire sw0 = ~s_mreq & ~s_wr, sow0 = ~s_iorq & ~s_wr, sor0 = ~s_iorq & ~s_rd & s_m1;
always @(posedge clk) {mw_o, mow_o, mor_o, sw_o, sow_o, sor_o} <= {mw0, mow0, mor0, sw0, sow0, sor0};
wire mw  /* verilator public_flat_rd */ = mw0  & ~mw_o;
wire mow /* verilator public_flat_rd */ = mow0 & ~mow_o;
wire mor /* verilator public_flat_rd */ = mor0 & ~mor_o;
wire sw  /* verilator public_flat_rd */ = sw0  & ~sw_o;
wire sow /* verilator public_flat_rd */ = sow0 & ~sow_o;
wire sor /* verilator public_flat_rd */ = sor0 & ~sor_o;

// port A of the sound chip: DAC switches, ROM bank, map bank, character bank, battery RAM
wire  [7:0] pa;
wire        bat_on = ~pa[5] & ~pa[2];
wire        m_low  = ma[15:13] != 3'd7;
wire        m_bat  = bat_on & (ma[15:13] == 3'd5 | ma[15:13] == 3'd6);
assign      m_rom_a  = {ma[15:13], pa[2], ma[12:0]};
assign      m_rom_rd = ~m_mreq & ~m_rd & m_low & ~m_bat;

reg         s_bank = 0;
assign      s_rom_a  = {sa[15:13], s_bank, sa[12:0]};
assign      s_rom_rd = ~s_mreq & ~s_rd & sa[15:13] != 3'd7;

wire [7:0] mram_q, sram_q, bat_q, pal_mq, bat_nq, ee_nq, ay_q;
dpram #(12) mram (.clk(clk), .a_addr(ma[11:0]), .a_din(mo), .a_we(mw & ma[15:12] == 4'hE), .a_q(mram_q), .b_addr(12'd0), .b_din(8'd0), .b_we(1'b0), .b_q());
dpram #(12) sram (.clk(clk), .a_addr(sa[11:0]), .a_din(so), .a_we(sw & sa[15:12] == 4'hE), .a_q(sram_q), .b_addr(12'd0), .b_din(8'd0), .b_we(1'b0), .b_q());
wire bat_we = mw & m_bat;
dpram #(14) battery (.clk(clk), .a_addr({ma[15:13] == 3'd6, ma[12:0]}), .a_din(mo), .a_we(bat_we), .a_q(bat_q),
	.b_addr(nv_a[13:0]), .b_din(nv_d), .b_we(nv_we & ~nv_a[14]), .b_q(bat_nq));
wire ee_changed;
always @(posedge clk) nv_changed <= ee_changed | (bat_we & bat_q != mo);
assign nv_q = nv_a[14] ? ee_nq : bat_nq;

////////////////////   MASTER PORTS   ////////////////////

wire io_c   = ma[7:5] == 3'b110;                      // C0-DF
wire io_in  = io_c;
wire io_ay  = io_c & (mor0 ? ma[3:0] == 4'd3 : (ma[4:0] == 5'h0A | ma[4:0] == 5'h0B));
wire io_x   = ma[7:2] == 6'b111111;                   // FD-FF: board with the analog inputs
wire io_v   = ma[7:5] == 3'b000;

reg  [15:0] xscroll = 0, yscroll = 0;
reg   [1:0] adc_ch = 0;
always @(posedge clk) begin
	if (mow & io_c) case (ma[4:0])
		5'h09: mcont <= mo;
		5'h0C: xscroll[7:0]  <= mo;
		5'h0D: xscroll[15:8] <= mo;
		5'h0E: yscroll[7:0]  <= mo;
		5'h0F: yscroll[15:8] <= mo;
		default: ;
	endcase
	if (mow & ma[7:0] == 8'hFE) adc_ch <= {|mo[3:1], mo[0]};
	if (reset) begin mcont <= 0; xscroll <= 0; yscroll <= 0; adc_ch <= 0; end
end

// interrupt: line 8 of every 16. NMI: one for every press of a coin switch or Service.
wire coins = coin1 | coin2 | service;
reg  coins_o = 0;
wire at8 = dot & h == 9'd423 & v[3:0] == 4'd7;
always @(posedge clk) begin
	if (~m_iorq & ~m_m1) m_int <= 0;
	if (at8) m_int <= 1;
	coins_o <= coins;
	if (mor & io_c & ma[3:0] == 4'd2) m_nmi <= 0;
	if (as_mame ? (dot & h == 9'd423 & v == 8'd239 & coins) : (coins & ~coins_o)) m_nmi <= 1;
	if (reset) begin m_int <= 0; m_nmi <= 0; end
end

// one more wait state at the sound chip
reg [1:0] wst = 0;
always @(posedge clk) if (m_iorq | ~m_m1) wst <= 0; else if (m_step & wst != 3) wst <= wst + 1'd1;
wire m_wait = ~(io_ay & ~m_iorq & wst == 1 & ~as_mame);

// 93C46
wire ee_do;
eeprom93c46 eeprom (.clk(clk), .ms_ce(ms_ce), .reset(reset), .cs(mcont[6]), .sk(mcont[5]), .di(mcont[4]), .dout(ee_do),
	.l_wr(nv_we & nv_a[14]), .l_a(nv_a[6:0]), .l_d(nv_d), .l_q(ee_nq), .changed(ee_changed));

// Older boards carry an ADC0832 at the address latch of the sound chip: an "address" of 80-BF
// goes to it (D5 clock, D4 data). Alley Master reads the sticks this way.
reg [2:0] adc_l = 0;        // selected, clock, data
always @(posedge clk) begin
	if (mow & io_c & ma[4:0] == 5'h0A) adc_l <= {mo[7:6] == 2'b10, mo[5:4]};
	if (reset) adc_l <= 0;
end
wire adc_do;
adc0832 adc (.clk(clk), .reset(reset), .cs(adc_l[2]), .sk(adc_l[1]), .di(adc_l[0]), .dout(adc_do), .ch0(stick_y), .ch1(stick_x));

// newer: parallel converter at FD-FF
wire [7:0] adc_q = adc_ch[1] ? 8'h00 : adc_ch[0] ? stick_x : stick_y;

// card reader without a card: see BOARD.md
wire [7:0] card_q;
card card (.clk(clk), .reset(reset), .rd(mor & ma[7:0] == 8'hFF), .wr(mow & ma[7:0] == 8'hFF), .d(mo), .q(card_q));

////////////////////   SOUND CHIP   ////////////////////

reg  [7:0] ay_a = 0;
wire       ay_sel = ay_a[7:4] == 0;
wire [7:0] ay_pa;
wire       ay_oe;
always @(posedge clk) begin
	if (mow & io_c & ma[4:0] == 5'h0A) ay_a <= mo;
	if (reset) ay_a <= 0;
end
wire ay_w = mow & io_c & ma[4:0] == 5'h0B & ay_sel;
reg  ay_w1 = 0; reg [7:0] ay_d = 0;
always @(posedge clk) begin ay_w1 <= ay_w; if (ay_w) ay_d <= mo; end
wire [7:0] ch_a, ch_b, ch_c;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(~reset), .clk(clk), .clk_en(ay_ce & ~pause),
	.addr(ay_a[3:0]), .cs_n(1'b0), .wr_n(~ay_w1), .din(ay_d), .sel(1'b1), .dout(ay_q),
	.sound(), .A(ch_a), .B(ch_b), .C(ch_c), .sample(),
	.IOA_in(pa), .IOA_out(ay_pa), .IOA_oe(ay_oe), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
ay_tied tied (.clk(clk), .a(ch_a), .b(ch_b), .c(ch_c), .q(snd_ay));
assign pa = (ay_oe | as_mame) ? ay_pa : 8'hFF;        // the chip pulls its inputs up

////////////////////   MASTER DATA   ////////////////////

wire [7:0] vmq, vsq;
always @(posedge clk) begin
	mi <= 8'hFF;
	if (~m_iorq) begin
		if (io_v) mi <= vmq;
		else if (io_c) case (ma[4:0])
			5'h00: mi <= ~{button[0], button[3], 6'd0};
			5'h01: mi <= {4'hF, ~coin1, ~coin2, ~service, s_halt};
			5'h03, 5'h13: mi <= ay_sel ? ay_q : {7'h7F, adc_do};
			5'h10: mi <= ~{button[1], button[2], 6'd0};
			5'h11: mi <= {4'hF, ~start1, ~start2, ~vblank, ee_do};
			default: ;
		endcase
		else if (ma[7:0] == 8'hFD) mi <= adc_q;
		else if (ma[7:0] == 8'hFE) mi <= 8'h00;
		else if (ma[7:0] == 8'hFF) mi <= card_q;
	end
	else if (m_bat) mi <= bat_q;
	else if (m_low) mi <= m_rom_q;
	else if (ma[15:12] == 4'hE) mi <= mram_q;
	else if (ma[15:10] == 6'b111100 & mcont[1]) mi <= pal_mq;
	else if (ma[15:12] == 4'hF) mi <= 8'h00;

	si <= 8'h00;
	if (~s_iorq) si <= vsq;
	else if (sa[15:13] != 3'd7) si <= s_rom_q;
	else if (~sa[12]) si <= sram_q;
	else if (sa == 16'hF802) si <= v;

	if (sw & sa == 16'hF803) s_bank <= so[0];
	if (reset | (~mcont[0] & ~as_mame)) s_bank <= 0;
end

////////////////////   PICTURE MEMORY   ////////////////////

wire [15:0] pq;             // row, dot pair: even byte, odd byte
wire        m_op = (mor | mow) & io_v;
wire        s_op = (sor | sow) & ~sa[7] & ~sa[5];
wire        m_go, s_go;
wire [14:0] m_va, s_va, c_va;
wire  [3:0] m_vw, s_vw;
wire [15:0] m_vd, s_vd, cq;
vram_port #(0) mport (.clk(clk), .reset(reset), .addr_we(mw & ma[15:1] == 15'h7C00), .addr_hi(ma[0]), .op(m_op), .wr(~m_wr), .fn(ma[4:0]), .d(mo), .q(vmq),
	.take(1'b1), .go(m_go), .a(m_va), .we(m_vw), .wd(m_vd), .rq(cq));
vram_port #(1) sport (.clk(clk), .reset(reset), .addr_we(sw & sa[15:1] == 15'h7C00), .addr_hi(sa[0]), .op(s_op), .wr(~s_wr), .fn(sa[4:0]), .d(so), .q(vsq),
	.take(~m_go), .go(s_go), .a(s_va), .we(s_vw), .wd(s_vd), .rq(cq));
assign c_va = m_go ? m_va : s_va;
wire  [3:0] c_we = m_go ? m_vw : s_go ? s_vw : 4'd0;
wire [15:0] c_wd = m_go ? m_vd : s_vd;
wire [14:0] p_va = {v, h[8:2]};
genvar i;
generate for (i = 0; i < 4; i = i + 1) begin : vram
	dpram #(15, 4) r (.clk(clk), .a_addr(c_va), .a_din(c_wd[i*4 +: 4]), .a_we(c_we[i]), .a_q(cq[i*4 +: 4]),
		.b_addr(p_va), .b_din(4'd0), .b_we(1'b0), .b_q(pq[i*4 +: 4]));
end endgenerate
wire [7:0] pb = h[1] ? pq[15:8] : pq[7:0];            // low half of the word = even address

// The DACs take columns A0 and A1 at the end of every line.
always @(posedge clk) if (dot) begin
	if (h == 9'd320 & (~as_mame | ~pa[0])) snd_dac0 <= pb;
	if (h == 9'd322 & (~as_mame | ~pa[1])) snd_dac1 <= pb;
	if (~as_mame & pa[0]) snd_dac0 <= 0;
	if (~as_mame & pa[1]) snd_dac1 <= 0;
end

////////////////////   BACKGROUND   ////////////////////

localparam [8:0] F0 = 9'd400, F1 = 9'd412;            // first two fetches of the next line
reg   [7:0] col;
reg   [2:0] fine;
reg   [7:0] map_r;
reg   [2:0] cur_c, cur_y;
reg   [7:0] cur0, cur1, cur2;
wire  [7:0] vf = h >= F0 ? v + 1'd1 : v;
wire [10:0] sy = {3'd0, vf} + yscroll[10:0];
wire [23:0] gq;
reg   [2:0] map_w = 0;
wire        active = h < 9'd320;
wire        next = dot & (h == F1 | (active & fine == 3'd7));
wire        fetch0 = dot & h == F0;
wire  [7:0] col_n = fetch0 ? xscroll[10:3] : col + 1'd1;
always @(posedge clk) begin
	map_req <= 0;
	if (fetch0 | next) begin
		col <= col_n; map_req <= 1;
		map_a <= {sy[10:8], pa[3], sy[7:3], col_n};
	end
	if (fetch0) fine <= xscroll[2:0];
	if (dot & active) fine <= fine + 1'd1;
	if (next) begin cur_c <= map_q[7:5]; {cur2, cur1, cur0} <= gq; end
end
wire [13:0] ga = {pa[4], map_a[16:15], map_q, sy[2:0]};
generate for (i = 0; i < 3; i = i + 1) begin : gfx        // chip 0 is the highest colour bit
	dpram #(14) r (.clk(clk), .a_addr(gfx_wa[13:0]), .a_din(gfx_wd), .a_we(gfx_we & gfx_wa[15:14] == i), .a_q(),
		.b_addr(ga), .b_din(8'd0), .b_we(1'b0), .b_q(gq[23 - i*8 -: 8]));
end endgenerate

////////////////////   COLOURS   ////////////////////

reg  [9:0] pen;
reg        d1; reg [8:0] x1; reg [7:0] y1;
wire [7:0] pal_q;
dpram #(10) palette (.clk(clk), .a_addr(ma[9:0]), .a_din(mo), .a_we(mw & ma[15:10] == 6'b111100 & mcont[1]), .a_q(pal_mq),
	.b_addr(pen), .b_din(8'd0), .b_we(1'b0), .b_q(pal_q));
wire snow /* verilator public_flat_rd */ = mcont[1];
always @(posedge clk) begin
	px_we <= 0;
	if (dot) begin
		pen <= {h[0] ? pb[3:0] : pb[7:4], cur_c, cur2[3'd7 - fine], cur1[3'd7 - fine], cur0[3'd7 - fine]};
		d1 <= active & ~vblank; x1 <= h; y1 <= v;
		px_we <= d1; px_x <= x1; px_y <= y1; px_c <= (snow & ~as_mame) ? pal_mq : pal_q;
	end
end

endmodule

// The three outputs of the sound chip are tied together into 1 K. Each volume is a resistance to 5 V
// (from the voltages Matthew Westcott measured, as MAME has them), so the channels do not simply add up.
module ay_tied
(
	input            clk,
	input      [7:0] a, b, c,       // level of each channel alone at 1 K, table 7 of jt49
	output reg [9:0] q
);
function [8:0] us(input [7:0] v);       // conductance in uS, less that of volume 0
	case (v)
		8'd0: us = 0;     8'd3: us = 9'd2;   8'd5: us = 9'd4;   8'd6: us = 9'd5;
		8'd8: us = 9'd7;  8'd11: us = 9'd11; 8'd15: us = 9'd15; 8'd24: us = 9'd25;
		8'd30: us = 9'd32; 8'd49: us = 9'd54; 8'd68: us = 9'd76; 8'd90: us = 9'd104;
		8'd120: us = 9'd145; 8'd153: us = 9'd191; 8'd202: us = 9'd269; default: us = 9'd364;
	endcase
endfunction
reg [10:0] s; reg [9:0] tab[0:2047];
integer i;
initial for (i = 0; i < 2048; i = i + 1) tab[i] = i > 1092 ? 10'd1023 : i * 2141 / (i + 1192);
always @(posedge clk) begin s <= us(a) + us(b) + us(c); q <= tab[s]; end
endmodule

// Steps of a processor; those that had to wait for the memory are made up for.
module cpu_step #(parameter GAP = 2)
(
	input clk, reset, tick, hold,
	output step
);
reg [5:0] owed = 0;
reg [2:0] gap = 0;
assign step = owed != 0 & ~hold & gap == 0;
always @(posedge clk) begin
	owed <= owed + tick - step;
	if (gap != 0) gap <= gap - 1'd1;
	if (step) gap <= GAP[2:0];
	if (reset) begin owed <= 0; gap <= 0; end
end
endmodule

// One processor's way into the picture memory: address counter, latches, functions of the ports 00-1F
module vram_port #(parameter SLAVE = 0)
(
	input             clk, reset,
	input             addr_we, addr_hi,
	input             op, wr,
	input       [4:0] fn,           // bit 4: colour 0 is not written; bit 3: go on by 2
	input       [7:0] d,
	output      [7:0] q,
	input             take,
	output            go,
	output     [14:0] a,
	output reg  [3:0] we,
	output reg [15:0] wd,
	input      [15:0] rq
);
reg [15:0] addr /* verilator public_flat_rd */ = 0;
reg  [7:0] l0 = 0, l1 = 0;
reg        pend = 0, swr = 0; reg [4:0] sf = 0; reg [7:0] sd = 0, q0 = 0;
reg        rd1 = 0, rodd = 0, rbad = 0;
wire       pwr = pend ? swr : wr;
wire [4:0] pf  = pend ? sf  : fn;
wire [7:0] pd  = pend ? sd  : d;
wire       want = op | pend;
assign     go = want;
wire       done = want & take;
assign a  = addr[15:1];
wire [2:0] f = pf[2:0];
wire       odd = f == 3 ? addr[0] : f == 5;
wire       tr = SLAVE & pf[4] & (f == 3 | f == 5 | f == 6);
wire [1:0] nz = tr ? {|pd[7:4], |pd[3:0]} : 2'b11;
always @(*) begin
	wd = {pd, pd}; we = 0;
	if (pwr) case (f)
		1: begin wd = {pd, l0}; we = 4'b1111; end
		2: begin wd = {l1, pd}; we = 4'b1111; end
		3, 5, 6: we = odd ? {nz, 2'b00} : {2'b00, nz};
		default: ;
	endcase
end
assign q = ~rd1 ? q0 : rbad ? 8'h00 : rodd ? rq[15:8] : rq[7:0];
always @(posedge clk) begin
	if (op & ~take) begin pend <= 1; swr <= wr; sf <= fn; sd <= d; end
	else if (done) pend <= 0;
	rd1 <= done & ~pwr;
	q0 <= q;
	if (done) begin
		rodd <= odd; rbad <= f != 3 & f != 5 & f != 6;
		case (f)
			3: begin addr[0] <= ~addr[0]; if (pf[3] & addr[0]) addr[15:1] <= addr[15:1] + 1'd1; end
			5, 6: if (pf[3]) addr[15:1] <= addr[15:1] + 1'd1;
			1, 2: if (pf[3] & pwr) addr[15:1] <= addr[15:1] + 1'd1;
			default: ;
		endcase
		if (f == 1 & pwr) addr[0] <= 1;
		if (f == 5 & pwr) l1 <= pd;
		if (f == 6 & pwr) l0 <= pd;
	end
	if (addr_we) begin if (addr_hi) {addr[15:9], addr[0]} <= {d[6:0], 1'b0}; else addr[8:0] <= {d, 1'b0}; end
	if (reset) begin addr <= 0; pend <= 0; l0 <= 0; l1 <= 0; end
end
endmodule

// ADC0832: start, single-ended, channel; a leading zero, then 8 bits, highest first
module adc0832
(
	input clk, reset, cs, sk, di,
	input [7:0] ch0, ch1,
	output reg dout
);
reg       sk_o = 0; reg [3:0] n = 0; reg [7:0] s;
always @(posedge clk) begin
	sk_o <= sk;
	if (~cs) begin n <= 0; dout <= 1; end
	else if (sk & ~sk_o) begin
		if (n == 0) n <= {3'd0, di};
		else if (n < 3) begin n <= n + 1'd1; if (n == 2) s <= di ? ch1 : ch0; end
	end
	else if (~sk & sk_o & n >= 3) begin
		if (n == 3) begin dout <= 0; n <= 4; end
		else begin dout <= s[7]; s <= {s[6:0], 1'b0}; end
	end
	if (reset) n <= 0;
end
endmodule

// The socket for the bowlers' cards, empty: 1 bits only, inverted
module card
(
	input clk, reset, rd, wr,
	input [7:0] d,
	output [7:0] q
);
reg [2:0] st = 0; reg ck = 0; reg [2:0] n = 0; reg [7:0] s = 0;
wire [2:0] ns = {d[7], d[5:4]};
assign q = (st[2] & ~s[0] & n != 1) ? 8'd1 << st[1:0] : 8'd0;
always @(posedge clk) begin
	if (rd & st[2] & n == 1) s <= 8'hFF;
	if (wr) begin
		if (st == ns & (st != 0 | ns == 0)) begin
			if (~d[6] & ck) begin s <= {1'b0, s[7:1]}; n <= n + 1'd1; end
			else if (~d[6] & ~ck & ~d[7]) s[7] <= d[ns[1:0]];
		end
		st <= ns; ck <= d[6];
	end
	if (reset) begin st <= 0; ck <= 0; n <= 0; s <= 0; end
end
endmodule
