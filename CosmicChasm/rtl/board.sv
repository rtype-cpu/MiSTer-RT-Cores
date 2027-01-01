//============================================================================
//  Cosmic Chasm (Cinematronics / GCE 1983): High-Speed Vector Game System
//
//  Game processor board 72-12033, audio board 72-12055 and their personality
//  boards, from the schematics in the "Manual of Electronics".
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The watchdog counts 2^14 E clocks and then 8 of those, from the schematics (U75 and U109);
// this differs from MAME.
module board
(
	input             clk,            // 32 MHz
	input             reset,
	input             pause,
	input             as_mame,        // simulation: the timing and the guesses of MAME

	input             rom_wr,         // 00000 program (even, odd bytes), 10000 sound
	input      [16:0] rom_a,
	input       [7:0] rom_d,

	input       [7:0] dsw,            // as read: closed = 0
	input       [7:0] dial,
	input       [7:0] btn,            // 1: pressed. 7 start 2, 6 start 1, 3 button 2, 2 button 1, 1 button 3
	input       [2:0] coin,
	input             test, slam,
	input             loud_sq,

	// picture
	input             smooth, wide, flip,
	input       [3:0] h_adj, v_adj,
	output reg        ce_pix,         // one clock of three
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,

	output signed [15:0] audio
);

