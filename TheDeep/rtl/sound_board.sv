//============================================================================
//  The Deep, sound: R65C02 at 1.5 MHz and YM2203 at 3 MHz
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_board
(
	input             clk,          // 48 MHz
	input             step_clk,     // the same, see board.sv
	input             bus_clk,
	input             reset,
	input             ce_cpu,       // 6 MHz, four per cycle
	input             ce_ym,        // 3 MHz

	input             code_wr,
	input       [7:0] code,

	input             rom_wr,
	input      [14:0] dl_a,
	input       [7:0] dl_d,

	output reg signed [15:0] audio
);

wire [15:0] a;
wire  [7:0] cpu_do, rom_q, ram_q, ym_q;
wire        wr, rd, ym_irq_n;
reg   [7:0] cpu_di;
reg         nmi = 0;

reg   [7:0] latch;
reg         waiting = 0;            // NMI until the program reads the code
wire        latch_rd = rd && (a == 16'h3000);
reg         latch_rd_old = 0;
always @(posedge clk) begin
	latch_rd_old <= latch_rd;
	if (latch_rd_old && !latch_rd) waiting <= 0;
	if (code_wr) begin latch <= code; waiting <= 1; end
	if (reset) waiting <= 0;
end

jt65c02 cpu
(
	.rst(reset), .clk(step_clk), .cen(ce_cpu), .irq(~ym_irq_n), .nmi(nmi), .opdec(1'b0),
	.wr(wr), .rd(rd), .fetch(), .addr(a), .din(cpu_di), .dout(cpu_do)
);

sdpram #(15) rom (.clk(clk), .we(rom_wr), .wa(dl_a), .wd(dl_d), .ra(a[14:0]), .rd(rom_q));
sdpram #(11) ram (.clk(clk), .we(wr && a[15:11] == 0), .wa(a[10:0]), .wd(cpu_do), .ra(a[10:0]), .rd(ram_q));

wire ym_cs = (a[15:1] == 15'h0400);
always @(posedge bus_clk) nmi <= waiting;
always @(posedge bus_clk)
	cpu_di <= a[15] ? rom_q : (a[15:11] == 0) ? ram_q : (a == 16'h3000) ? latch : ym_cs ? ym_q : 8'hFF;

wire signed [15:0] fm;
wire         [9:0] psg;
jt03 ym
(
	.rst(reset), .clk(step_clk), .cen(ce_ym), .din(cpu_do), .addr(a[0]), .cs_n(~ym_cs), .wr_n(~wr), .dout(ym_q), .irq_n(ym_irq_n),
	.IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm), .psg_snd(psg), .snd(), .snd_sample(), .debug_view()
);

// The part from the PSG is always positive: a 7 Hz high pass takes the level out
// one channel of the PSG at its loudest is twice one FM voice, as in MAME
wire signed [16:0] psg_in = $signed({1'b0, psg, 6'd0});
reg  signed [32:0] level = 0;
wire signed [17:0] psg_ac = psg_in - $signed(level[32:16]);
always @(posedge clk) if (ce_ym) level <= level + psg_ac;

wire signed [17:0] sum = $signed(fm) + psg_ac;

// The effects use tones of 93.75 kHz as a way to get plain noise. The mean of
// 32 samples takes them out, or they would come back as whistles further on.
reg         [4:0] n = 0;
reg signed [22:0] total = 0;
wire signed [22:0] total_now = total + sum;
wire signed [17:0] mean = total_now[22:5];
always @(posedge clk) if (ce_ym) begin
	n <= n + 1'd1;
	total <= &n ? 23'sd0 : total_now;
	if (&n) audio <= (mean[17:15] == 3'b000 || mean[17:15] == 3'b111) ? mean[15:0] : {mean[17], {15{~mean[17]}}};
end

endmodule
