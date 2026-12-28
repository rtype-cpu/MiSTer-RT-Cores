//============================================================================
//  Jongbou sound: Z80 at 4 MHz and AY-3-8910 at 2 MHz
//
//  The command comes in through port A of the AY. The interrupt sets the tempo;
//  9600 Hz is MAME's figure, its source on the board is not known.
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

	output reg signed [15:0] audio = 0
);

////////////////////   CLOCKS   ////////////////////

reg  [4:0] div = 0;
reg        ce_p = 0, ce_n = 0, ce_ay = 0;
reg [12:0] tdiv = 0;
reg        tick = 0;
always @(posedge clk) begin
	ce_p <= 0; ce_n <= 0; ce_ay <= 0; tick <= 0;
	if (~pause) begin
		div   <= (div == 5'd23) ? 5'd0 : div + 1'd1;
		ce_p  <= (div == 0) | (div == 12);
		ce_n  <= (div == 6) | (div == 18);
		ce_ay <= (div == 3);
		tdiv  <= (tdiv == 13'd4999) ? 13'd0 : tdiv + 1'd1;
		tick  <= (tdiv == 13'd4999);
	end
	if (reset) begin div <= 0; tdiv <= 0; end
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, ay_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        iack   = ~iorq_n & ~m1_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;

reg         irq = 0;
reg   [7:0] latch = 0;
reg   [3:0] ay_a = 0;
always @(posedge clk) begin
	if (iack) irq <= 0;
	if (tick) irq <= 1;
	if (io_wr & (a[7:0] == 8'h00)) ay_a <= dout[3:0];
	if (io_wr & (a[7:0] == 8'h02)) latch <= 0;
	if (latch_wr) latch <= latch_d;
	if (reset) begin irq <= 0; latch <= 0; ay_a <= 0; end
end

reg [7:0] din;
always @* begin
	din = 8'hFF;
	if (iack) ;
	else if (~iorq_n)              din = (a[7:0] == 8'h01) ? ay_q : 8'h00;
	else if (~a[15])               din = prg_q;
	else if (a[14:10] == 0)        din = ram_q;
	else                           din = 8'h00;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

ram1 #(15) prg (.clk(clk), .we(prg_wr), .waddr(prg_addr), .din(prg_data), .addr(a[14:0]), .dout(prg_q));
ram1 #(10) ram (.clk(clk), .we(mem_wr & (a[15:10] == 6'b100000)), .waddr(a[9:0]), .din(dout), .addr(a[9:0]), .dout(ram_q));

////////////////////   AY-3-8910   ////////////////////

wire       ay_wr = io_wr & (a[7:0] == 8'h01);
wire [9:0] snd;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay       // the levels and 16 envelope steps of the AY-3-8910, 1 kOhm
(
	.rst_n(~reset), .clk(clk), .clk_en(ce_ay), .addr(ay_a), .cs_n(1'b0), .wr_n(~ay_wr), .din(dout), .sel(1'b1), .dout(ay_q),
	.sound(snd), .A(), .B(), .C(), .sample(),
	.IOA_in(latch), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// close to the level of MAME
always @(posedge clk) audio <= {1'b0, snd, 5'd0} + {3'b000, snd, 3'd0};

endmodule
