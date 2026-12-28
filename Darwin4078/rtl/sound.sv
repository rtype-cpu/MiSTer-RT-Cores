//============================================================================
//  Darwin 4078 sound: 6809 at 1.5 MHz, YM2203 at 1.5 MHz, YM3526 at 3 MHz
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,
	input             reset,         // of the chips
	input             cpu_reset,
	input             cen_e,         // 6809, falling edges of E and Q
	input             cen_q,
	input             cen_d,         // the memory has answered
	input             ce_ym,         // 1.5 MHz
	input             ce_opl,        // 3 MHz
	input             pause,

	input             latch_wr,
	input       [7:0] latch_d,

	input             rom_wr,        // program, 8000
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, ym_q;
wire        rnw;
wire        opl_irq_n;
wire        cs_ram = (a[15:13] == 3'd0);
wire        cs_opl = (a[15:13] == 3'd1);
wire        cs_lat = (a[15:13] == 3'd2);
wire        cs_ym  = (a[15:13] == 3'd3);

// A command makes an NMI. No other one can come before the program has read it.
reg   [7:0] latch = 0;
reg         pending = 0;
always @(posedge clk) begin
	if (cen_e & cs_lat & rnw) pending <= 0;
	if (latch_wr) begin latch <= latch_d; pending <= 1; end
	if (reset) begin pending <= 0; latch <= 0; end
end

reg [7:0] din;
always @(posedge clk) if (cen_d) din <= a[15] ? prg_q : cs_ram ? ram_q : cs_lat ? latch : cs_ym ? ym_q : 8'h00;

mc6809is cpu
(
	.clk(clk), .cen_E(cen_e), .cen_Q(cen_q), .D(din), .DOut(dout), .ADDR(a), .RnW(rnw),
	.BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(opl_irq_n), .nFIRQ(1'b1), .nNMI(~pending), .nHALT(1'b1), .nRESET(~cpu_reset), .nDMABREQ(1'b1)
);

rom #(15) prg (.clk(clk), .we(rom_wr), .waddr(rom_addr), .din(rom_data), .addr(a[14:0]), .dout(prg_q));
rom #(13) ram (.clk(clk), .we(cen_e & cs_ram & ~rnw), .waddr(a[12:0]), .din(dout), .addr(a[12:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

// held for the second half of a write cycle
reg [7:0] chip_d;
reg       chip_a, ym_n = 1, opl_n = 1;
always @(posedge clk) begin
	if (cen_d) begin chip_d <= dout; chip_a <= a[0]; ym_n <= ~cs_ym | rnw; opl_n <= ~cs_opl | rnw; end
	if (cen_e | cpu_reset) begin ym_n <= 1; opl_n <= 1; end
end

wire signed [15:0] fm, opl;
wire         [7:0] psg_a, psg_b, psg_c;
jt03 ym2203
(
	.rst(reset), .clk(clk), .cen(ce_ym), .din(chip_d), .addr(ym_n ? a[0] : chip_a), .cs_n(ym_n), .wr_n(ym_n),
	.dout(ym_q), .irq_n(), .IOA_in(8'hff), .IOB_in(8'hff), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(psg_a), .psg_B(psg_b), .psg_C(psg_c), .fm_snd(fm), .psg_snd(), .snd(), .snd_sample(), .debug_view()
);

jtopl #(.OPL_TYPE(1)) ym3526
(
	.rst(reset), .clk(clk), .cen(ce_opl), .din(chip_d), .addr(chip_a), .cs_n(opl_n), .wr_n(opl_n),
	.dout(), .irq_n(opl_irq_n), .snd(opl), .sample()
);

////////////////////   MIX   ////////////////////

// Levels as in MAME, the ones of the board are not known
wire         [9:0] psg = psg_a + psg_b + psg_c;
wire signed [17:0] sum = {{2{opl[15]}}, opl} + {{3{fm[15]}}, fm[15:1]} + $signed({5'd0, psg, 3'd0});
always @(posedge clk) audio <= pause ? 16'sd0 : (sum > 18'sd32767) ? 16'sh7FFF : (sum < -18'sd32768) ? 16'sh8000 : sum[15:0];

endmodule
