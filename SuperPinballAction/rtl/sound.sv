//============================================================================
//  Super Pinball Action sound: Z80 and YM3812 at 4 MHz, MSM6295 at 1 MHz
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,         // 45.312 MHz
	input             reset,
	input             pause,

	input             latch_wr,
	input       [7:0] latch_d,

	input             prg_wr,
	input      [15:0] prg_addr,
	input       [7:0] prg_data,

	output            rom_req,     // samples
	output     [17:3] rom_addr,
	input      [63:0] rom_q,
	input             rom_ok,

	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 8 MHz = 125 / 708 of the clock, taken in turns as the two halves of 4 MHz
reg  [9:0] frac = 0;
reg        phase = 0, ce_p = 0, ce_n = 0;
reg  [1:0] div = 0;
reg        ce_oki = 0;
always @(posedge clk) begin
	ce_p <= 0; ce_n <= 0; ce_oki <= 0;
	if (~pause) begin
		frac <= frac + 10'd125;
		if (frac >= 10'd583) begin
			frac <= frac - 10'd583;
			phase <= ~phase;
			ce_p <= ~phase; ce_n <= phase;
			if (phase) begin div <= div + 1'd1; ce_oki <= (div == 0); end
		end
	end
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, oki_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, ym_irq_n;
wire        mem_wr  = ~mreq_n & ~wr_n;
wire        cs_ram  = (a[15:11] == 5'b11110);
wire        cs_oki  = (a == 16'hF800);
wire        cs_ym   = (a[15:1] == 15'h7C08);
wire        rd_cmd  = ~mreq_n & ~rd_n & (a == 16'hFC20);

reg   [7:0] latch = 0;
reg         pending = 0, oki_old = 0;
always @(posedge clk) begin
	oki_old <= mem_wr & cs_oki;
	if (rd_cmd) pending <= 0;
	if (latch_wr) begin latch <= latch_d; pending <= 1; end
	if (reset) begin pending <= 0; latch <= 0; end
end

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n)                 din = 8'hFF;
	else if (a[15:12] != 4'hF)   din = prg_q;
	else if (cs_ram)             din = ram_q;
	else if (cs_oki)             din = oki_q;
	else if (a == 16'hFC20)      din = latch;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(ym_irq_n), .NMI_n(~pending), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

ram1 #(16, 8, 61440) prg (.clk(clk), .we(prg_wr & (prg_addr[15:12] != 4'hF)), .waddr(prg_addr), .din(prg_data), .addr(a), .dout(prg_q));
ram1 #(11) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

wire               wr_ym = mem_wr & cs_ym;
wire signed [15:0] fm, voice;
jtopl #(.OPL_TYPE(2)) ym3812
(
	.rst(reset), .clk(clk), .cen(ce_p), .din(dout), .addr(a[0]),
	.cs_n(~wr_ym), .wr_n(~wr_ym | reset), .dout(), .irq_n(ym_irq_n), .snd(fm), .sample()
);

oki6295 oki
(
	.clk(clk), .reset(reset), .cen(ce_oki), .wr(mem_wr & cs_oki & ~oki_old), .din(dout), .dout(oki_q),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok), .audio(voice)
);

////////////////////   MIX   ////////////////////

// The mix of the board is not known; this is the one MAME uses.
wire signed [17:0] sum = 18'(fm) + 18'(voice >>> 1);
always @(posedge clk) audio <= (sum > 18'sd32767) ? 16'sh7FFF : (sum < -18'sd32768) ? 16'sh8000 : sum[15:0];

endmodule
