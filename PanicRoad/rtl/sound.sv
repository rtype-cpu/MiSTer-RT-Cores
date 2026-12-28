//============================================================================
//  Sound and coins: Toshiba T5182 (a Z80 with 8 kbyte ROM and 2 kbyte RAM),
//  its program ROM, the RAM shared with the main processor, YM2151
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module sound
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	// main processor
	input       [6:0] main_a,      // d200-d2fe, even addresses
	input       [7:0] main_din,
	input             main_we,
	output      [7:0] main_q,
	input             main_irq,    // write to d000, one clock
	input             main_take,   // write to d002: uses the shared RAM
	input             main_free,   // write to d006: no more
	output reg        busy = 0,    // d004: the sound processor uses the shared RAM

	input       [7:0] in_coin,     // port 30

	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

// 14.318181 MHz / 4 = 48 MHz * 105 / 1408, two steps for each clock
reg  [10:0] acc = 0;
reg         phase = 0, half = 0;
`ifdef SIM24
wire [11:0] acc_n = acc + 11'd420;
`else
wire [11:0] acc_n = acc + 11'd210;
`endif
wire        step  = (acc_n >= 12'd1408) & ~pause;
always @(posedge clk) if (~pause) begin
	acc <= step ? acc_n - 12'd1408 : acc_n[10:0];
	if (step) phase <= ~phase;
	if (step & phase) half <= ~half;
end
wire ce_n = step & ~phase, ce_p = step & phase, ce_p1 = ce_p & half;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg   [7:0] din;
wire        irq;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

wire mem_wr = ~mreq_n & ~wr_n;
wire io_w   = ~iorq_n & ~wr_n;
reg  io_old = 0;
wire iw     = io_w & ~io_old;      // one clock
always @(posedge clk) io_old <= io_w;

wire [7:0] rom0_q, rom1_q, ram_q, sh_q, ym_q;
sdpram #(13) rom0 (.clk(clk), .we(rom_wr && rom_addr[19:13] == 7'b1110_010), .waddr(rom_addr[12:0]), .d(rom_data), .raddr(a[12:0]), .q(rom0_q));   // E4000
sdpram #(15) rom1 (.clk(clk), .we(rom_wr && rom_addr[19:15] == 5'b1101_0), .waddr(rom_addr[14:0]), .d(rom_data), .raddr(a[14:0]), .q(rom1_q));     // D0000
dpram  #(11) ram  (.clk(clk), .we_a(mem_wr && a[15:13] == 3'b001), .addr_a(a[10:0]), .d_a(dout), .q_a(ram_q), .addr_b(11'd0), .q_b());
tdpram #(8)  shared (.clk(clk), .we_a(mem_wr && a[15:14] == 2'b01), .addr_a(a[7:0]), .d_a(dout), .q_a(sh_q),
	.we_b(main_we), .addr_b({1'b0, main_a}), .d_b(main_din), .q_b(main_q));

////////////////////   LINK   ////////////////////

// Interrupt: the timer of the YM2151 until it is acknowledged and gone, or a call of the main processor
reg  ym_irq = 0, main_call = 0, main_uses = 0, ym_old = 0;
wire ym_irq_n;
assign irq = ym_irq | ~ym_irq_n | main_call;
always @(posedge clk) begin
	ym_old <= ~ym_irq_n;
	if (iw) case (a[7:0])
		8'h10: busy <= 1;
		8'h11: busy <= 0;
		8'h12: ym_irq <= 0;
		8'h13: main_call <= 0;
		default: ;                                 // 40 ROM bank (not on this board), 50 result of the self test
	endcase
	if (~ym_irq_n & ~ym_old) ym_irq <= 1;
	if (main_irq) main_call <= 1;
	if (main_take) main_uses <= 1;
	if (main_free) main_uses <= 0;
	if (reset) {ym_irq, main_call, main_uses, busy} <= 0;
end

always @* begin
	din = 8'h00;
	if (~iorq_n) case (a[7:0])
		8'h00, 8'h01: din = ym_q;
		8'h20: din = {6'd0, main_call, main_uses};
		8'h30: din = in_coin;
		default: din = m1_n ? 8'h00 : 8'hFF;       // interrupt acknowledge: RST 38
	endcase
	else case (a[15:13])
		3'b000: din = rom0_q;
		3'b001: din = ram_q;
		3'b010, 3'b011: din = sh_q;
		default: din = rom1_q;
	endcase
	if (~iorq_n & ~m1_n) din = 8'hFF;
end

////////////////////   YM2151   ////////////////////

// The chip looks at its pins only with ce_p1, so a write is held until then
reg       yw = 0, ya;
reg [7:0] yd;
always @(posedge clk) begin
	if (ce_p1) yw <= 0;
	if (iw && a[7:1] == 0) begin yw <= 1; ya <= a[0]; yd <= dout; end
	if (reset) yw <= 0;
end

wire signed [15:0] left, right;
jt51 ym
(
	.rst(reset), .clk(clk), .cen(ce_p), .cen_p1(ce_p1), .cs_n(~yw), .wr_n(1'b0), .a0(ya), .din(yd), .dout(ym_q),
	.ct1(), .ct2(), .irq_n(ym_irq_n), .sample(), .left(), .right(), .xleft(left), .xright(right)
);

// both channels go to one speaker
wire signed [16:0] mix = left + right;
always @(posedge clk) audio <= pause ? 16'sd0 : mix[16] != mix[15] ? {mix[16], {15{~mix[16]}}} : mix[15:0];   // as loud as in MAME, which also cuts the few highest peaks

endmodule
