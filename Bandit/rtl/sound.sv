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

// Filter of the voice chip, from the drawing of the sub board (Data East DE-0293-1,
// sheet 15 of 17): 10K and 0.01 uF, then an amplifier with 10K, 10K, 0.1 uF and
// 150 pF. It is flat up to 4 kHz and falls steeply above. Steps of 0.67 us.
// The filter follows the schematic of a related board, Heavy Barrel; MAME does not model it.
reg         [4:0] fdiv = 0;
reg signed [29:0] f1 = 0, f2 = 0, f3 = 0;              // 13 bits after the point
function automatic signed [29:0] part(input signed [29:0] v, input [16:0] k);     // v * k / 2^18
	logic signed [47:0] p;
	p = v * $signed({1'b0, k});
	return 30'(p >>> 18);
endfunction
wire signed [29:0] f0 = 30'($signed({voice, 13'd0}));
reg signed [29:0] d1, d2, d3;
always @(posedge clk) begin
	fdiv <= fdiv + 1'd1;
	d1 <= part(f0 - f1, 17'd1748) - part(f1 - f2, 17'd1748);          // 0.01 uF
	d3 <= part(f2 - f3, 17'd116508);                                  // 150 pF
	d2 <= part(f1 - f2, 17'd175) - part(f2 - f3, 17'd175) + d3;       // 0.1 uF to the output
	if (fdiv == 0) begin f1 <= f1 + d1; f2 <= f2 + d2; f3 <= f3 + d3; end
	if (reset) begin f1 <= 0; f2 <= 0; f3 <= 0; end
end
wire signed [16:0] voice_f = f3[29:13];

// Each channel of the YM2203's square wave part has its own 10 uF on the board, so
// its constant part is taken out, about 2 Hz.
wire         [9:0] ssg = {2'd0, sa} + {2'd0, sb} + {2'd0, sc};
reg signed  [30:0] ssg_dc = 0;                         // 20 bits after the point
wire signed [30:0] ssg_ac = $signed({1'b0, ssg, 20'd0}) - ssg_dc;
reg signed [23:0] sum;
always @(posedge clk) begin
	if (fdiv == 0) ssg_dc <= ssg_dc + (ssg_ac >>> 17);
	if (reset) ssg_dc <= 0;
	sum   <= 24'(fm) * 24'sd41 + 24'(opl) * 24'sd41 + 24'(voice_f) * 24'sd92 + 24'(ssg_ac >>> 7);
	audio <= (sum > 24'sd4194303) ? 16'sh7FFF : (sum < -24'sd4194304) ? 16'sh8000 : sum[22:7];
end

endmodule
