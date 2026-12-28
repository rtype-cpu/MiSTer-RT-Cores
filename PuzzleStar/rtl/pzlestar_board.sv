//============================================================================
//  Puzzle Star (1991), Super Puzzle and Sexy Boom (1991/92), Sang Ho Soft:
//  one board. Z80 at 3.58 MHz, V9958 with 128 KB, UM3567 (YM2413), a protected
//  chip that maps the memory, everything from one crystal of 21.47727 MHz.
//
//  Puzzle Star is a program for an MSX2+ computer: its map is made of slots,
//  port A8 chooses one of four for each quarter of the memory and slot 0 is
//  divided again by a register at FFFF. Sexy Boom has four pairs of registers.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pzlestar_board
(
	input             clk,            // 2 x 21.47727 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the processor does something
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,        // simulation: video chip, slot 0 and open bus as in MAME
	input             sexy,           // 0 Puzzle Star, 1 Sexy Boom and Super Puzzle

	// program, 2 MB: the address stays until the data is there
	output     [20:0] rom_a,
	output            rom_rd,
	input       [7:0] rom_q,

	input       [7:0] in_p1, in_p2, in_dsw,
	input             flip,
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

wire       vdp_busy;                  // only with as_mame
reg        half_clk = 0;
always @(posedge clk) half_clk <= ~half_clk | vdp_busy | as_mame;   // as_mame: nothing needs the second clock
wire       ce = half_clk & ~vdp_busy;           // 21.477 MHz
reg  [2:0] cdiv = 0;
wire       hold;                      // pause, for whole pictures: the program does not notice it
wire       step = ce & ~hold & (cdiv == 2 || cdiv == 5);
wire       cen_p = step & cdiv == 5, cen_n = step & cdiv == 2;   // 3.58 MHz
reg        rst_n = 0;
always @(posedge clk) begin
	if (reset) cdiv <= 0; else if (ce & ~hold) cdiv <= cdiv == 5 ? 3'd0 : cdiv + 1'd1;
	if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;
end

reg  [7:0] mdi;
wire       vdp_int_n;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_int = 1;
reg [7:0] c_di = 0;
wire      c_n = ~c_p;
always @(negedge clk) {c_di, c_int} <= {mdi, vdp_int_n};
always @(posedge cpu_clk) c_p <= rst_n ? cdiv == 2 : 1'b1;
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n, c_int = vdp_int_n;
wire [7:0] c_di = mdi;
`endif

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(c_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_di), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n;
wire ior_now = ~iorq_n & ~rd_n & m1_n;
reg  mwr_old = 0, iow_old = 0, ior_old = 0;
always @(posedge clk) {mwr_old, iow_old, ior_old} <= {mwr_now, iow_now, ior_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;
wire ior = ior_now & ~ior_old;

// ---------------------------------------------------------------- memory map

wire [1:0] page = ma[15:14];

// Puzzle Star
reg  [7:0] slots;                                    // port A8
reg  [7:0] sub[0:3];                                 // FFFF; the chip has it for slot 0 only, the program doesn't mind
reg  [7:0] bank;                                     // port 91
wire [1:0] slot = slots[{page, 1'b0} +: 2];
wire [1:0] part = sub[0][{page, 1'b0} +: 2];
wire       at_ffff = &ma & ~sexy;
wire       in_rom01 = slot == 0 && part == 1 && !(as_mame && page != 2);   // the music. MAME has memory there and the program waits for ever,
                                                                           // as_mame follows the MAME of tools/mame_pzlestar.patch
wire       in_ram0  = slot == 0 && (part == 2 || (as_mame && !in_rom01));

// Sexy Boom: number and kind for each quarter
reg  [7:0] num[0:3], kind[0:3];
wire [7:0] n = num[page], k = kind[page];

reg [20:0] rom_ad;
reg        rom_on, ram_on;
always @(*) begin
	rom_ad = 21'd0; rom_on = 0; ram_on = 0;
	if (!sexy) begin
		if (in_ram0) ram_on = 1;
		else if (in_rom01) begin rom_on = 1; rom_ad = {5'd0, ma}; end
		else if (slot == 2) begin
			rom_on = ~page[1];
			rom_ad = {4'd0, 1'b1, page[0], 1'b0, ma[13:0]};                         // 10000, 18000
		end
		else if (slot == 3) begin
			rom_on = page == 1 || page == 2;
			rom_ad = 21'h020000 + {bank[5:0], page[0], ma[13:0]};
			if (bank[7:6] != 0 || bank[5:0] >= 6'h3c) rom_on = 0;
		end
	end
	else begin
		ram_on = k == 8'h00 && n[7];
		rom_on = (k == 8'h00 && !n[7]) || k == 8'h82 || k == 8'h80;
		rom_ad = {n[6:0], ma[13:0]} + (k == 8'h82 ? 21'h020000 : k == 8'h80 ? 21'h120000 : 21'h0);
	end
end

wire [7:0] ram_q;
wire       ram_we = mwr & ram_on & ~at_ffff;
dpram #(17) ram
(
	.clk(clk), .a_addr({sexy ? n[2:0] : {1'b0, page}, ma[13:0]}), .a_din(mdo), .a_we(ram_we), .a_dout(ram_q),
	.b_addr(17'd0), .b_dout()
);
assign rom_a  = rom_ad;
assign rom_rd = ~mreq_n & ~rd_n & rom_on;
wire   empty  = rom_ad >= (sexy ? 21'h180000 : 21'h1a0000);       // sockets without a chip

// ---------------------------------------------------------------- ports

wire [7:0] open_bus = as_mame ? 8'h00 : 8'hff;
wire       sel_opl = ma[7:1] == 7'b0111110;                       // 7C-7D
wire       sel_vdp = sexy ? ma[7:2] == 6'b111100 : ma[7:2] == 6'b100110;   // F0-F3, 98-9B
wire       sel_map = sexy & ma[7:3] == 5'b11111;                  // F8-FF
wire       sel_a8  = ~sexy & ma[7:0] == 8'hA8;
wire       sel_91  = ~sexy & ma[7:0] == 8'h91;
wire [7:0] vdp_q;

integer i;
always @(posedge clk) begin
	if (iow && sel_a8) slots <= mdo;
	if (iow && sel_91) bank  <= mdo;
	if (mwr && at_ffff) sub[slots[7:6]] <= mdo;
	if (iow && sel_map) begin if (ma[0]) kind[ma[2:1]] <= mdo; else num[ma[2:1]] <= mdo; end
	if (reset) begin
		slots <= 8'h02; bank <= 0;
		for (i = 0; i < 4; i = i + 1) begin sub[i] <= 0; kind[i] <= i == 3 ? 8'h01 : 8'h00; end
		num[0] <= 8'h00; num[1] <= 8'h01; num[2] <= 8'h80; num[3] <= 8'h80;
	end
end

always @(posedge clk) begin
	if (!iorq_n && !m1_n) mdi <= 8'hff;
	else if (!iorq_n) mdi <= sel_vdp ? vdp_q : sel_a8 ? slots :
	                         ma[7:0] == 8'hA0 ? in_p1 : ma[7:0] == 8'hA1 ? in_p2 : ma[7:0] == 8'hF7 ? in_dsw : open_bus;
	else mdi <= at_ffff ? ~sub[slots[7:6]] : rom_on ? (empty ? open_bus : rom_q) : ram_on ? ram_q : open_bus;
end

v9958 vdp
(
	.clk(clk), .ce(ce), .reset(reset), .as_mame(as_mame), .busy(vdp_busy), .pause(pause), .hold(hold),
	.wr(iow & sel_vdp), .rd(ior & sel_vdp), .port(ma[1:0]), .din(mdo), .dout(vdp_q), .int_n(vdp_int_n),
	.flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// ---------------------------------------------------------------- sound

reg  [7:0] opl_d;
reg        opl_a, opl_cs_n = 1, opl_wr_n = 1;
always @(posedge clk) begin
	opl_d <= mdo; opl_a <= ma[0];
	opl_cs_n <= ~(~iorq_n & m1_n & sel_opl); opl_wr_n <= wr_n;
end

`ifdef VERILATOR
wire       opl_clk = cpu_clk & opl_edge;     // for speed only the edges that do something
wire       opl_off = 1'b0;
reg        opl_edge = 0;
always @(negedge clk) opl_edge <= cen_p | ~rst_n;
`else
wire       opl_clk = clk, opl_off = rst_n & ~cen_p;       // it runs in the reset too, or it would not notice it
`endif
wire signed [15:0] fm;
wire               fm_new;
IKAOPLL #(.FULLY_SYNCHRONOUS(1), .FAST_RESET(1), .ALTPATCH_CONFIG_MODE(0), .USE_PIPELINED_MULTIPLIER(1)) opll
(
	.i_XIN_EMUCLK(opl_clk), .o_XOUT(), .i_phiM_PCEN_n(opl_off), .i_IC_n(rst_n), .i_ALTPATCH_EN(1'b0),
	.i_CS_n(opl_cs_n), .i_WR_n(opl_wr_n), .i_A0(opl_a), .i_D(opl_d), .o_D(), .o_D_OE(),
	.o_DAC_EN_MO(), .o_DAC_EN_RO(), .o_IMP_NOFLUC_SIGN(), .o_IMP_NOFLUC_MAG(), .o_IMP_FLUC_SIGNED_MO(), .o_IMP_FLUC_SIGNED_RO(),
	.i_ACC_SIGNED_MOVOL(5'sd2), .i_ACC_SIGNED_ROVOL(5'sd3), .o_ACC_SIGNED_STRB(fm_new), .o_ACC_SIGNED(fm)
);
// 7 times: as loud as MAME, and nine channels at full level still fit
wire signed [18:0] fm7 = fm * 4'sd7;
always @(posedge clk) audio <= hold ? 16'sd0 : fm7 > 19'sd32767 ? 16'sd32767 : fm7 < -19'sd32768 ? -16'sd32768 : fm7[15:0];

endmodule
