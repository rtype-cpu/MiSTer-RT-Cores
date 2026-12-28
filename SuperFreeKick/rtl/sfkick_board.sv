//============================================================================
//  Super Free Kick (Haesung, 1988), board CBK1029: an MSX2 computer turned
//  into an arcade game. Two Z80 at 3.58 MHz, V9938 with 128 KB, 82C55, YM2203,
//  everything from one crystal of 21.47727 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sfkick_board
(
	input             clk,            // 2 x 21.47727 MHz
`ifdef SIM_FAST
	input             cpu_clk,        // has an edge only where a processor does something
	input             snd_clk,        // the same for the sound part, stands still when only the main part is run
	output            cpu_step,
	input       [2:0] vdp_given,
	input             main_wait,       // holds the main processor for a few cycles, to keep its times with those of MAME
`endif
	input             reset,
	input             pause,
	input             as_mame,        // simulation: video chip and open bus as in MAME

	// 00000 banked (3 x 8000), 18000 slot 1, 20000 cartridge, 28000 BIOS, 30000 sound
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_0, in_1,     // PPI, input 0 and 1
	input       [7:0] in_dial,
	input       [7:0] in_dsw1, in_dsw2,
	input             flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] short_mode,     // shorter picture for monitors that hide the ends of a line

	output            ce_pix,
	output      [8:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

wire       vdp_busy;                  // only with as_mame
reg        half_clk = 0;
always @(posedge clk) half_clk <= ~half_clk | vdp_busy | as_mame;
wire       ce = half_clk & ~vdp_busy;           // 21.477 MHz
// A pause lasts whole pictures and starts and ends at the same place, so that afterwards the game goes on as if it had not been
wire       vdp_turn;
reg        held = 0;
always @(posedge clk) if (reset) held <= 0; else if (vdp_turn) held <= pause;
reg  [2:0] cdiv = 0;
wire       coin1, coin2;
coin coin_1 (.clk(clk), .reset(reset), .turn(vdp_turn), .run(~held), .din(in_1[3]), .dout(coin1));
coin coin_2 (.clk(clk), .reset(reset), .turn(vdp_turn), .run(~held), .din(in_1[7]), .dout(coin2));
wire       step = ce & ~held & (cdiv == 2 || cdiv == 5);
wire       cen_p = step & cdiv == 5, cen_n = step & cdiv == 2;   // 3.58 MHz
reg        rst_n = 0;
always @(posedge clk) begin
	if (reset) cdiv <= 0; else if (ce & ~held) cdiv <= cdiv == 5 ? 3'd0 : cdiv + 1'd1;
	if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;
end

reg  [7:0] mdi, sdi;
wire       vdp_int_n, ym_int_n;

// The simulation gives the processors their inputs half a cycle early, so that
// nothing of them has to be worked out in the clocks between
`ifdef SIM_FAST
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_mint = 1, c_sint = 1;
wire      c_go = ~main_wait;
reg [7:0] c_mdi = 0, c_sdi = 0;
wire      c_n = ~c_p;
always @(posedge clk) if (cpu_step) c_p <= rst_n ? cdiv == 2 : 1'b1;
always @(posedge cpu_clk) begin
	{c_mdi, c_mint} <= {mdi, vdp_int_n};
end
always @(posedge snd_clk) {c_sdi, c_sint} <= {sdi, ym_int_n};
`else
wire       cpu_clk = clk, snd_clk = clk, c_p = rst_n ? cen_p : 1'b1, c_n = cen_n;   // the sound chip empties its shift registers during a reset
wire [7:0] c_mdi = mdi, c_sdi = sdi;
wire       c_mint = vdp_int_n, c_sint = ym_int_n, c_go = 1'b1;
`endif

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(c_go), .INT_n(c_mint), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~m_mreq_n & ~m_wr_n;
wire iow_now = ~m_iorq_n & ~m_wr_n;
wire ior_now = ~m_iorq_n & ~m_rd_n & m_m1_n;
reg  mwr_old = 0, iow_old = 0, ior_old = 0;
always @(posedge clk) {mwr_old, iow_old, ior_old} <= {mwr_now, iow_now, ior_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;
wire ior = ior_now & ~ior_old;

// Slots: port A of the 82C55 gives two bits for each quarter of the memory
reg  [7:0] ppi_a, ppi_c;
reg        ppi_set;
wire [1:0] slot = ppi_a[{ma[15:14], 1'b0} +: 2];

// Slot 2: eight pieces of 8 KB, two 74LS670 hold their numbers
reg  [3:0] bank[0:7];
wire [3:0] bk = bank[ma[15:13]];
integer i;
always @(posedge clk) begin
	if (mwr && slot == 2) bank[ma[15:13]] <= mdo[3:0];
	if (reset) for (i = 0; i < 8; i = i + 1) bank[i] <= i[3:0];
end

reg [17:0] rom_a;
reg        rom_on;
always @(*) begin
	rom_a = 0; rom_on = 0;
	case (slot)
		0: if (!ma[15])                begin rom_on = 1; rom_a = {3'b101, ma[14:0]}; end
		   else if (!ma[14])           begin rom_on = 1; rom_a = {4'b1001, ma[13:0]}; end
		1: if (ma[15:14] == 0)         begin rom_on = 1; rom_a = {4'b0111, ma[13:0]}; end
		2: begin rom_on = bk < 12; rom_a = {1'b0, bk, ma[12:0]}; end
		default: ;
	endcase
end
wire ram_on = slot == 3 && ma[15:14] == 3;

wire [7:0] rom_q, ram_q;
rom_main rom_main (.clk(clk), .we(rom_wr && rom_addr[17:16] != 2'b11), .wa(rom_addr), .d(rom_data), .a(rom_a), .q(rom_q));
dpram #(14) ram (.clk(clk), .a_addr(ma[13:0]), .a_din(mdo), .a_we(mwr & ram_on), .a_dout(ram_q), .b_addr(14'd0), .b_dout());

wire [7:0] open_bus = as_mame && slot != 2 ? 8'h00 : 8'hff;

// Ports
wire       sel_vdp = ma[7:2] == 6'b100110;        // 98-9B
wire       sel_snd = ma[7:3] == 5'b10100;         // A0-A7
wire       sel_ppi = ma[7:2] == 6'b101010;        // A8-AB
wire       sel_lb  = ma[7:1] == 7'b1011010;       // B4-B5, the second program needs to read back what it wrote
reg  [7:0] loop_back[0:1];
reg  [7:0] latch;
reg  [7:0] port_b;
wire [7:0] vdp_q;
wire       w_latch = iow & sel_snd;

always @(posedge clk) begin
	if (w_latch) latch <= mdo;
	if (iow && sel_lb) loop_back[ma[0]] <= mdo;
	if (iow && sel_ppi) case (ma[1:0])
		0: ppi_a <= mdo;
		2: ppi_c <= mdo;
		3: if (mdo[7]) begin ppi_a <= 0; ppi_c <= 0; end          // the program only uses mode 82: A and C out, B in
		   else ppi_c[mdo[3:1]] <= mdo[0];
		default: ;
	endcase
	if (reset) begin ppi_a <= 0; ppi_c <= 0; latch <= 0; end
	case (ppi_c[3:0])
		0: port_b <= in_0;
		1: port_b <= as_mame ? in_1 : {coin2, in_1[6:4], coin1, in_1[2:0]};
		2: port_b <= {in_dial[4], in_dial[5], in_dial[6], in_dial[7], in_dial[3:0]};
		3: port_b <= in_dsw1;
		4: port_b <= in_dsw2;
		default: port_b <= 8'hff;
	endcase
end

always @(posedge clk) begin
	if (!m_iorq_n && !m_m1_n) mdi <= 8'hff;
	else if (!m_iorq_n) mdi <= sel_vdp ? vdp_q :
	                           sel_ppi ? (ma[1:0] == 0 ? ppi_a : ma[1:0] == 1 ? port_b : ma[1:0] == 2 ? ppi_c : 8'hff) :
	                           sel_lb  ? loop_back[ma[0]] : 8'hff;
	else mdi <= rom_on ? rom_q : ram_on ? ram_q : open_bus;
end

wire       v_ce, v_hb, v_vb, v_hs, v_vs;
wire [8:0] v_rgb;
v9938 vdp
(
	.clk(clk), .ce(ce), .reset(reset), .as_mame(as_mame), .hold(held), .turn(vdp_turn), .busy(vdp_busy),
`ifdef SIM_FAST
	.given(vdp_given),
`endif
	.wr(iow & sel_vdp), .rd(ior & sel_vdp), .port(ma[1:0]), .din(mdo), .dout(vdp_q), .int_n(vdp_int_n),
	.flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(v_ce), .rgb(v_rgb), .hblank(v_hb), .vblank(v_vb), .hsync(v_hs), .vsync(v_vs)
);

shorter shorter
(
	.clk(clk), .reset(reset), .mode(short_mode),
	.i_ce(v_ce), .i_rgb(v_rgb), .i_hblank(v_hb), .i_vblank(v_vb), .i_hsync(v_hs), .i_vsync(v_vs),
	.o_ce(ce_pix), .o_rgb(rgb), .o_hblank(hblank), .o_vblank(vblank), .o_hsync(hsync), .o_vsync(vsync)
);

// ---------------------------------------------------------------- sound processor

wire [15:0] sa;
wire  [7:0] sdo;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;
T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(snd_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(c_sint), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(c_sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire swr_now = ~s_mreq_n & ~s_wr_n;
wire siw_now = ~s_iorq_n & ~s_wr_n;
reg  swr_old = 0, siw_old = 0;
always @(posedge clk) {swr_old, siw_old} <= {swr_now, siw_now};
wire swr = swr_now & ~swr_old;
wire w_ym = siw_now & ~siw_old & sa[7:1] == 7'b0000010;

wire [7:0] srom_q, sram_q, ym_q;
dpram #(15) sound_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:15] == 3'b110), .a_dout(), .b_addr(sa[14:0]), .b_dout(srom_q));
dpram #(11) sound_ram (.clk(clk), .a_addr(sa[10:0]), .a_din(sdo), .a_we(swr && sa[15:11] == 5'b11000), .a_dout(sram_q), .b_addr(11'd0), .b_dout());

always @(posedge clk) begin
	if (!s_iorq_n && !s_m1_n) sdi <= 8'hff;
	else if (!s_iorq_n) sdi <= sa[7:0] == 8'h00 ? latch : sa[7:1] == 7'b0000010 ? ym_q : 8'h00;
	else sdi <= !sa[15] ? srom_q : sa[15:11] == 5'b11000 ? sram_q : 8'h00;
end

// ---------------------------------------------------------------- YM2203

reg [7:0] ym_din;
reg       ym_a, ym_cs_n = 1, ym_wr_n = 1;
always @(posedge clk) begin
	ym_din <= sdo; ym_a <= sa[0];
	ym_cs_n <= ~(~s_iorq_n & s_m1_n & sa[7:1] == 7'b0000010); ym_wr_n <= s_wr_n;
end

wire signed [15:0] fm;
wire         [7:0] psg_a, psg_b, psg_c;
jt03 ym2203
(
	.rst(~rst_n), .clk(snd_clk), .cen(c_p), .din(ym_din), .addr(ym_a), .cs_n(ym_cs_n), .wr_n(ym_wr_n),
	.dout(ym_q), .irq_n(ym_int_n), .IOA_in(8'hff), .IOB_in(8'hff), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(psg_a), .psg_B(psg_b), .psg_C(psg_c), .fm_snd(fm), .psg_snd(), .snd(), .snd_sample(), .debug_view()
);

// Levels as in MAME, no schematic of this part is known
wire         [9:0] psg = psg_a + psg_b + psg_c;
wire signed [17:0] mix = fm + $signed({2'b0, psg, 5'd0});
always @(posedge clk) audio <= (held | ~rst_n) ? 16'sd0 : mix[16:1];     // cannot overflow: 32767 + 765 * 32 is below 65536

endmodule

module rom_main                   // 192 KB
(
	input             clk, we,
	input      [17:0] wa, a,
	input       [7:0] d,
	output reg  [7:0] q
);
(* ramstyle = "no_rw_check" *) reg [7:0] mem[0:196607];
always @(posedge clk) begin
	if (we) mem[wa] <= d;
	q <= mem[a];
end
endmodule
