//============================================================================
//  The Predators: one of the eight sound boards. 6808, 2 KB of RAM, 6821,
//  HC-55516 speech decoder and an 8 bit converter
//
//  cen: 1 MHz E cycle. The program ROM is shared by all boards: rom_a holds
//  from one cen to the next, rom_d must be there before the next cen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_board
(
	input                    clk,
	input                    cen,
	input                    rst,
	input                    cmd_wr,
	input              [7:0] cmd,
	output            [15:0] rom_a,
	input              [7:0] rom_d,
	output reg         [7:0] dac,
	output signed     [15:0] cvsd
);

wire [15:0] a;
wire  [7:0] dout;
wire        we, irqa, irqb;
reg   [7:0] din;
cpu6802 cpu (.clk(clk), .cen(cen), .rst(rst), .irq(irqa | irqb), .nmi(1'b0), .din(din), .addr(a), .dout(dout), .we(we), .sync(), .pc_o());

reg [7:0] ram[0:2047];
reg [7:0] ram_q;
wire cs_ram  = a[15:11] == 0;
wire cs_bank = a == 16'h1000;
wire cs_pia  = a[15:2] == 14'h0800;
always @(posedge clk) begin
	if (cen & we & cs_ram) ram[a[10:0]] <= dout;
	ram_q <= ram[a[10:0]];
end

reg bank_hi, bank_lo;
always @(posedge clk) begin
	if (cen & we & cs_bank) begin bank_hi <= dout[0]; bank_lo <= dout[1]; end
	if (rst) begin bank_hi <= 1; bank_lo <= 0; end
end
assign rom_a = {a[14], a[14] ? bank_hi : bank_lo, a[13:0]};

// The command strobes CA1
reg [7:0] cmd_r;
reg [2:0] strobe;
always @(posedge clk) begin
	if (strobe != 0) strobe <= strobe - 1'd1;
	if (cmd_wr) begin cmd_r <= cmd; strobe <= 3'd7; end
	if (rst) begin cmd_r <= 0; strobe <= 0; end
end

wire [7:0] pia_q, pb;
wire       ca2, cb2;
pia6821 pia
(
	.clk(clk), .cen(cen), .rst(rst), .cs(cs_pia), .we(we), .rs(a[1:0]), .din(dout), .dout(pia_q),
	.pa_i(cmd_r), .pa_o(), .ca1(strobe == 0), .ca2_i(1'b1), .ca2_o(ca2),
	.pb_i(8'h00), .pb_o(pb), .cb1(1'b1), .cb2_i(1'b1), .cb2_o(cb2),
	.irqa(irqa), .irqb(irqb)
);

always @* begin
	din = 8'h00;
	if (a[15]) din = rom_d;
	else if (cs_pia) din = pia_q;
	else if (cs_ram) din = ram_q;
end

reg ca2_old;
always @(posedge clk) begin
	ca2_old <= ca2;
	dac <= pb;
end
hc55516 speech (.clk(clk), .reset(rst), .rise(ca2 & ~ca2_old), .fall(~ca2 & ca2_old), .din(cb2), .fz_n(1'b1), .sound(cvsd));

endmodule
