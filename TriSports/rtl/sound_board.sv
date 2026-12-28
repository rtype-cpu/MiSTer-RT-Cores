//============================================================================
//  Williams D-11581 music and speech board: 6809E 2 MHz, 2 KB of RAM, YM2151,
//  6821, HC-55516 and an 8 bit converter
//
//  clk is 40 MHz. The program ROM is outside: rom_req asks for one byte in each
//  processor cycle, it must be there 15 clocks later.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_board
(
	input                    clk,
	input                    rst,          // the reset line of the main board
	input                    run,
	input              [7:0] data,
	input                    strobe,       // CB1
	input                    cb2,

	output reg               rom_req,
	output            [17:0] rom_a,        // 00000 U4, 10000 U19, 20000 U20
	input              [7:0] rom_d,

	output reg signed [15:0] audio
);

// ------------------------------------------------------------------ 6809
reg  [4:0] div;
wire       cen_e = run & div == 5'd19;
wire       cen_q = run & div == 5'd14;
always @(posedge clk) if (run) div <= div == 5'd19 ? 5'd0 : div + 1'd1;

reg  [5:0] rcnt = 0;
wire       nres = rcnt[5];
always @(posedge clk) if (rst) rcnt <= 0; else if (cen_e & ~nres) rcnt <= rcnt + 1'd1;

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        rnw, irqa, irqb;
mc6809is cpu
(
	.clk(clk), .cen_E(cen_e), .cen_Q(cen_q), .D(din), .DOut(dout), .ADDR(a), .RnW(rnw), .BS(), .BA(),
	.nIRQ(1'b1), .nFIRQ(~irqa), .nNMI(~irqb), .AVMA(), .BUSY(), .LIC(), .nHALT(1'b1), .nRESET(nres), .nDMABREQ(1'b1), .RegData()
);
wire wr = cen_e & ~rnw & nres;

reg [7:0] ram[0:2047];
reg [7:0] ram_q;
always @(posedge clk) begin
	if (wr & a[15:13] == 0) ram[a[10:0]] <= dout;
	ram_q <= ram[a[10:0]];
end

reg [3:0] bank;                              // A16, A15, chip
always @(posedge clk) begin
	if (wr & a[15:11] == 5'b01111) bank <= dout[3:0];
	if (~nres) bank <= 0;
	rom_req <= run & div == 5'd2 & a[15] & nres;
end
assign rom_a = {bank[1:0], bank[1:0] == 2 ? 1'b0 : bank[2], a[14:0]};

wire [7:0] pia_q, pa, ym_q;
wire       ca2, ym_irq_n;
pia6821 pia
(
	.clk(clk), .cen(cen_e), .rst(~nres), .cs(a[15:13] == 3'b010), .we(~rnw), .rs(a[1:0]), .din(dout), .dout(pia_q),
	.pa_i(8'hFF), .pa_o(pa), .ca1(ym_irq_n), .ca2_i(1'b1), .ca2_o(ca2),
	.pb_i(data), .pb_o(), .cb1(strobe), .cb2_i(cb2), .cb2_o(),
	.irqa(irqa), .irqb(irqb)
);

always @(posedge clk) case (a[15:13])
	3'b000:  din <= ram_q;
	3'b001:  din <= ym_q;
	3'b010:  din <= pia_q;
	3'b011:  din <= 8'hFF;
	default: din <= &bank[1:0] ? 8'hFF : rom_d;
endcase

// ------------------------------------------------------------------ YM2151, 3.579545 MHz
reg [22:0] acc;                              // 40 MHz * 750674 / 2^23
wire [23:0] acc_n = acc + 24'd750674;
reg  cen, cen2, tog;
always @(posedge clk) begin
	cen <= 0; cen2 <= 0;
	if (run) begin
		acc <= acc_n[22:0]; cen <= acc_n[23];
		if (acc_n[23]) begin tog <= ~tog; cen2 <= tog; end
	end
end
wire signed [15:0] yl, yr;
wire ym_cs = a[15:13] == 3'b001 & nres;
jt51 ym
(
	.rst(~nres | ~ca2), .clk(clk), .cen(cen), .cen_p1(cen2), .cs_n(~ym_cs), .wr_n(~(wr & ym_cs)), .a0(a[0]), .din(dout), .dout(ym_q),
	.ct1(), .ct2(), .irq_n(ym_irq_n), .sample(), .left(), .right(), .xleft(yl), .xright(yr)
);

// ------------------------------------------------------------------ speech: 6800 takes the bit and lowers the clock, 6000 raises it
reg  digit, cvclk;
wire cv_up = wr & a[15:11] == 5'b01100, cv_dn = wr & a[15:11] == 5'b01101;
wire signed [15:0] cvsd;
always @(posedge clk) begin
	if (cv_up) cvclk <= 1;
	if (cv_dn) begin cvclk <= 0; digit <= dout[0]; end
	if (~nres) begin cvclk <= 0; digit <= 0; end
end
hc55516 speech (.clk(clk), .reset(~nres), .rise(cv_up & ~cvclk), .fall(cv_dn & cvclk), .din(cv_dn ? dout[0] : digit), .fz_n(1'b1), .sound(cvsd));

// ------------------------------------------------------------------ the two speech filters, 78125 samples/s, and the mixer
// first: 2411 Hz, first order, gain -4.19; second: 3330 Hz, Q 0.70, gain -1.
// Shares of the mixer: speech 0.34 behind its filters, converter 0.13, each side of the YM2151 0.085
// (all times 0.75 so that the sum fits)
reg   [8:0] sdiv;
reg signed [23:0] f1, x1, f2, g1, g2, h1;      // 1/16 of a step
reg signed [23:0] ma;
reg signed [18:0] mb;
reg signed [42:0] acc_f;
wire signed [42:0] prod = ma * mb;
wire signed [23:0] res = 24'((acc_f + 43'sd32768) >>> 16);
reg signed [21:0] dc;
// the port's pins are high until the program has set it up: silent until then, so that a reset makes no pop
reg live;
always @(posedge clk) if (~nres) live <= 0; else if (wr & a[15:13] == 3'b010 & a[1:0] == 0) live <= 1;
wire signed [21:0] dac = {1'b0, live ? pa : 8'd0, 13'd0};
wire signed [21:0] dac_ac = dac - dc;
reg signed [42:0] pr;
wire signed [23:0] xin = {{4{cvsd[15]}}, cvsd, 4'd0};
wire signed [23:0] ym_sum = {{4{yl[15]}}, yl, 4'd0} + {{4{yr[15]}}, yr, 4'd0};
wire signed [26:0] mixed = 27'(acc_f >>> 20);
always @(posedge clk) begin
	sdiv <= sdiv + 1'd1;
	pr <= prod;
	// two clocks after the operands the product is there
	if (!sdiv[8]) case (sdiv[7:4])
		0:  begin ma <= xin + x1; mb <= 19'sd24318;  if (&sdiv[3:0]) begin acc_f <= pr; x1 <= xin; end end
		1:  begin ma <= f1;       mb <= 19'sd53917;  if (&sdiv[3:0]) acc_f <= acc_f + pr; end
		2:  if (&sdiv[3:0]) begin h1 <= f1; f1 <= res; end
		// second filter: g1, g2 hold its two last results, h1 and f2 its two last inputs
		3:  begin ma <= f1 + (h1 <<< 1) + f2; mb <= 19'sd982; if (&sdiv[3:0]) begin acc_f <= pr; f2 <= h1; end end
		4:  begin ma <= g1;       mb <= 19'sd106275; if (&sdiv[3:0]) acc_f <= acc_f + pr; end
		5:  begin ma <= g2;       mb <= -19'sd44667; if (&sdiv[3:0]) acc_f <= acc_f + pr; end
		6:  if (&sdiv[3:0]) begin g2 <= g1; g1 <= res; end
		7:  begin ma <= g1;       mb <= 19'sd16692;  if (&sdiv[3:0]) acc_f <= pr; end
		8:  begin ma <= ym_sum; mb <= 19'sd4165; if (&sdiv[3:0]) acc_f <= acc_f + pr; end
		9:  begin ma <= 24'(dac_ac >>> 5); mb <= 19'sd102564; if (&sdiv[3:0]) acc_f <= acc_f + pr; end
		10: if (&sdiv[3:0]) begin
			audio <= mixed > 32767 ? 16'sd32767 : mixed < -32768 ? -16'sd32768 : 16'(mixed);
			dc <= dc + (dac_ac >>> 14);
		end
		default: ;
	endcase
	if (rst) begin f1 <= 0; x1 <= 0; f2 <= 0; g1 <= 0; g2 <= 0; h1 <= 0; dc <= 22'sd0; audio <= 0; end
end
endmodule
