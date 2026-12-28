//============================================================================
//  Alpha Denshi Equites board: 68000 at 3 MHz, ALPHA-8303 protection chip,
//  video and sound
//
//  Memory map from MAME's equites.cpp (BSD-3-Clause, Acho A. Tang, Nicola Salmoria).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module equites_board
(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,
	input             gekisou,        // board with the battery and the check bit

	input             rom_wr,
	input      [17:0] rom_a,
	input       [7:0] rom_d,

	input      [15:0] in0,            // active high
	input       [7:0] in1,
	input       [6:0] frq,
	input             turn,
	input       [3:0] h_adj, v_adj,

	// battery RAM
	input      [11:0] nv_a,
	input       [7:0] nv_d,
	input             nv_we,
	output      [7:0] nv_q,
	output reg        nv_dirty,

	output            ce_pix, hblank, vblank, hsync, vsync,
	output     [11:0] rgb,
	output signed [15:0] audio,

	// simulation
	output     [23:0] dbg_a,
	output     [15:0] dbg_d,
	output reg        dbg_wr,
	output      [1:0] dbg_be,
	output            dbg_undoc,
	output     [15:0] dbg_sa,
	output      [7:0] dbg_sd,
	output            dbg_swr, dbg_sio
);

// ---------------------------------------------------------------- 68000
// Pause starts and ends at one point of the picture and lasts whole pictures. Everything
// stops, the interrupts too, so the game goes on exactly as without the pause.
wire      stop_pt;
reg       stop = 0;
always @(posedge clk) if (reset) stop <= 0; else if (stop_pt) stop <= pause;

reg [3:0] pc;
reg       hold;
always @(posedge clk) begin
	pc <= pc + 1'd1;
	if (reset) hold <= 0;
	else if (pc == 15) hold <= stop;
end
wire phi1 = (pc == 0) & ~hold;
wire phi2 = (pc == 8) & ~hold;

wire        rw, asn, lds_n, uds_n, fc0, fc1, fc2;
wire [15:0] dout;
reg  [15:0] di;
wire [23:1] eab;
reg         i1, i2;
wire        iack = fc0 & fc1 & fc2 & ~asn;
wire  [2:0] ipl  = i2 ? 3'd2 : i1 ? 3'd1 : 3'd0;
reg         dtack_n;
reg   [3:0] por = 0;
fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(cpu_rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rw), .ASn(asn), .LDSn(lds_n), .UDSn(uds_n), .E(), .VMAn(),
	.FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(), .oRESETn(), .oHALTEDn(),
	.DTACKn(dtack_n), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(di), .oEdb(dout), .eab(eab)
);
wire [23:0] a = {eab, 1'b0};
assign dbg_a = a; assign dbg_d = dout; assign dbg_be = {~uds_n, ~lds_n};

// watchdog: about three seconds
reg [7:0] wd;
wire      cpu_rst = reset | (wd >= 180);

wire act = ~asn & ~iack & ~(uds_n & lds_n);
reg [1:0] ph;
reg       wr_go;
always @(posedge clk) begin
	wr_go <= 0; dbg_wr <= 0;
	if (!act) begin ph <= 0; dtack_n <= 1; end
	else begin
		if (ph != 3) ph <= ph + 1'd1;
		if (ph == 0) begin wr_go <= ~rw; dbg_wr <= ~rw; end
		if (ph == 3) dtack_n <= 0;
	end
end
wire wh = wr_go & ~uds_n;
wire wl = wr_go & ~lds_n;

wire s_rom = a[23:16] == 8'h00;
wire s_ram = a[23:12] == 12'h040;
wire s_fg  = a[23:12] == 12'h080;
wire s_bg  = a[23:12] == 12'h0C0;
wire s_sp  = a[23:9]  == 15'b0001_0000_0000_000;
wire s_mcu = a[23:11] == 13'b0001_0100_0000_0;
wire s_in1 = a[23:1]  == 23'h0C0000;              // 180000
wire s_in0 = a[23:1]  == 23'h0E0000;              // 1C0000
wire s_lat = a[23:18] == 6'b0001_10 && a[13:1] == 0;
wire s_bgc = a[23:1]  == 23'h1C0000;              // 380000
wire s_wd  = a[23:1]  == 23'h3C0000;              // 780000
wire s_bit = gekisou && a[23:18] == 6'b0101_10 && a[16:1] == 0;

// program
reg [7:0] rom_h[0:32767], rom_l[0:32767];
reg [15:0] rom_q;
always @(posedge clk) begin
	if (rom_wr && rom_a[17:16] == 0) begin
		if (rom_a[0]) rom_l[rom_a[15:1]] <= rom_d; else rom_h[rom_a[15:1]] <= rom_d;
	end
	rom_q <= {rom_h[a[15:1]], rom_l[a[15:1]]};
end

// work RAM, second port for the saved settings
wire [15:0] ram_q;
wire  [7:0] nq_h, nq_l;
ram2p #(11) ram_h(.clk(clk), .a_addr(a[11:1]), .a_din(dout[15:8]), .a_we(wh & s_ram), .a_dout(ram_q[15:8]),
	.b_addr(nv_a[11:1]), .b_din(nv_d), .b_we(nv_we & ~nv_a[0]), .b_dout(nq_h));
