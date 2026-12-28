//============================================================================
//  Mighty Guy sound: Z80 at 2.5 MHz (20 MHz / 8), YM3526 at 4 MHz, 1412M2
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

	input             rom_wr,      // program, 4000
	input             prot_wr,     // 1412M2, 8000
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 5 MHz: 5 out of 48 clocks, taken in turns as the two halves of 2.5 MHz
reg  [5:0] frac = 0;
reg        phase = 0, ce_p = 0, ce_n = 0;
reg  [3:0] div = 0;
reg        ce_ym = 0;
always @(posedge clk) begin
	ce_p <= 0; ce_n <= 0; ce_ym <= 0;
	if (~pause) begin
		frac <= frac + 6'd5;
		if (frac >= 6'd43) begin
			frac <= frac - 6'd43;
			phase <= ~phase;
			ce_p <= ~phase; ce_n <= phase;
		end
		div <= (div == 4'd11) ? 4'd0 : div + 1'd1;
		ce_ym <= (div == 4'd11);
	end
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, prot_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;
wire        cs_latch = ~mreq_n & (a == 16'h8000) & (~rd_n | ~wr_n);

reg   [7:0] latch = 0;
reg         pending = 0;
always @(posedge clk) begin
	if (cs_latch) pending <= 0;                      // 8000: the command was taken
	if (latch_wr) begin latch <= latch_d; pending <= 1; end
	if (reset) begin pending <= 0; latch <= 0; end
end

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n) begin
		if (m1_n && a[7:0] == 8'h03) din = prot_q;
		if (m1_n && a[7:0] == 8'h06) din = {latch[6:0], 1'b0};
		if (~m1_n) din = 8'hFF;
	end
	else if (a[15:14] == 2'b00)    din = prg_q;
	else if (a == 16'h8000)        din = latch;
	else if (a[15:11] == 5'b11000) din = ram_q;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~pending), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(14) prg (.clk(clk), .we(rom_wr), .waddr(rom_addr[13:0]), .din(rom_data), .addr(a[13:0]), .dout(prg_q));
rom #(11) ram (.clk(clk), .we(mem_wr & (a[15:11] == 5'b11000)), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

wire signed [15:0] fm;
jtopl #(.OPL_TYPE(1)) ym3526
(
	.rst(reset), .clk(clk), .cen(ce_ym), .din(dout), .addr(a[0]),
	.cs_n(a[7:1] != 7'd0), .wr_n(~io_wr | reset), .dout(), .irq_n(), .snd(fm), .sample()
);

reg io_wr_d = 0;
always @(posedge clk) io_wr_d <= io_wr;
wire io_wr1 = io_wr & ~io_wr_d;

wire [7:0] dac;
nb1412m2 prot
(
	.clk(clk), .reset(reset), .pause(pause),
	.sel_wr(io_wr1 && a[7:0] == 8'h02), .reg_wr(io_wr1 && a[7:0] == 8'h03), .din(dout), .dout(prot_q),
	.rom_wr(prot_wr), .rom_addr(rom_addr), .rom_data(rom_data), .dac(dac)
);

////////////////////   MIX   ////////////////////

// The samples at full height are half as loud as the full height of the FM sound.
// The real mix of the board is not known; this is the one MAME uses.
wire signed [7:0]  dac_s = {~dac[7], dac[6:0]};
wire signed [17:0] sum = {{2{fm[15]}}, fm} + {{3{dac_s[7]}}, dac_s, 7'd0};
always @(posedge clk) audio <= (sum > 18'sd32767) ? 16'sh7FFF : (sum < -18'sd32768) ? 16'sh8000 : sum[15:0];

endmodule
