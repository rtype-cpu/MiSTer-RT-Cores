//============================================================================
//  Bandit sound: 6502 and YM2203 at 1.5 MHz, YM3812 at 3 MHz, MSM6295 at 1 MHz
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	input             latch_wr,
	input       [7:0] latch_d,

	input             prg_wr,
	input      [14:0] prg_addr,
	input       [7:0] prg_data,

	output            rom_req,     // samples
	output     [17:3] rom_addr,
	input      [63:0] rom_q,
	input             rom_ok,

	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

reg  [4:0] div = 0;
reg  [5:0] div_oki = 0;
reg        ce_cpu = 0, ce_opl = 0, ce_opn = 0, ce_oki = 0;
always @(posedge clk) begin
	ce_cpu <= 0; ce_opl <= 0; ce_opn <= 0; ce_oki <= 0;
	if (~pause) begin
		div <= div + 1'd1;
		div_oki <= (div_oki == 6'd47) ? 6'd0 : div_oki + 1'd1;
		ce_cpu <= (div == 5'd31);
		ce_opn <= (div == 5'd15);
		ce_opl <= (div[3:0] == 4'd7);
		ce_oki <= (div_oki == 0);
	end
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, opn_q, oki_q;
wire        we, opn_irq_n, opl_irq_n;
wire        cs_ram = (a[15:11] == 5'd0);
wire        cs_opn = (a[15:11] == 5'd1);
wire        cs_opl = (a[15:11] == 5'd2);
wire        cs_cmd = (a[15:11] == 5'd6);
wire        cs_oki = (a[15:11] == 5'd7);
wire        rd_cmd = cs_cmd & ~we & ce_cpu;

reg   [7:0] latch = 0;
reg         pending = 0;
always @(posedge clk) begin
	if (rd_cmd) pending <= 0;
	if (latch_wr) begin latch <= latch_d; pending <= 1; end
	if (reset) begin pending <= 0; latch <= 0; end
end

wire [7:0] din = a[15] ? prg_q : cs_ram ? ram_q : cs_opn ? opn_q : cs_cmd ? latch : cs_oki ? oki_q : 8'hFF;

cpu6502 cpu
(
	.clk(clk), .ce(ce_cpu), .reset(reset), .irq_n(opn_irq_n & opl_irq_n), .nmi_n(~pending),
	.addr(a), .din(din), .dout(dout), .we(we), .sync()
);

ram1 #(15) prg (.clk(clk), .we(prg_wr), .waddr(prg_addr), .din(prg_data), .addr(a[14:0]), .dout(prg_q));
ram1 #(11) ram (.clk(clk), .we(we & cs_ram & ce_cpu), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

// writes in the second half of the cycle
wire               half = div[4] & ~pause;
wire         [7:0] sa, sb, sc;
wire signed [15:0] fm, opl, voice;
jt03 ym2203
(
	.rst(reset), .clk(clk), .cen(ce_opn), .din(dout), .addr(a[0]), .cs_n(~cs_opn), .wr_n(~(we & cs_opn & half)),
	.dout(opn_q), .irq_n(opn_irq_n), .IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(sa), .psg_B(sb), .psg_C(sc), .fm_snd(fm), .psg_snd(), .snd(), .snd_sample(), .debug_view()
);

jtopl #(.OPL_TYPE(2)) ym3812
(
	.rst(reset), .clk(clk), .cen(ce_opl), .din(dout), .addr(a[0]),
	.cs_n(~(we & cs_opl & half)), .wr_n(~(we & cs_opl & half)), .dout(), .irq_n(opl_irq_n), .snd(opl), .sample()
);

oki6295 oki
(
	.clk(clk), .reset(reset), .cen(ce_oki), .wr(we & cs_oki & ce_cpu), .din(dout), .dout(oki_q),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok), .audio(voice)
);

////////////////////   MIX   ////////////////////

// The voice chip only gives 7576 values a second. Two filters of 3.7 kHz one after the
// other take the steps away, close to what MAME does.
reg         [5:0] fdiv = 0;
reg signed [21:0] f1 = 0, f2 = 0;                      // 6 bits after the point
wire signed [22:0] e1 = 23'($signed({voice, 6'd0})) - 23'(f1), e2 = 23'(f1) - 23'(f2);
always @(posedge clk) begin
	fdiv <= fdiv + 1'd1;
	if (fdiv == 0) begin f1 <= 22'(23'(f1) + (e1 >>> 5)); f2 <= 22'(23'(f2) + (e2 >>> 5)); end
	if (reset) begin f1 <= 0; f2 <= 0; end
end
wire signed [15:0] voice_f = f2[21:6];

wire  [9:0] ssg = {2'd0, sa} + {2'd0, sb} + {2'd0, sc};
reg signed [23:0] sum;
always @(posedge clk) begin
	sum   <= 24'(fm) * 24'sd41 + 24'(opl) * 24'sd41 + 24'(voice_f) * 24'sd92 + $signed({1'b0, ssg, 13'd0});
	audio <= (sum > 24'sd4194303) ? 16'sh7FFF : (sum < -24'sd4194304) ? 16'sh8000 : sum[22:7];
end

endmodule