ram2p #(11) ram_l(.clk(clk), .a_addr(a[11:1]), .a_din(dout[7:0]), .a_we(wl & s_ram), .a_dout(ram_q[7:0]),
	.b_addr(nv_a[11:1]), .b_din(nv_d), .b_we(nv_we & nv_a[0]), .b_dout(nq_l));
assign nv_q = nv_a[0] ? nq_l : nq_h;
always @(posedge clk) nv_dirty <= wr_go & s_ram;

// video RAM
wire  [9:0] fg_a;
wire  [7:0] fgt_q, fgc_q, fg_tile, fg_attr, bg_a;
wire [15:0] bg_q, bgv_q, sp_q, spv_q;
wire  [7:0] sp_a;
dpram #(10, 8) fgt(.clk(clk), .a_addr(a[11:2]), .a_din(dout[7:0]), .a_we(wl & s_fg & ~a[1]), .a_dout(fgt_q), .b_addr(fg_a), .b_dout(fg_tile));
dpram #(10, 8) fgc(.clk(clk), .a_addr(a[11:2]), .a_din(dout[7:0]), .a_we(wl & s_fg &  a[1]), .a_dout(fgc_q), .b_addr(fg_a), .b_dout(fg_attr));
dpram #(11, 8) bgh(.clk(clk), .a_addr(a[11:1]), .a_din(dout[15:8]), .a_we(wh & s_bg), .a_dout(bg_q[15:8]), .b_addr({3'd0, bg_a}), .b_dout(bgv_q[15:8]));
dpram #(11, 8) bgl(.clk(clk), .a_addr(a[11:1]), .a_din(dout[7:0]),  .a_we(wl & s_bg), .a_dout(bg_q[7:0]),  .b_addr({3'd0, bg_a}), .b_dout(bgv_q[7:0]));
dpram #(8, 8)  sph(.clk(clk), .a_addr(a[8:1]), .a_din(dout[15:8]), .a_we(wh & s_sp), .a_dout(sp_q[15:8]), .b_addr(sp_a), .b_dout(spv_q[15:8]));
dpram #(8, 8)  spl(.clk(clk), .a_addr(a[8:1]), .a_din(dout[7:0]),  .a_we(wl & s_sp), .a_dout(sp_q[7:0]),  .b_addr(sp_a), .b_dout(spv_q[7:0]));

// protection chip: 125 kHz machine cycle (500 kHz / 4)
reg  [8:0] mdiv;
reg        cen_mcu;
always @(posedge clk) begin
	cen_mcu <= 0;
	if (mdiv == 383) begin mdiv <= 0; cen_mcu <= ~stop; end else mdiv <= mdiv + 1'd1;
	if (reset) mdiv <= 0;
