//============================================================================
//  Counter Steer sound: 6502 at 1.5 MHz, two YM2149 at 1.5 MHz, DAC on port A
//  of the first one
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound #(parameter SHORT = 0)
(
	input             clk,
	input             reset,
	input             pause,
	input             nmi,           // its rising edge, about 960 a second

	input             latch_wr,
	input       [7:0] latch_d,

	input             rom_wr,        // program, E000
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

// 32 clocks (SHORT: 4) for one processor cycle
localparam DW = SHORT ? 2 : 5;
reg [DW-1:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
wire ce_d = (div == (1 << (DW - 1))) & ~pause;     // the memory has answered
wire ce   = &div & ~pause;

reg cpu_reset = 1;
always @(posedge clk) if (reset) cpu_reset <= 1; else if (&div) cpu_reset <= 0;

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q;
wire        we;
wire        cs_ram = (a[15:9] == 7'd0);
wire        cs_lat = (a[15:12] == 4'hA);

// A command interrupts until the program has read it
reg  [7:0] latch = 0;
reg        pending = 0, nmi_off = 0;
always @(posedge clk) begin
	if (ce & cs_lat & ~we) pending <= 0;
	if (ce & we & (a[15:12] == 4'hD)) nmi_off <= dout[7];
	if (latch_wr) begin latch <= latch_d; pending <= 1; end
	if (reset) begin pending <= 0; nmi_off <= 0; latch <= 0; end
end

// no edge while it is switched off
reg nmi_old = 0, nmi_req = 0;
always @(posedge clk) if (~pause) begin
	nmi_old <= nmi;
	if (ce) nmi_req <= 0;
	if (nmi & ~nmi_old & ~nmi_off) nmi_req <= 1;
	if (reset) nmi_req <= 0;
end

reg [7:0] din;
always @(posedge clk) if (ce_d) din <= (&a[15:13]) ? prg_q : cs_ram ? ram_q : cs_lat ? latch : 8'h00;

cpu6502 cpu (.clk(clk), .ce(ce), .reset(cpu_reset), .irq_n(~pending), .nmi_n(~nmi_req), .addr(a), .din(din), .dout(dout), .we(we), .sync());

rom #(13) prg (.clk(clk), .we(rom_wr), .waddr(rom_addr), .din(rom_data), .addr(a[12:0]), .dout(prg_q));
rom #(9)  ram (.clk(clk), .we(ce & cs_ram & we), .waddr(a[8:0]), .din(dout), .addr(a[8:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

// 2000 and 6000 data, 4000 and 8000 number of the register
reg  [7:0] chip_d;
reg  [1:0] chip_wr = 0;
reg        chip_a = 0;
always @(posedge clk) begin
	chip_d  <= dout;
	chip_a  <= (a[15:12] == 4'h4) | (a[15:12] == 4'h8);
	chip_wr <= {ce & we & (a[15:12] == 4'h6 || a[15:12] == 4'h8), ce & we & (a[15:12] == 4'h2 || a[15:12] == 4'h4)};
end

wire [7:0] ch[0:5], port_a;
jt49_bus #(.COMP(7), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(~reset), .clk(clk), .clk_en(ce), .bdir(chip_wr[0]), .bc1(chip_wr[0] & chip_a), .din(chip_d), .sel(1'b1),
	.dout(), .sound(), .A(ch[0]), .B(ch[1]), .C(ch[2]), .sample(),
	.IOA_in(8'hff), .IOA_out(port_a), .IOA_oe(), .IOB_in(8'hff), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(7), .MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(~reset), .clk(clk), .clk_en(ce), .bdir(chip_wr[1]), .bc1(chip_wr[1] & chip_a), .din(chip_d), .sel(1'b1),
	.dout(), .sound(), .A(ch[3]), .B(ch[4]), .C(ch[5]), .sample(),
	.IOA_in(8'hff), .IOA_out(), .IOA_oe(), .IOB_in(8'hff), .IOB_out(), .IOB_oe()
);

////////////////////   MIX   ////////////////////

// The balance of the chips and the DAC is MAME's, the board's is not known.
reg  [10:0] psg;
reg  [15:0] sum;
always @(posedge clk) begin
	psg <= ch[0] + ch[1] + ch[2] + ch[3] + ch[4] + ch[5];
	sum <= {psg, 5'd0} + {2'd0, port_a, 6'd0};
end

// Takes the constant part away (about 5 Hz), as the capacitor on a board does
reg         [9:0] t = 0;
reg signed [27:0] low = 0;
wire signed [16:0] diff = $signed({1'b0, sum}) - $signed(low[27:11]);
always @(posedge clk) begin
	t <= t + 1'd1;
	if (t == 0) low <= low + diff;
	audio <= pause ? 16'sd0 : (diff > 17'sd32767) ? 16'sh7FFF : (diff < -17'sd32768) ? 16'sh8000 : diff[15:0];
end

endmodule
