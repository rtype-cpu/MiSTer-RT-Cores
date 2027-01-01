//============================================================================
//  Joshi Volleyball (Allumer / Taito, 1983)
//
//  Two Z80, two 8741 that connect them, a 8255 for the controls, two
//  AY-3-8910 and a ROM with recorded sounds. No drawing of the board is known.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The music goes on 183.1 steps a second, measured in a video of a real board; this differs
// from MAME, which has 120.
//
// The main processor has one interrupt for each picture, measured in a video of a real board
// at 61.0 Hz; this differs from MAME, which has 120 a second.
module josvolly_board
`ifdef SIM_FAST
#(parameter K = 1)                    // clk is K x 18 MHz
`else
#(parameter K = 2)
`endif
(
	input             clk,
`ifdef SIM_FAST
	input             m_clk, s_clk,   // have an edge only where that processor does something
	output            m_step, s_step,
`endif
	input             reset,
	input             pause_in,
	input             as_mame,        // simulation: picture rate, clocks and interrupts of MAME
	input       [3:0] main_div,       // simulation: processor clock 9 MHz / this
`ifdef SIM_FAST
	input       [9:0] u1_wait, u2_wait,   // the 8741s start this much later
	input             m_hold,             // the main processor waits
`endif

	// 00000 main program, 08000 second program, 0C000 recorded sounds, 0E000 sprites 16 x 16, 10000 sprites 32 x 32,
	// 14000 tiles, 18000 and 18400 programs of the 8741s, 18800 colours red, green, blue, 18B00 sprite table
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_a, in_b, in_c,   // 8255: player 1, player 2, start and coins, active low
	input       [7:0] dsw1, dsw2,         // active low
	output      [1:0] counter,            // coin counters, active low
	input             samples,            // play the recorded sounds

	input             turn,
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output     [11:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

// Pause begins and ends between two pictures, at the same place of the picture. The interrupt of the picture it begins with
// is kept, those until it ends are left out, so the game goes on as if there had been no pause.
wire       vbl_start;
reg        pause = 0;
always @(posedge clk) if (reset) pause <= 0; else if (vbl_start) pause <= pause_in;

reg  [2:0] ddiv = 0;
reg        ce_dot = 0;
wire       hold;
always @(posedge clk) begin
	ce_dot <= 0;
	if (!hold) begin
		ddiv <= (ddiv == 3 * K - 1) ? 3'd0 : ddiv + 1'd1;
		ce_dot <= ddiv == 3 * K - 1;
	end
end
assign ce_pix = ce_dot & ~hold;

// Half a clock of a processor for each step
`ifndef SIM_FAST
wire       m_hold = 0;
`endif
reg  [5:0] mdiv = 0, sdiv = 0;
reg        mstep = 0, mhalf = 0, sstep = 0, shalf = 0;
wire [5:0] mper = main_div * K[2:0];
// The main processor of the real board does its work as with 3 MHz less one clock in 44. In the video the steps of the
// intro (2.87 pictures of work with a full 3 MHz) take 3 pictures, those of the rallies (2.94) take 4. So it gets a bit less
// than 3 MHz; most likely it waits for the picture memory at times. How is not known, here it stands still for each 44th.
reg  [5:0] mcount = 0;
wire       mwait = !as_mame && mcount == 6'd43;
wire [5:0] mend = mwait ? mper + mper + mper - 1'd1 : mper - 1'd1;
always @(posedge clk) begin
	mstep <= 0; sstep <= 0;
	if (!pause) begin
		if (m_hold) ; else if (mdiv >= mend) begin mdiv <= 0; mstep <= 1; mhalf <= ~mhalf; if (mhalf | mwait) mcount <= mwait ? 6'd0 : mcount + 1'd1; end else mdiv <= mdiv + 1'd1;
		if (sdiv == 3 * K - 1)   begin sdiv <= 0; sstep <= 1; shalf <= ~shalf; end else sdiv <= sdiv + 1'd1;
	end
end
wire m_p = mstep & mhalf, m_n = mstep & ~mhalf, s_p = sstep & shalf, s_n = sstep & ~shalf;

// 8741: a cycle is 15 clocks of 6 MHz. MAME gives the first one 9 MHz, which is more than the chip can take.
reg  [6:0] udiv1 = 0, udiv2 = 0;
reg        ce_u1 = 0, ce_u2 = 0;
reg  [9:0] w1 = 0, w2 = 0;                             // simulation only
wire [6:0] uper1 = as_mame ? 7'(30 * K) : 7'(45 * K);
always @(posedge clk) begin
	ce_u1 <= 0; ce_u2 <= 0;
`ifdef SIM_FAST
	if (!rst_n) begin w1 <= u1_wait; w2 <= u2_wait; end
	if (w1 != 0) begin w1 <= w1 - 1'd1; udiv1 <= 0; end
	if (w2 != 0) begin w2 <= w2 - 1'd1; udiv2 <= 0; end
