//============================================================================
//  City Bomber sound: Z80, YM3812, 051649 and 007232, all at 3.579545 MHz
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound #(parameter [22:0] ADD = 23'd715909, FULL = 23'd5529600)   // twice 3.579545 MHz
(
	input             clk,         // 55.296 MHz
	input             reset,
	input             pause,

	input             latch_wr,
	input       [7:0] latch_d,
	input             irq_set,     // one clock

	input             prg_wr,
	input      [14:0] prg_addr,
	input       [7:0] prg_data,

	output            rom_req,     // samples
	output     [18:0] rom_addr,
	input       [7:0] rom_q,
	input             rom_ok,

	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 7.15909 MHz = 715909 / 5529600 of the clock, in turns the two halves of 3.58 MHz
reg [22:0] frac = 0;
reg        phase = 0, ce_p = 0, ce_n = 0;
always @(posedge clk) begin
	ce_p <= 0; ce_n <= 0;
	if (~pause) begin
		frac <= frac + ADD;
		if (frac >= FULL - ADD) begin
			frac <= frac - (FULL - ADD);
			phase <= ~phase;
			ce_p <= ~phase; ce_n <= phase;
		end
	end
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, ym_q, scc_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr  = ~mreq_n & ~wr_n, mem_rd = ~mreq_n & ~rd_n;
wire        cs_ram  = (a[15:12] == 4'h8) & ~a[11];
wire        cs_scc  = (a[15:8] == 8'h98);
wire        cs_ym   = (a[15:12] == 4'hA);
wire        cs_pcm  = (a[15:12] == 4'hB);
wire        cs_bank = (a[15:12] == 4'hC);
wire        cs_cmd  = (a[15:12] == 4'hD);

reg         wr_old = 0, rd_old = 0;
wire        wr1 = mem_wr & ~wr_old, rd1 = mem_rd & ~rd_old;   // one clock in each access
reg   [7:0] latch = 0;
reg   [3:0] bank = 0;
reg         irq = 0;
always @(posedge clk) begin
	wr_old <= mem_wr; rd_old <= mem_rd;
	if (latch_wr) latch <= latch_d;
	if (wr1 & cs_bank) bank <= dout[3:0];
	if (~iorq_n & ~m1_n) irq <= 0;
	if (irq_set) irq <= 1;
	if (reset) begin irq <= 0; bank <= 0; latch <= 0; end
end

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n)      din = 8'hFF;
	else if (~a[15])  din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_scc)  din = scc_q;
	else if (cs_ym)   din = ym_q;
	else if (cs_cmd)  din = latch;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

ram1 #(15) prg (.clk(clk), .we(prg_wr), .waddr(prg_addr), .din(prg_data), .addr(a[14:0]), .dout(prg_q));
ram1 #(11) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

wire signed [15:0] fm;
wire signed [10:0] scc;
wire signed  [6:0] pa, pb;
wire         [7:0] vol;
wire               wr_ym = mem_wr & cs_ym;
jtopl #(.OPL_TYPE(2)) ym3812
(
	.rst(reset), .clk(clk), .cen(ce_p), .din(dout), .addr(a[0]),
	.cs_n(~wr_ym), .wr_n(~wr_ym | reset), .dout(ym_q), .irq_n(), .snd(fm), .sample()
);

k051649 wavetable
(
	.clk(clk), .reset(reset), .cen(ce_p), .wr(wr1 & cs_scc), .addr(a[7:0]), .din(dout), .dout(scc_q), .audio(scc)
);

k007232 pcm
(
	.clk(clk), .reset(reset), .cen(ce_p), .wr(wr1 & cs_pcm), .rd(rd1 & cs_pcm), .addr(a[3:0]), .din(dout), .port(vol),
	.bank(bank), .rom_req(rom_req), .rom_addr(rom_addr), .rom_ok(rom_ok), .rom_q(rom_q), .out_a(pa), .out_b(pb)
);

////////////////////   MIX   ////////////////////

// The mix of the board is not known; this is the one MAME uses: 1, 0.38, 0.30
reg signed [11:0] va, vb;
reg signed [12:0] vs;
reg signed [23:0] ms, mp;
reg signed [18:0] sum;
always @(posedge clk) begin
	va <= pa * $signed({1'b0, vol[7:4]});
	vb <= pb * $signed({1'b0, vol[3:0]});
	vs <= va + vb;
	mp <= vs * 24'sd653;
	ms <= scc * 24'sd778;
	sum <= 19'(fm) + 19'(mp >>> 6) + 19'(ms >>> 6);
	audio <= (sum > 19'sd32767) ? 16'sh7FFF : (sum < -19'sd32768) ? 16'sh8000 : sum[15:0];
end

endmodule