end
reg  [7:0] latch;
wire [7:0] mcu_q;
alpha8201 mcu
(
	.clk(clk), .cen(cen_mcu), .rst(cpu_rst),
	.start(latch[2]), .bus(~latch[3]),
	.m_addr(a[10:1]), .m_din(dout[7:0]), .m_we(wl & s_mcu), .m_dout(mcu_q),
	.rom_wr(rom_wr && rom_a[17:13] == 5'b0_1110), .rom_waddr(rom_a[12:0]), .rom_wdata(rom_d)
);

// registers
reg [7:0] bgcolor, scx, scy;
reg       chk;
wire      irq1, irq2;
reg       iack_l, vb_l;
always @(posedge clk) begin
	iack_l <= iack;
	vb_l   <= vblank;
	if (vblank & ~vb_l & ~stop) wd <= wd + 1'd1;
	if (irq1 & ~stop) i1 <= 1;
	if (irq2 & ~stop) i2 <= 1;
	if (iack & ~iack_l) begin if (eab[3:1] == 2) i2 <= 0; else i1 <= 0; end
	if (wh & s_lat) latch[a[16:14]] <= a[17];
	if (wh & s_bgc) bgcolor <= dout[15:8];
	if (wh & s_in0) scx <= dout[15:8];
	if (wl & s_in0) scy <= dout[7:0];
	if (wr_go & s_wd) wd <= 0;
	if (wr_go & s_bit) chk <= a[17];
	if (cpu_rst) begin latch <= 0; i1 <= 0; i2 <= 0; bgcolor <= 0; scx <= 0; scy <= 0; chk <= 0; wd <= 0; end
end

always @(posedge clk)
	di <= s_rom ? rom_q
	    : s_ram ? ram_q
	    : s_fg  ? {8'hFF, a[1] ? fgc_q : fgt_q}
	    : s_bg  ? bg_q
	    // the first word never reads back as 5555: the start-up test waits for that
	    : s_sp  ? ((a[8:1] == 0 && sp_q == 16'h5555) ? 16'h0000 : sp_q)
	    : s_mcu ? {8'hFF, mcu_q}
	    : s_in1 ? {in1[7] | (gekisou & chk), in1[6:0], 8'h00}
	    : s_in0 ? in0
	    :         16'hFFFF;

`ifdef SIM_MAME_DRAW                 // simulation only: the whole picture from the memory at its end, as MAME draws
reg  [7:0] m_fgt[0:1023], m_fgc[0:1023], m_bgh[0:2047], m_bgl[0:2047], m_bgc, m_fg_tile, m_fg_attr;
reg [15:0] m_bg_q;
always @(posedge clk) begin
	if (irq2) begin m_fgt <= fgt.mem; m_fgc <= fgc.mem; m_bgh <= bgh.mem; m_bgl <= bgl.mem; m_bgc <= bgcolor; end
	m_fg_tile <= m_fgt[fg_a]; m_fg_attr <= m_fgc[fg_a];
	m_bg_q    <= {m_bgh[{3'd0, bg_a}], m_bgl[{3'd0, bg_a}]};
end
`endif
video video
(
	.clk(clk), .reset(reset), .flip(latch[1]), .turn(turn),
`ifdef SIM_MAME_DRAW
	.bgcolor(m_bgc), .fg_tile(m_fg_tile), .fg_attr(m_fg_attr), .bg_q(m_bg_q),
`else
	.bgcolor(bgcolor), .fg_tile(fg_tile), .fg_attr(fg_attr), .bg_q(bgv_q),
`endif
	.scroll_x(scx), .scroll_y(scy), .fg_a(fg_a), .bg_a(bg_a), .sp_a(sp_a), .sp_q(spv_q),
	.rom_wr(rom_wr), .rom_a(rom_a), .rom_d(rom_d), .h_adj(h_adj), .v_adj(v_adj),
	.irq1(irq1), .irq2(irq2), .stop_pt(stop_pt), .ce_pix(ce_pix),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .rgb(rgb)
);

`ifdef SIM_NO_SOUND
assign audio = 0;
`else
sound_board sound
(
	.clk(clk), .reset(cpu_rst), .pause(stop), .tick60(irq2),
	.cmd(dout[7:0]), .cmd_we(wl & s_in1), .frq(frq),
	.rom_wr(rom_wr), .rom_a(rom_a), .rom_d(rom_d),
	.undoc(dbg_undoc), .dbg_addr(dbg_sa), .dbg_data(dbg_sd), .dbg_wr(dbg_swr), .dbg_io(dbg_sio),
	.audio(audio)
);
`endif

endmodule
