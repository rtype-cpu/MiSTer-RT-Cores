//============================================================================
//  City Bomber (Konami GX787, 1987), boards PWB(B)250102A and GX400 PWB(A)200204B
//
//  68000 at 9.216 MHz, dots at 6.144 MHz, Z80 and sound chips at 3.58 MHz.
//  The clock is 55.296 MHz: 6 for the 68000, 9 for a dot.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module citybomb_board
(
	input             clk,
	input             locked,      // the clock is good
	input             reset,
	input             loading,     // ROMs may be written, the processors stay in reset
	input             pause,       // starts and ends with a vertical blanking

	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input       [7:0] dsw0, dsw1,
	input       [7:0] in0, in1, in2,          // bit 7 of in2 is not used
	input       [7:0] wheel, pedal,

	input             waits,                  // the tile and character memories make the program wait
	input       [3:0] h_adj, v_adj,

	output            vbl_tick,
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output            flipped,
	output signed [15:0] audio,

	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	inout      [15:0] SDRAM_DQ,
	output            SDRAM_DQML, SDRAM_DQMH,
	output            SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   ROM IMAGE   ////////////////////

// 000000 program (128 K), 020000 more of it from 100000 on (768 K), 0E0000 sound
// program (32 K), 0E8000 samples (512 K), 168000 end. In the SDRAM the program is
// where the 68000 sees it, the samples are at 200000.
wire        wr_snd = rom_wr & (rom_addr[20:15] == 6'b0_1110_0);
reg         m_wr = 0;
reg  [21:0] m_addr;
reg   [7:0] m_data;
wire        ready, m_gnt;
wire [20:0] sa = rom_addr - 21'h0E8000;
assign rom_wait = m_wr | ~ready;
always @(posedge clk) begin
	if (m_gnt) m_wr <= 0;
	if (rom_wr & ~wr_snd) begin
		m_wr   <= 1;
		m_data <= rom_data;
		m_addr <= (rom_addr < 21'h020000) ? {1'b0, rom_addr} : (rom_addr < 21'h0E0000) ? {1'b0, rom_addr + 21'h0E0000} : {1'b1, sa};
	end
end

////////////////////   SDRAM   ////////////////////

wire [23:1] a;
wire        p_gnt, o_gnt, r_gnt, p_ok, o_ok;
wire [15:0] sq;
wire        o_req;
wire [18:0] o_addr;
reg         o_run = 0;
reg   [8:0] rcnt = 0;
reg         r_due = 0;
reg   [2:0] gap = 0;
reg   [6:0] hold = 7'd90;
wire        o_want = o_req & ~o_run & ~o_ok;

// The word of an address is read as soon as the address is there
wire        in_rom = (a[23:17] == 7'd0) | (a[23:20] == 4'h1 & a[19:18] != 2'b11);
reg  [20:1] have, get;
reg         valid = 0, busy = 0;
reg  [15:0] prg_q;
wire        same  = valid & (have == a[20:1]);
wire        p_req = in_rom & ~same & ~busy & ~loading;
always @(posedge clk) begin
	if (p_gnt) begin busy <= 1; get <= a[20:1]; end
	if (p_ok)  begin busy <= 0; have <= get; prg_q <= sq; valid <= 1; end
	if (loading) valid <= 0;

	if (o_gnt) o_run <= 1;
	if (o_ok)  o_run <= 0;

	rcnt <= rcnt + 1'd1;
	if (rcnt == 9'd420) begin rcnt <= 0; r_due <= 1; end
	if (r_gnt) r_due <= 0;

	// The 68000 has its word and needs the next one 12 clocks later at the earliest:
	// samples and refresh go in between. Without such a gap they wait 90 clocks.
	gap  <= p_ok ? 3'd4 : (gap != 0) ? gap - 1'd1 : 3'd0;
	hold <= (o_want | r_due) ? ((hold == 0) ? 7'd0 : hold - 1'd1) : 7'd90;
end
wire        free = (gap != 0) | (hold == 0) | loading;

sdram sdram
(
	.clk(clk), .locked(locked), .rd_a(p_req), .rd_b(o_want & free), .wr(m_wr), .refresh(r_due & free),
	.addr_a({1'b0, a[20:1], 1'b0}), .addr_b({3'b100, o_addr}), .addr_w(m_addr), .din(m_data),
	.gnt_a(p_gnt), .gnt_b(o_gnt), .gnt_w(m_gnt), .gnt_r(r_gnt), .q(sq), .ok_a(p_ok), .ok_b(o_ok), .ready(ready),
	.SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQ(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

////////////////////   68000   ////////////////////

reg         dog = 0;                             // reset by the watchdog
wire        rst = reset | loading | ~ready | dog;

wire        held;                                // paused
reg   [2:0] cdiv = 0;
reg         phi1 = 0, phi2 = 0;
always @(posedge clk) begin
	phi1 <= 0; phi2 <= 0;
	if (~held) begin
		cdiv <= (cdiv == 3'd5) ? 3'd0 : cdiv + 1'd1;
		phi1 <= (cdiv == 3'd0); phi2 <= (cdiv == 3'd3);
	end
end

wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2;
wire [15:0] dout;
reg  [15:0] din;
reg         irq = 0;
reg   [4:0] rcount = 0;
always @(posedge clk) if (rst) rcount <= 0; else if (phi1 && ~&rcount) rcount <= rcount + 1'd1;
wire        cpu_rst = ~&rcount;
wire        iack = fc0 & fc1 & fc2 & ~asn;
reg         dtack = 0;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(), .VMAn(), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(~dtack), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~irq), .IPL1n(1'b1), .IPL2n(1'b1), .iEdb(din), .oEdb(dout), .eab(a)
);

wire        as = ~asn & ~iack;
wire        ds = as & ~(udsn & ldsn);
reg         ds_old = 0;
always @(posedge clk) ds_old <= ds;
wire        wr1 = ds & ~ds_old & ~rwn;           // one clock in each access
wire  [1:0] we = {wr1 & ~udsn, wr1 & ~ldsn};

wire        cs_ram = (a[23:15] == 9'b0000_1000_0);
wire        cs_pal = (a[23:13] == 11'b0000_1110_000);
wire        cs_in  = (a[23:15] == 9'b0000_1111_0);
wire        cs_ctl = (a[23:15] == 9'b0000_1111_1);
wire        cs_chr = (a[23:16] == 8'h20);
wire        cs_vrm = (a[23:16] == 8'h21);
wire        cs_scr = (a[23:16] == 8'h30);
wire        cs_spr = (a[23:16] == 8'h31);

// Waits. The program and work memories never make the 68000 wait. The lower board
// gives its memories to the 68000 only at certain dots; the rule is the one of the
// Nemesis upper board: the strobes are taken over at a dot, scroll and sprite
// memory answer every 2nd dot, tiles and characters every 4th.
wire        ce_dot, h0, h1;
reg   [3:0] dphase = 0;
reg         ds1 = 0, ds2 = 0, ds4 = 0;
always @(posedge clk) begin
	dphase <= ce_dot ? 4'd0 : dphase + 1'd1;
	if (ce_dot & ~held) ds1 <= 1;
	if (ce_dot & h0 & ~held) ds2 <= 1;
	if (dphase == 4'd4 & ~h1 & ~h0 & ds1 & ~held) ds4 <= 1;
	if (~ds) {ds1, ds2, ds4} <= 0;
end
always @* begin
	dtack = as;
	if (in_rom) dtack = as & same;
	else if (waits & (cs_chr | cs_vrm)) dtack = ds4;
	else if (waits & (cs_scr | cs_spr)) dtack = ds2;
end

wire [15:0] ram_q, chr_q, vrm_q;
wire  [7:0] scr_q, spr_q, pal_q, adc_q;
wire        adc_busy;
ram1 #(14) ram_hi (.clk(clk), .we(we[1] & cs_ram), .waddr(a[14:1]), .din(dout[15:8]), .addr(a[14:1]), .dout(ram_q[15:8]));
ram1 #(14) ram_lo (.clk(clk), .we(we[0] & cs_ram), .waddr(a[14:1]), .din(dout[7:0]),  .addr(a[14:1]), .dout(ram_q[7:0]));

always @(posedge clk) begin
	din <= 16'h0000;
	if (in_rom) din <= prg_q;
	if (cs_ram) din <= ram_q;
	if (cs_chr) din <= chr_q;
	if (cs_vrm) din <= vrm_q;
	if (cs_scr) din <= {8'd0, scr_q};
	if (cs_spr) din <= {8'd0, spr_q};
	if (cs_pal) din <= {8'd0, pal_q};
	if (cs_in) case (a[5:1])
		5'h00: din <= {8'd0, dsw1};
		5'h01: din <= {8'd0, adc_busy, in2[6:0]};
		5'h02: din <= {8'd0, in1};
		5'h03: din <= {8'd0, in0};
		5'h04: din <= {8'd0, dsw0};
		5'h10: din <= {8'd0, adc_q};
		default: ;
	endcase
end

////////////////////   CONTROL   ////////////////////

// bits: 0 interrupt on, 2 and 3 turn the picture, 9 and 10 coin counters (the service
// menu counts to 20 with them, MAME calls them lockouts),
// 11 sound interrupt, 12 wheel (0) or pedal (1)
reg  [15:0] ctl = 0;
assign flipped = ctl[2];
wire        latch_wr = we[0] & cs_in & (a[5:1] == 5'h08);
wire        irq_snd  = we[1] & cs_ctl & dout[11] & ~ctl[11];
reg   [7:0] dcount = 0;                          // pictures since the last kick
always @(posedge clk) begin
	if (we[0] & cs_ctl) ctl[7:0]  <= dout[7:0];
	if (we[1] & cs_ctl) ctl[15:8] <= dout[15:8];
	if (vbl_tick & ctl[0] & ~pause) irq <= 1;
	if (~ctl[0]) irq <= 0;
	dog <= 0;
	if (vbl_tick & ~pause) dcount <= dcount + 1'd1;
	if (we != 0 & cs_in & (a[5:1] == 5'h0C)) dcount <= 0;
	if (dcount == 8'd180) begin dog <= 1; dcount <= 0; end
	if (rst) begin ctl <= 0; irq <= 0; dcount <= 0; end
end

// ADC0804 with 10 k and 150 pF: 74 clocks of 1.364 us = 100.9 us
reg  [12:0] acnt = 0;
reg   [7:0] aval = 8'd0;
reg         adone = 0;
assign adc_q = aval;
assign adc_busy = ~adone;
wire        adc_sel = cs_in & (a[5:1] == 5'h10);
reg         ard = 0;
always @(posedge clk) begin
	ard <= ds & rwn & adc_sel & ~ldsn;
	if (acnt != 0 & ~held) begin
		acnt <= acnt - 1'd1;
		if (acnt == 13'd1) begin aval <= ctl[12] ? pedal : wheel; adone <= 1; end
	end
	if (ard & ~(ds & adc_sel)) adone <= 0;       // read
	if (we[0] & adc_sel) begin adone <= 0; if (acnt == 0) acnt <= 13'd5580; end
	if (rst) begin acnt <= 0; adone <= 0; end
end

////////////////////   PICTURE, SOUND   ////////////////////

wire [14:0] c;
wire        late_t, late_s;
assign rgb = {c[14:10], c[14:12], c[9:5], c[9:7], c[4:0], c[4:2]};
video video
(
	.clk(clk), .reset(rst), .pause(pause), .held(held), .cpu_a(a[15:1]), .cpu_d(dout),
	.we_chr(we & {2{cs_chr}}), .we_vrm(we & {2{cs_vrm}}), .we_scr(we & {2{cs_scr}}), .we_spr(we & {2{cs_spr}}), .we_pal(we & {2{cs_pal}}),
	.q_chr(chr_q), .q_vrm(vrm_q), .q_scr(scr_q), .q_spr(spr_q), .q_pal(pal_q),
	.flip(ctl[2]), .h_adj(h_adj), .v_adj(v_adj), .vbl_tick(vbl_tick), .ce_dot(ce_dot), .h0(h0), .h1(h1),
	.ce_pix(ce_pix), .rgb(c), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .late_t(late_t), .late_s(late_s)
);

sound sound
(
	.clk(clk), .reset(rst), .pause(held), .latch_wr(latch_wr), .latch_d(dout[7:0]), .irq_set(irq_snd),
	.prg_wr(wr_snd), .prg_addr(rom_addr[14:0]), .prg_data(rom_data),
	.rom_req(o_req), .rom_addr(o_addr), .rom_q(o_addr[0] ? sq[7:0] : sq[15:8]), .rom_ok(o_ok), .audio(audio)
);

endmodule