// ------------------------------------------------------------ clocks
// 8 MHz 68000: 4 clocks, 6 MHz refresh processor: 3 of 16 clocks
reg [1:0] div4;
reg [3:0] div6;
wire run  = ~pause;
wire phi1 = run & div4 == 0, phi2 = run & div4 == 2;
wire c16  = run & div4[0];
reg  ce6;
always @(posedge clk) begin
	ce6 <= 0;
	if (run) begin
		div4 <= div4 + 1'd1;
		{ce6, div6} <= {1'b0, div6} + 5'd3;
	end
	if (reset & pause) begin div4 <= 0; div6 <= 0; end
end

// ------------------------------------------------------------ 68000
wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2, eclk, vman, bg_n, br_n, bgack_n;
wire [23:1] eab;
wire [15:0] cpu_do;
reg  [15:0] cpu_di;
reg         dtackn;
wire        vpan;
reg   [2:0] ipl;
wire        wdog;
reg   [7:0] rst_cnt;
wire        rst = reset | wdog;
wire        cpu_rst = rst | rst_cnt != 8'hFF;
always @(posedge clk) if (rst) rst_cnt <= 0; else if (phi1 && rst_cnt != 8'hFF) rst_cnt <= rst_cnt + 1'd1;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(reset), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(eclk), .VMAn(vman), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(bg_n),
	.oRESETn(), .oHALTEDn(), .DTACKn(dtackn), .VPAn(vpan), .BERRn(1'b1), .BRn(br_n), .BGACKn(bgack_n),
	.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(cpu_di), .oEdb(cpu_do), .eab(eab)
);

wire iack   = fc0 & fc1 & fc2 & ~asn;
wire as     = ~asn & ~iack;
wire cs_rom = eab[23:18] == 6'b000000;                 // the board shows it twice, 00000 and 20000 up
wire cs_low = eab[23:18] == 6'b000001;
wire cs_ptm = cs_low & eab[17:16] == 2'd0;
wire cs_ref = cs_low & eab[17:16] == 2'd1;
wire cs_dsw = cs_low & eab[17:16] == 2'd2;
wire cs_wdg = cs_low & eab[17:16] == 2'd3;
wire cs_hi  = eab[23:19] == 5'b11111;
wire cs_aud = cs_hi & ~eab[18];                        // F80000
wire cs_ram = cs_hi &  eab[18];                        // FC0000 up, five pairs of 2K at FFB000

wire ds = as & ~(udsn & ldsn);
reg  ds_old;
always @(posedge clk) ds_old <= ds;
wire acc = ds & ~ds_old;                               // one clock in each access
wire wr  = acc & ~rwn;
wire hi = ~udsn, lo = ~ldsn;

// U91 counts 16 MHz clocks from the address strobe. ROM: jumper W2 at "slow", QF
reg [6:0] u91;
always @(posedge clk) if (asn) u91 <= 0; else if (c16) u91 <= {u91[5:0], 1'b1};
always @* dtackn = ~as | (cs_ptm & ~as_mame) ? 1'b1 : ((cs_rom | cs_aud) & ~as_mame) ? ~u91[5] : 1'b0;
assign vpan = ~(iack | (as & cs_ptm & ~as_mame));

// ------------------------------------------------------------ memory
wire [15:0] rom_q, ram_q, ref_q;
wire [15:0] ref_a;
sdpram #(15) rom_h (.clk(clk), .wa(rom_a[15:1]), .d(rom_d), .we(rom_wr & ~rom_a[16] & ~rom_a[0]), .ra(eab[15:1]), .q(rom_q[15:8]));
sdpram #(15) rom_l (.clk(clk), .wa(rom_a[15:1]), .d(rom_d), .we(rom_wr & ~rom_a[16] &  rom_a[0]), .ra(eab[15:1]), .q(rom_q[7:0]));

// FFB000-FFFFFF: word address B000 / 2 = 5800 .. 7FFF, less 5800
wire [13:0] ram_i = eab[14:1] - 14'h1800;
wire [13:0] ref_i = ref_a[13:0] - 14'h1800;
wire        ram_in = eab[16:15] == 2'b11 && {1'b1, eab[14:12]} >= 4'hB;
dpram #(14, 8, 10240) ram_h (.clk(clk), .a_a(ram_i), .a_d(cpu_do[15:8]), .a_we(wr & cs_ram & ram_in & hi), .a_q(ram_q[15:8]), .b_a(ref_i), .b_q(ref_q[15:8]));
dpram #(14, 8, 10240) ram_l (.clk(clk), .a_a(ram_i), .a_d(cpu_do[7:0]),  .a_we(wr & cs_ram & ram_in & lo), .a_q(ram_q[7:0]),  .b_a(ref_i), .b_q(ref_q[7:0]));

// ------------------------------------------------------------ timer, watchdog
reg e_old;
always @(posedge clk) e_old <= eclk;
wire e_fall = e_old & ~eclk;
// the 6840 is selected by VMA while E is high. Once for each access
wire ptm_sel = ds & cs_ptm & (as_mame | (~vman & eclk));
reg  ptm_old;
always @(posedge clk) ptm_old <= ptm_sel;
wire ptm_go = ptm_sel & ~ptm_old;
wire [7:0] ptm_do;
reg  [7:0] ptm_q;
wire       ptm_irq;
ptm6840 ptm (.clk(clk), .cen(e_fall), .rst(rst), .wr(ptm_go & ~rwn & lo), .rd(ptm_go & rwn & lo), .rs(eab[3:1]), .din(cpu_do[7:0]), .dout(ptm_do), .irq(ptm_irq));
always @(posedge clk) if (~ptm_go) ptm_q <= ptm_do;

// U75, U109: 2^14 E clocks, then 8 of them. The reset lasts for the other half
reg [13:0] u75;
reg  [3:0] u109;
assign wdog = u109[3];
always @(posedge clk) begin
	if (e_fall) begin u75 <= u75 + 1'd1; if (&u75) u109 <= u109 + 1'd1; end
	if (wr & cs_wdg & hi & cpu_do[8]) u109 <= 0;
	if (reset) begin u75 <= 0; u109 <= 0; end
end

// ------------------------------------------------------------ refresh processor
wire        ref_irq, ref_run, w_we;
wire [15:0] w;
wire        ref_wr = wr & cs_ref & hi;
wire        ref_start = ref_wr & ~cpu_do[14] & ~cpu_do[15];
refresh refresh
(
	.clk(clk), .ce(ce6), .reset(rst), .as_mame(as_mame),
	.start(ref_start), .irq_clr(ref_wr & ~cpu_do[11]), .irq(ref_irq), .running(ref_run),
	.br_n(br_n), .bgack_n(bgack_n), .bg_n(bg_n), .bus_idle(asn & dtackn),
	.ra(ref_a), .rd(ref_q), .w(w), .w_we(w_we)
);

// ------------------------------------------------------------ audio board, the 68000's half (sheets 4, 5)
wire       aud = cs_aud & hi & eab[8:5] == 0;
wire       aud_wr = aud & acc & ~rwn, aud_rd = aud & rwn;
reg        aud_rd_d;
reg  [3:0] aud_a;
reg  [7:0] cmd_lo, cmd_hi, lamps;
reg        cmd_full, stat_full, aud_irq, slam_flag, slam_d;
wire       cmd_taken, stat_set;
wire [7:0] stat_lo, stat_hi;
always @(posedge clk) begin
	aud_rd_d <= aud_rd;
	if (aud_rd) aud_a <= eab[4:1];
	slam_d <= slam;
	if (slam_d & ~slam) slam_flag <= 1;            // the switch opens again
	if (~lamps[1]) slam_flag <= 0;
	if (cmd_taken) cmd_full <= 0;
	if (stat_set) begin stat_full <= 1; aud_irq <= 1; end
	if (aud_wr) case (eab[4:1])
		0: cmd_lo <= cpu_do[15:8];
		1: begin cmd_hi <= cpu_do[15:8]; cmd_full <= 1; end
		2: lamps <= cpu_do[15:8];
		default: ;
	endcase
	if (aud_rd_d & ~aud_rd & aud_a == 1) begin stat_full <= 0; if (~as_mame) aud_irq <= 0; end
	if (as_mame & iack & eab[3:1] == 1) aud_irq <= 0;
	if (rst) begin cmd_full <= 0; stat_full <= 0; aud_irq <= 0; slam_flag <= 0; cmd_lo <= 0; cmd_hi <= 0; lamps <= 0; end
end
reg [7:0] aud_q;
always @* case (eab[4:1])
	0: aud_q = stat_lo;
	1: aud_q = stat_hi;
	2: aud_q = {cmd_full, stat_full, as_mame ? 3'b001 : {2'b11, slam_flag}, 2'b11, ~test};
	5: aud_q = ~btn;
	8: aud_q = dial;
	default: aud_q = 8'hFF;
endcase

always @(posedge clk) if (as) cpu_di <=
	cs_rom ? rom_q :
	cs_ram ? (ram_in ? ram_q : 16'hFFFF) :
	cs_ptm ? {8'hFF, ptm_q} :
	cs_ref ? {2'b11, ~ref_run, br_n, 12'hFFF} :    // D13 QRST-, D12 bus request
	cs_dsw ? {8'hFF, dsw} :
	cs_aud ? {aud ? aud_q : 8'hFF, 8'hFF} : 16'hFFFF;

always @(posedge clk) ipl <= ptm_irq ? 3'd4 : ref_irq ? 3'd2 : aud_irq ? 3'd1 : 3'd0;

sound sound
(
	.clk(clk), .reset(rst), .pause(pause), .as_mame(as_mame), .loud_sq(loud_sq), .rom_wr(rom_wr & rom_a[16]), .rom_a(rom_a[11:0]), .rom_d(rom_d),
	.cmd_lo(cmd_lo), .cmd_hi(cmd_hi), .cmd_full(cmd_full), .cmd_taken(cmd_taken),
	.stat_lo(stat_lo), .stat_hi(stat_hi), .stat_set(stat_set), .stat_full(stat_full), .coin(coin), .audio(audio)
);

`ifndef SIM_NO_PICTURE
// ------------------------------------------------------------ raster: 692 x 270 at 10.667 MHz
// 15.41 kHz, 57.09 Hz: three pictures for every two of the game (38.06 Hz)
localparam [9:0] HT = 10'd692, HS = 10'd567, HSL = 10'd50;
localparam [8:0] VT = 9'd270,  VS = 9'd248,  VSL = 9'd3;
reg [1:0] div3;
reg [9:0] h = 0;
reg [8:0] v = 0;
wire pce = div3 == 0;
// a new position is reached one step per picture, changed far from both sync pulses:
// no short sync, no short picture while the menu setting is changed or loaded
reg signed [3:0] h_now = 0, v_now = 0;
wire signed [3:0] h_want = h_adj, v_want = v_adj;
wire [9:0] hs0 = HS - {{4{h_now[3]}}, h_now, 2'b00};
wire [8:0] vs0 = VS - {{5{v_now[3]}}, v_now};
always @(posedge clk) if (pce && h == 10'd100 && v == 9'd100) begin
	if (h_now < h_want) h_now <= h_now + 1'd1; else if (h_now > h_want) h_now <= h_now - 1'd1;
	if (v_now < v_want) v_now <= v_now + 1'd1; else if (v_now > v_want) v_now <= v_now - 1'd1;
end
wire vblank_start = pce & h == HT - 1'd1 & v == 9'd239;
always @(posedge clk) begin
	div3 <= div3 == 2 ? 2'd0 : div3 + 1'd1;
	if (pce) begin
		h <= h == HT - 1'd1 ? 10'd0 : h + 1'd1;
		if (h == HT - 1'd1) v <= v == VT - 1'd1 ? 9'd0 : v + 1'd1;
	end
end

wire [9:0] sq;
plotter plotter
(
	.clk(clk), .reset(reset), .smooth(smooth), .w(w), .w_we(w_we), .vblank_start(vblank_start),
	.sx(flip ? ~h[8:0] : h[8:0]), .sy(flip ? 8'd239 - v[7:0] : v[7:0]), .sq(sq), .l_start(), .l_end(), .f_end()
);

// h is stable for three clocks, the pixel is there on the third
reg [9:0] last;
wire [9:0] pix = (h < 512 && v < 240) ? sq : 10'd0;
wire [9:0] thick = {pix[9:7] > last[9:7] ? pix[9:7] : last[9:7], pix[6:3] > last[6:3] ? pix[6:3] : last[6:3], pix[2:0] > last[2:0] ? pix[2:0] : last[2:0]};
wire [9:0] o = (wide && h < 512) ? thick : pix;
always @(posedge clk) begin
	ce_pix <= 0;
	if (pce) begin
		ce_pix <= 1;
		last   <= pix;
		rgb    <= {o[9:7], o[9:7], o[9:8], o[6:3], o[6:3], o[2:0], o[2:0], o[2:1]};
		hblank <= h >= 512;
		vblank <= v >= 240;
		hsync  <= h >= hs0 && h < hs0 + HSL;
		if (h == hs0) vsync <= v >= vs0 && v < vs0 + VSL;
	end
end
`endif
endmodule
