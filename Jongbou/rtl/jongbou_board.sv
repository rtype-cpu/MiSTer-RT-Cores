//============================================================================
//  Mahjong Block Jongbou 1 and 2 (SNK, 1987), Alpha Denshi "68000 N" board
//
//  68000 at 8 MHz, Z80 at 4 MHz, AY-3-8910 at 2 MHz, dots at 6 MHz.
//  The clock is 48 MHz. Everything fits into the memory of the FPGA.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module jongbou_board
(
	input             clk,
	input             reset,
	input             loading,     // ROMs may be written, the processors stay in reset
	input             pause,
	input             set2,        // Jongbou 2
	input             mame,        // only for comparing, see mcu.sv

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [3:0] buttons,     // shot 2, shot 1, start 2, start 1; 1 = pressed
	input       [3:0] dial1, dial2,
	input       [1:0] coin,

	input             flip,
	input       [3:0] h_adj, v_adj,

	output            vbl_tick,
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

////////////////////   ROM IMAGE   ////////////////////

// 00000 program, 20000 sound program, 28000 colour table, 2A000 P6, 3A000 P4 and
// P5, 5A000 PROMs: red, green, blue, low and high half of the colour numbers
wire        wr_main = rom_wr & (rom_addr[18:17] == 0);
wire        wr_snd  = rom_wr & (rom_addr[18:15] == 4'b0100);
wire        wr_col  = rom_wr & (rom_addr[18:13] == 6'b010100);
wire        wr_ga   = rom_wr & (rom_addr >= 19'h2A000) & (rom_addr < 19'h3A000);
wire        wr_gb   = rom_wr & (rom_addr >= 19'h3A000) & (rom_addr < 19'h5A000);
wire        wr_pal  = rom_wr & (rom_addr[18:12] == 7'h5A);
wire [18:0] part    = wr_gb ? rom_addr - 19'h3A000 : wr_ga ? rom_addr - 19'h2A000 : rom_addr;

////////////////////   68000   ////////////////////

wire rst = reset | loading;

reg  [2:0] pdiv = 0;
reg        phi1 = 0, phi2 = 0;
always @(posedge clk) begin
	phi1 <= 0; phi2 <= 0;
	if (~pause) begin
		pdiv <= (pdiv == 3'd5) ? 3'd0 : pdiv + 1'd1;
		phi1 <= (pdiv == 3'd0);
		phi2 <= (pdiv == 3'd3);
	end
	if (rst) pdiv <= 0;
end

wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2;
wire [23:1] a;
wire [15:0] dout;
reg  [15:0] din;
reg         irq1 = 0, irq2 = 0;
reg   [4:0] rcount = 0;
always @(posedge clk) if (rst) rcount <= 0; else if (phi1 && ~&rcount) rcount <= rcount + 1'd1;
wire        cpu_rst = ~&rcount;
wire        iack = fc0 & fc1 & fc2 & ~asn;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(), .VMAn(), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(asn), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~(irq1 & ~irq2)), .IPL1n(~irq2), .IPL2n(1'b1), .iEdb(din), .oEdb(dout), .eab(a)
);

wire       ds = ~asn & ~iack & ~(udsn & ldsn);
reg        ds_old = 0;
always @(posedge clk) ds_old <= ds;
wire       wr = ds & ~ds_old & ~rwn;             // one clock in each access
wire       rd = ds & ~ds_old & rwn;
wire [1:0] we = {wr & ~udsn, wr & ~ldsn};
wire [2:0] sel = a[19:17];

wire [15:0] prg_q, ram_q, spr_q;
ram1 #(16) prg_hi (.clk(clk), .we(wr_main & ~rom_addr[0]), .waddr(rom_addr[16:1]), .din(rom_data), .addr(a[16:1]), .dout(prg_q[15:8]));
ram1 #(16) prg_lo (.clk(clk), .we(wr_main & rom_addr[0]),  .waddr(rom_addr[16:1]), .din(rom_data), .addr(a[16:1]), .dout(prg_q[7:0]));

// The small processor writes while the 68000 waits for it, elsewhere on the bus
wire       m_we;
wire [7:0] m_a, m_d;
ram1 #(11) ram_hi (.clk(clk), .we(we[1] & (sel == 3'd1)), .waddr(a[11:1]), .din(dout[15:8]), .addr(a[11:1]), .dout(ram_q[15:8]));
ram1 #(11) ram_lo (.clk(clk), .we(m_we | (we[0] & (sel == 3'd1))), .waddr(m_we ? {3'd0, m_a} : a[11:1]), .din(m_we ? m_d : dout[7:0]), .addr(a[11:1]), .dout(ram_q[7:0]));

always @(posedge clk) begin
	din <= 16'h0000;
	case (sel)
		3'd0: din <= prg_q;
		3'd1: din <= ram_q;
		3'd2: din <= spr_q;
		3'd3: din <= {8'h00, bgc};
		3'd6: din <= {buttons, 4'h0, dial2[0], dial2[1], dial2[2], dial2[3], dial1[0], dial1[1], dial1[2], dial1[3]};
		3'd7: din <= {dsw, 8'h00};
		default: ;
	endcase
end

// Interrupt 1 at the start of the blanking, 2 from the small processor
reg  [7:0] bgc = 0;
wire       m_irq, b_flip;
always @(posedge clk) begin
	if (iack & (a[3:1] == 3'd1)) irq1 <= 0;
	if (iack & (a[3:1] == 3'd2)) irq2 <= 0;
	if (vbl_tick) irq1 <= 1;
	if (m_irq)    irq2 <= 1;
	if (we[0] & (sel == 3'd3)) bgc <= dout[7:0];
	if (rst) begin irq1 <= 0; irq2 <= 0; bgc <= 0; end
end

mcu mcu
(
	.clk(clk), .reset(rst), .pause(pause), .set2(set2), .mame(mame), .coin(coin),
	.rd(rd & (sel == 3'd4)), .wr(we[0] & (sel == 3'd4)), .cmd(a[8:1]), .din(dout[7:0]),
	.irq_tick(m_irq), .flip(b_flip), .ram_we(m_we), .ram_a(m_a), .ram_d(m_d)
);

////////////////////   PICTURE, SOUND   ////////////////////

wire [11:0] c;
assign rgb = {c[11:8], c[11:8], c[7:4], c[7:4], c[3:0], c[3:0]};
video video
(
	.clk(clk), .reset(rst), .cpu_a(a[12:1]), .cpu_d(dout), .cpu_we(we & {2{sel == 3'd2}}), .cpu_q(spr_q),
	.bgc(bgc), .board_flip(b_flip), .flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.wr_col(wr_col), .wr_ga(wr_ga), .wr_gb(wr_gb), .wr_pal(wr_pal), .rom_addr(part[16:0]), .rom_data(rom_data),
	.vbl_tick(vbl_tick), .ce_pix(ce_pix), .rgb(c), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

sound sound
(
	.clk(clk), .reset(rst), .pause(pause), .latch_wr(we[1] & (sel == 3'd7)), .latch_d(dout[15:8]),
	.prg_wr(wr_snd), .prg_addr(rom_addr[14:0]), .prg_data(rom_data), .audio(audio)
);

endmodule
