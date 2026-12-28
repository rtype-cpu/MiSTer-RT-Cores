//============================================================================
//  Seibu sound board: Z80, YM2151 and the custom chips SEI80BU (program
//  scrambling) and SEI0100BU (link between the processors, interrupts, coins)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module sound
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	// main processor, de00-de0f
	input       [3:0] main_a,
	input       [7:0] main_din,
	input             main_wr,     // one clock
	output reg  [7:0] main_q,

	input       [7:0] in_coin,     // 4013

	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

// 14.318181 MHz / 4 = 48 MHz * 105 / 1408, two steps for each clock
reg  [10:0] acc = 0;
reg         phase = 0, half = 0;
wire [11:0] acc_n = acc + 11'd210;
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

reg  wr_old = 0, rd_old = 0;
wire mem_wr = ~mreq_n & ~wr_n;
wire wr     = mem_wr & ~wr_old;    // one clock
always @(posedge clk) wr_old <= mem_wr;
wire inta   = ~iorq_n & ~m1_n;
wire io     = (a[15:13] == 3'b010);

wire [7:0] rom0_q, rom1_q, ram_q, ym_q;
sdpram #(13) rom0 (.clk(clk), .we(rom_wr && rom_addr[20:13] == 8'b1_0001_000), .waddr(rom_addr[12:0]), .d(rom_data), .raddr(a[12:0]), .q(rom0_q));   // 110000
sdpram #(15) rom1 (.clk(clk), .we(rom_wr && rom_addr[20:15] == 6'b1_0000_1), .waddr(rom_addr[14:0]), .d(rom_data), .raddr(a[14:0]), .q(rom1_q));     // 108000
dpram  #(11) ram  (.clk(clk), .we_a(mem_wr && a[15:11] == 5'b00100), .addr_a(a[10:0]), .d_a(dout), .q_a(ram_q), .addr_b(11'd0), .q_b());

// The first 8 kbyte are scrambled, in another way for instructions than for data
reg [7:0] s;
wire      op = ~m1_n;
always @* begin
	s = rom0_q;
	if (a[9] & a[8])          s[7] = ~s[7];
	if (a[11] & a[4] & a[1])  s[6] = ~s[6];
	if (op & a[12])           s[5] = ~s[5];
	if (op & ~a[6] & a[1])    s[4] = ~s[4];
	if (op & ~a[12] & a[2])   s[3] = ~s[3];
	if (a[11] & ~a[8] & a[1]) s[2] = ~s[2];
	if (~a[11] & a[9] & a[2]) s[0] = ~s[0];
	if (a[8] & a[4])          s[3:2] = {s[2], s[3]};
	if (op & a[12] & a[9])    s[5:4] = {s[4], s[5]};
	if (op & a[11] & ~a[6])   s[7:6] = {s[6], s[7]};
end

////////////////////   LINK   ////////////////////

reg [7:0] to_snd [0:1], to_main [0:1];
reg       snd_pend = 0, main_pend = 0;
reg       r10_serv = 0, r18_irq = 0, r18_serv = 0;
wire      ym_irq_n;
wire      r10 = ~ym_irq_n & ~r10_serv;
wire      r18 = r18_irq & ~r18_serv;
assign    irq = r10 | r18;
reg       inta_old = 0, vec18 = 0;
always @(posedge clk) begin
	inta_old <= inta;
	if (main_wr) case (main_a)
		4'd0: to_snd[0] <= main_din;
		4'd1: to_snd[1] <= main_din;
		4'd4: r18_irq <= 1;
		4'd2, 4'd6: begin main_pend <= 0; snd_pend <= 1; end
		default: ;
	endcase
	if (wr & io) case (a[4:0])
		5'h00: begin snd_pend <= 0; main_pend <= 1; end
		5'h01, 5'h03: r18_serv <= 0;
		5'h02: r10_serv <= 0;
		5'h18: to_main[0] <= dout;
		5'h19: to_main[1] <= dout;
		default: ;                                            // 1b: coin counters, 07: ROM bank (not on this board)
	endcase
	if (inta & ~inta_old) begin
		vec18 <= r18;
		if (r18) begin r18_irq <= 0; r18_serv <= 1; end
		else r10_serv <= 1;
	end
	if (reset) begin
		{snd_pend, main_pend, r10_serv, r18_irq, r18_serv} <= 0;
		to_snd[0] <= 0; to_snd[1] <= 0; to_main[0] <= 0; to_main[1] <= 0;
	end
end
always @* case (main_a)
	4'd2: main_q = to_main[0];
	4'd3: main_q = to_main[1];
	4'd5: main_q = {7'd0, snd_pend};
	default: main_q = 8'hFF;
endcase

always @* begin
	din = 8'h00;
	if (inta)                         din = (inta_old ? vec18 : r18) ? 8'hDF : 8'hD7;
	else if (a[15])                   din = rom1_q;
	else if (a[15:13] == 0)           din = s;
	else if (a[15:11] == 5'b00100)    din = ram_q;
	else if (io) case (a[4:0])
		5'h08, 5'h09: din = ym_q;
		5'h10: din = to_snd[0];
		5'h11: din = to_snd[1];
		5'h12: din = {7'd0, main_pend};
		5'h13: din = in_coin;
		default: ;
	endcase
end

////////////////////   YM2151   ////////////////////

// The chip looks at its pins only with ce_p1, so a write is held until then
reg       yw = 0, ya;
reg [7:0] yd;
always @(posedge clk) begin
	if (ce_p1) yw <= 0;
	if (wr && io && a[4:1] == 4'b0100) begin yw <= 1; ya <= a[0]; yd <= dout; end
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
always @(posedge clk) audio <= pause ? 16'sd0 : mix[16:1];

endmodule