`endif
	if (!pause && w1 == 0) begin
		udiv1 <= (udiv1 >= uper1 - 1'd1)    ? 7'd0 : udiv1 + 1'd1; ce_u1 <= udiv1 >= uper1 - 1'd1;
	end
	if (!pause && w2 == 0) begin
		udiv2 <= (udiv2 == 7'(45 * K - 1)) ? 7'd0 : udiv2 + 1'd1; ce_u2 <= udiv2 == 7'(45 * K - 1);
	end
end

// 1.5 MHz for the sound chips and the recorded sounds
reg  [4:0] adiv = 0;
always @(posedge clk) if (!pause) adiv <= (adiv == 12 * K - 1) ? 5'd0 : adiv + 1'd1;
wire ce_ay = !pause && adiv == 0;

reg rst_n = 0, m_up = 0, s_up = 0;
always @(posedge clk) begin
	if (reset) {rst_n, m_up, s_up} <= 0;
	else begin
		if (m_n) m_up <= 1;
		if (s_n) s_up <= 1;
		if (m_up & s_up) rst_n <= 1;
	end
end
// The simulation gives the processors their inputs half a cycle early, so that nothing of them has to be worked out in
// the clocks between
reg  [7:0] mdi, sdi;
reg        m_int = 0, s_int = 0, s_nmi = 0;
`ifdef SIM_FAST
assign m_step = mstep | ~rst_n;
assign s_step = sstep | ~rst_n;
reg       m_cp = 1, m_ci = 1, s_cp = 1, s_ci = 1, s_cn = 1;
reg [7:0] m_cd = 0, s_cd = 0;
wire      m_ce = ~m_cp, s_ce = ~s_cp;
always @(posedge m_clk) begin if (mstep) m_cp <= ~mhalf; {m_cd, m_ci} <= {mdi, ~m_int}; end
always @(posedge s_clk) begin if (sstep) s_cp <= ~shalf; {s_cd, s_ci, s_cn} <= {sdi, ~s_int, ~s_nmi}; end
`else
wire       m_clk = clk, s_clk = clk, m_cp = m_p, m_ce = m_n, s_cp = s_p, s_ce = s_n;
wire [7:0] m_cd = mdi, s_cd = sdi;
wire       m_ci = ~m_int, s_ci = ~s_int, s_cn = ~s_nmi;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_end;
assign     vbl_start = line_end && v == 9'd239;
`ifdef SIM_FAST
// MAME: 60 Hz, 100000 dots. 384 x 260 are 99840, the rest is waited for in the blanking
reg [9:0] extra = 0;
assign hold = as_mame && v == 9'd256 && h == 9'd380 && extra != 10'd480;
always @(posedge clk) if (v != 9'd256) extra <= 0; else if (hold) extra <= extra + 1'd1;
`else
assign hold = 1'b0;
`endif
josvolly_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_end(line_end),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// The main processor is interrupted once in a picture. A video of a real board shows it: all steps of the game take 2, 3 or
// 4 pictures at 61.0 Hz there. MAME interrupts 120 times a second.
`ifdef SIM_FAST
reg  [18:0] since = 0;
always @(posedge clk) since <= vbl_start ? 19'd0 : since + 1'd1;
wire half_way = as_mame && since == 19'd149999;
`else
wire half_way = 1'b0;
`endif

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m_m1, m_mreq, m_iorq, m_rd, m_wr;

T80pa maincpu
(
	.RESET_n(rst_n), .CLK(m_clk), .CEN_p(m_cp), .CEN_n(m_ce),
	.WAIT_n(1'b1), .INT_n(m_ci), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m_m1), .MREQ_n(m_mreq), .IORQ_n(m_iorq), .RD_n(m_rd), .WR_n(m_wr),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(m_cd), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);
wire m_ack = ~m_m1 & ~m_iorq;
always @(posedge clk) begin
	if ((vbl_start & ~pause) | half_way) m_int <= 1; else if (m_ack) m_int <= 0;
	if (!rst_n) m_int <= 0;
end

reg  mw_old = 0, mo_old = 0, mi_old = 0;
wire mw_now = ~m_mreq & ~m_wr, mo_now = ~m_iorq & ~m_wr, mi_now = ~m_iorq & ~m_rd;
always @(posedge clk) {mw_old, mo_old, mi_old} <= {mw_now, mo_now, mi_now};
wire mwr = mw_now & ~mw_old;
wire mou = mo_now & ~mo_old;
wire min = mi_old & ~mi_now;                          // end of a read
wire u1_sel = ma[7:1] == 7'h3F;                       // 7E and 7F

wire [7:0] mrom_q, work_q, video_q, vram_q, u1_q;
always @(posedge clk) begin
	if (!m_iorq) mdi <= u1_sel ? u1_q : 8'h00;
	else casez (ma[15:11])
		5'b0????: mdi <= mrom_q;
		5'b1001?: mdi <= work_q;                        // 9000-9FFF
		5'b10100: mdi <= video_q;                       // A000-A7FF
		5'b10110: mdi <= vram_q;                        // B000-B7FF
		default:  mdi <= 8'h00;
	endcase
end

dpram #(15) main_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:15] == 0), .a_dout(), .b_addr(ma[14:0]), .b_dout(mrom_q));
dpram #(12) work     (.clk(clk), .a_addr(ma[11:0]), .a_din(mdo), .a_we(mwr && ma[15:12] == 4'h9), .a_dout(work_q), .b_addr(12'd0), .b_dout());
dpram #(11) vidwork  (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr && ma[15:11] == 5'h14), .a_dout(video_q), .b_addr(11'd0), .b_dout());
dpram #(11) vram     (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr && ma[15:11] == 5'h16), .a_dout(vram_q), .b_addr(11'd0), .b_dout());

reg [7:0] scroll = 0;
reg [1:0] bank = 0, set = 0;
reg       flip = 0;
always @(posedge clk) begin
	if (mwr) case (ma)
		16'hA980: bank <= mdo[1:0];
		16'hAA80: {set, flip} <= mdo[6:4];
		16'hAB00: scroll <= mdo;
		default: ;
	endcase
	if (!rst_n) begin scroll <= 0; bank <= 0; set <= 0; flip <= 0; end
end

josvolly_video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .line_end(line_end), .as_mame(as_mame), .snap(vbl_start), .turn(turn),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.vram_w(mwr && ma[15:11] == 5'h16), .tile_w(mwr && ma[15:7] == 9'h147), .xy_w(mwr && ma[15:7] == 9'h14F), .attr_w(mwr && ma[15:7] == 9'h157),
	.cpu_a(ma[10:0]), .cpu_d(mdo), .scroll(scroll), .bank(bank), .set(set), .flip(flip), .rgb(rgb)
);

// ---------------------------------------------------------------- second processor

wire [15:0] sa;
wire  [7:0] sdo;
wire        s_m1, s_mreq, s_iorq, s_rd, s_wr;

T80pa subcpu
(
	.RESET_n(rst_n), .CLK(s_clk), .CEN_p(s_cp), .CEN_n(s_ce),
	.WAIT_n(1'b1), .INT_n(s_ci), .NMI_n(s_cn), .BUSRQ_n(1'b1),
	.M1_n(s_m1), .MREQ_n(s_mreq), .IORQ_n(s_iorq), .RD_n(s_rd), .WR_n(s_wr),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(s_cd), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

reg  sw_old = 0, so_old = 0, sr_old = 0;
wire sw_now = ~s_mreq & ~s_wr, so_now = ~s_iorq & ~s_wr, sr_now = ~s_mreq & ~s_rd;
always @(posedge clk) {sw_old, so_old, sr_old} <= {sw_now, so_now, sr_now};
wire swr = sw_now & ~sw_old;
wire sou = so_now & ~so_old;
wire srd = sr_old & ~sr_now;                          // end of a read

wire [7:0] srom_q, sram_q, u2_q, ay0_q, ay1_q;
reg  [7:0] ppi_q;
always @(posedge clk) begin
	if (!s_iorq) case (sa[7:6])                       // the program reads register numbers back at 00 and 40: a plain read of the chip
		2'd0:    sdi <= ay0_q;
		2'd1:    sdi <= ay1_q;
		default: sdi <= 8'h00;
	endcase
	else case (sa[15:13])
		3'd0, 3'd1: sdi <= srom_q;
		3'd2:    sdi <= sram_q;
		3'd4:    sdi <= ppi_q;
		3'd5:    sdi <= u2_q;
		default: sdi <= 8'h00;
	endcase
end

dpram #(14) sub_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:14] == 3'd2), .a_dout(), .b_addr(sa[13:0]), .b_dout(srom_q));
dpram #(10) sub_ram (.clk(clk), .a_addr(sa[9:0]), .a_din(sdo), .a_we(swr && sa[15:13] == 3'd2), .a_dout(sram_q), .b_addr(10'd0), .b_dout());

// 8255: A, B and the lower half of C are inputs. The program only sets and clears bits 6 and 7 of C, two coin counters.
reg [3:0] ppi_c = 0;
always @(*) case (sa[1:0])
	2'd0:    ppi_q = in_a;
	2'd1:    ppi_q = in_b;
	2'd2:    ppi_q = {ppi_c, in_c[3:0]};
	default: ppi_q = 8'hFF;
endcase
always @(posedge clk) begin
	if (swr && sa[15:13] == 3'd4) begin
		if (sa[1:0] == 2'd2) ppi_c <= sdo[7:4];
		if (sa[1:0] == 2'd3) begin
			if (sdo[7]) ppi_c <= 0;
			else if (sdo[3]) ppi_c[sdo[2:1]] <= sdo[0];
		end
	end
	if (!rst_n) ppi_c <= 0;
end
assign counter = ppi_c[3:2];

// ---------------------------------------------------------------- the two 8741s

// Both have the same program. Bit 7 of port 2 tells each on which side it is. Port 1 of one is tied to port 1 of the
// other, bits 0 and 1 of port 2 of the first go to the test inputs of the second.
wire [9:0] u1_ra, u2_ra;
wire [7:0] u1_rd, u2_rd, u1_p1, u2_p1, u1_p2, u2_p2;
dpram #(10) u1_rom (.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:10] == 7'h60), .a_dout(), .b_addr(u1_ra), .b_dout(u1_rd));
dpram #(10) u2_rom (.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:10] == 7'h61), .a_dout(), .b_addr(u2_ra), .b_dout(u2_rd));

upi41 mcu1
(
	.clk(clk), .cen(ce_u1), .rst(~rst_n), .rom_a(u1_ra), .rom_d(u1_rd),
	.p1_i(u1_p1 & u2_p1), .p2_i({1'b1, dsw1[6:0]}), .p1_o(u1_p1), .p2_o(u1_p2), .t0(1'b0), .t1(1'b0),
	.h_a0(ma[0]), .h_wr(mou & u1_sel), .h_din(mdo), .h_rd(min & u1_sel), .h_dout(u1_q)
);
upi41 mcu2
(
	.clk(clk), .cen(ce_u2), .rst(~rst_n), .rom_a(u2_ra), .rom_d(u2_rd),
	.p1_i(u1_p1 & u2_p1), .p2_i({1'b0, dsw2[6:0]}), .p1_o(u2_p1), .p2_o(u2_p2), .t0(u1_p2[0]), .t1(u1_p2[1]),
	.h_a0(sa[0]), .h_wr(swr && sa[15:13] == 3'd5), .h_din(sdo), .h_rd(srd && sa[15:13] == 3'd5), .h_dout(u2_q)
);

// The NMI of the second processor. In MAME it comes with a byte from the first 8741 (its signal at T0 rises), once after each
// write to port 81, as a guess. In the video of a real board the music, which goes on one step with each NMI, runs at 183.1
// steps a second: 1.5 MHz / 8192, three to a picture. Here every one of these beats gives an NMI after the first write to
// port 81. It can't need a write each time: the program halts before it looks whether one came while it was at work, and
// with no recorded sound playing nothing else would wake it.
reg  nmi_on = 0, t0_old = 0;
reg  sample_irq;
wire sample_end;
reg  nmi_seen = 0;
reg  [12:0] beat = 0;                                  // 1.5 MHz / 8192 = 183.1 Hz
always @(posedge clk) begin
	t0_old <= u1_p2[0];
	if (sou && sa[7:0] == 8'h81) nmi_on <= 1;
	if (ce_ay) beat <= beat + 1'd1;
	if (nmi_on & (as_mame ? u1_p2[0] & ~t0_old : ce_ay & &beat)) begin s_nmi <= 1; nmi_on <= ~as_mame; nmi_seen <= 0; end
	else if (s_nmi & s_p) begin nmi_seen <= 1; if (nmi_seen) s_nmi <= 0; end

	if (as_mame ? vbl_start : sample_end) s_int <= 1;
	if (sou && sa[7:0] == 8'hC1) s_int <= 0;
	if (!rst_n) begin nmi_on <= 0; s_nmi <= 0; s_int <= 0; t0_old <= 1; end
end

// ---------------------------------------------------------------- sound

reg  [3:0] ay0_a = 0, ay1_a = 0;
always @(posedge clk) begin
	if (sou && sa[7:0] == 8'h00) ay0_a <= sdo[3:0];
	if (sou && sa[7:0] == 8'h40) ay1_a <= sdo[3:0];
	if (!rst_n) begin ay0_a <= 0; ay1_a <= 0; end
end
wire [7:0] a0, b0, c0, a1, b1, c1, rate, chunk, play, ioa0, iob0, ioa1;
wire       oea0, oeb0, oea1;
assign rate = oea0 ? ioa0 : 8'hFF, chunk = oeb0 ? iob0 : 8'hFF, play = oea1 ? ioa1 : 8'hFF;   // inputs with pull-ups after a reset
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay0      // levels and 16 envelope steps of the AY-3-8910, 1 kOhm load as in MAME
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay), .addr(ay0_a), .cs_n(1'b0), .wr_n(~(sou && sa[7:0] == 8'h01)), .din(sdo),
	.sel(1'b1), .dout(ay0_q), .sound(), .A(a0), .B(b0), .C(c0), .sample(),
	.IOA_in(rate), .IOA_out(ioa0), .IOA_oe(oea0), .IOB_in(chunk), .IOB_out(iob0), .IOB_oe(oeb0)
);
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay), .addr(ay1_a), .cs_n(1'b0), .wr_n(~(sou && sa[7:0] == 8'h41)), .din(sdo),
	.sel(1'b1), .dout(ay1_q), .sound(), .A(a1), .B(b1), .C(c1), .sample(),
	.IOA_in(play), .IOA_out(ioa1), .IOA_oe(oea1), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The recorded sounds, ROM aa0-14. MAME doesn't play them. How they are connected was worked out from the program, which
// writes four things for each piece: 40 to stop, then
//   chip 1 port A  00, 10, 20, 25 or 30   the speed: start value of a counter that runs up
//   chip 1 port B  0 to 7                 which of the eight pieces of 1 KB
//   chip 2 port A  0 to F                 the strength; bit 6 is off, so it starts
// The interrupt program of this processor does nothing but go on to the next piece. So the interrupt is the end of a piece.
// The sound of a video of a real board has these pieces in this order, at 7809, 8519, 9371 and 9673 Hz for 00, 10, 20 and
// 25. That is 1.5 MHz / (192 - value) with an error of 0.05 % at most: 8 bits, and bit 6 is always set at the start.
reg  [7:0] pre = 0;
wire [7:0] first = {2'b01, rate[5:0]};
reg  [9:0] pos = 0;
wire       stop = play[6];
wire [7:0] smp_q;
wire       tick = ce_ay && &pre;
assign     sample_end = tick && &pos && !stop;
always @(posedge clk) begin
	if (ce_ay) pre <= &pre ? first : pre + 1'd1;
	if (tick) pos <= pos + 1'd1;
	if (stop | ~rst_n) begin pos <= 0; pre <= first; end
end
dpram #(13) smp_rom (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:13] == 4'd6), .a_dout(), .b_addr({chunk[2:0], pos}), .b_dout(smp_q));
wire signed [8:0]  smp = (stop | ~samples) ? 9'sd0 : $signed({1'b0, smp_q}) - 9'sd127;
// The strength is not even: 2, 3, 4, 5, 6, 7, 9, 11, 12 and 13 give 37, 48, 55, 66, 74, 81, 95, 103, 107 and 109 in the video
reg [6:0] level;
always @(*) case (play[3:0])
	4'd0: level = 7'd0;
	4'd1: level = 7'd15;
	4'd2: level = 7'd23;
	4'd3: level = 7'd29;
	4'd4: level = 7'd35;
	4'd5: level = 7'd40;
	4'd6: level = 7'd44;
	4'd7: level = 7'd49;
	4'd8: level = 7'd53;
	4'd9: level = 7'd57;
	4'd10: level = 7'd61;
	4'd11: level = 7'd64;
	4'd12: level = 7'd68;
	4'd13: level = 7'd71;
	4'd14: level = 7'd75;
	4'd15: level = 7'd78;
endcase
reg  signed [15:0] voice;
wire signed [15:0] voice_low;
always @(posedge clk) voice <= smp * $signed({1'b0, level});
reg [4:0] vdiv = 0;
always @(posedge clk) if (ce_ay) vdiv <= vdiv + 1'd1;
lowpass lowpass (.clk(clk), .rst(~rst_n), .ce(ce_ay && vdiv == 0), .x(voice), .y(voice_low));

// The six outputs of the chips are tied together, so each voice pulls the others down: in the video a jingle of three voices
// falls by 1.55, 2.07 and 1.80 times from level 12 to 10, 8 and 6, and a voice is 0.77 times as strong among six as among
// three. The chip's known output resistances with 2 kOhm to ground give 1.59, 2.12, 2.02 and 0.81. x - x*x/1419 is within
// a twentieth of that up to its top at 709, which the game doesn't reach.
wire [10:0] all = a0 + b0 + c0 + a1 + b1 + c1;
reg   [9:0] sum;
wire [29:0] square = sum * sum * 10'd739;
reg   [9:0] tones;
always @(posedge clk) if (ce_ay) begin
	sum   <= all > 11'd709 ? 10'd709 : all[9:0];
	tones <= sum - square[29:20];
end

// The chips' outputs are never negative: a slow high pass takes the middle away, as the capacitor of an amplifier does
reg  signed [27:0] mean = 0;
reg          [7:0] hp = 0;
wire signed [15:0] tone = tones * 5'd30;    // times 30: the strength against the recorded sounds as in the video
wire signed [16:0] diff = tone - $signed(mean[27:12]);
wire signed [15:0] music = diff > 17'sd32767 ? 16'sd32767 : diff < -17'sd32768 ? -16'sd32768 : diff[15:0];
wire signed [15:0] music_low;
lowpass #(.MUSIC(1)) lowpass_music (.clk(clk), .rst(~rst_n), .ce(ce_ay && vdiv == 0), .x(music), .y(music_low));
wire signed [17:0] mix  = music_low + voice_low;
always @(posedge clk) begin
	if (ce_ay) begin
		hp <= hp + 1'd1;
		if (hp == 0) mean <= mean + diff;
	end
	audio <= pause ? 16'sd0 : mix > 18'sd32767 ? 16'sd32767 : mix < -18'sd32768 ? -16'sd32768 : mix[15:0];
	if (!rst_n) mean <= 0;
end

endmodule
