//============================================================================
//  Disco Boy sound: Z80 at 5 MHz, YM3812 at 2.5 MHz (or 3.75), MSM5205 at 400 kHz
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,
	input             fm_high,     // 3.75 MHz for the FM chip

	input             latch_wr,
	input       [7:0] latch_d,

	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 10 MHz: 5 out of 24 clocks, taken in turns as the two halves of 5 MHz
reg  [4:0] frac = 0;
reg        phase = 0, ce_p = 0, ce_n = 0;
reg  [6:0] fdiv = 0;
reg        ce_ym = 0;
reg [13:0] vck = 14'd10800;        // 96 x 120 clocks between two samples, the first 720 later
reg        sample = 0;
always @(posedge clk) begin
	ce_p <= 0; ce_n <= 0; ce_ym <= 0; sample <= 0;
	if (~pause) begin
		frac <= frac + 5'd5;
		if (frac >= 5'd19) begin
			frac <= frac - 5'd19;
			phase <= ~phase;
			ce_p <= ~phase; ce_n <= phase;
		end
		fdiv <= fdiv + 7'd5;                           // 5 / 96 or 5 / 64
		if (fdiv >= (fm_high ? 7'd59 : 7'd91)) begin
			fdiv <= fdiv - (fm_high ? 7'd59 : 7'd91);
			ce_ym <= 1;
		end
		vck <= vck - 1'd1;
		if (vck == 0) begin vck <= 14'd11519; sample <= 1; end
	end
	if (reset) begin vck <= 14'd12239; sample <= 0; end
end

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        wr_bank = mem_wr & (a == 16'hE000);
wire        wr_adp  = mem_wr & (a == 16'hE400);
wire        wr_ym   = mem_wr & (a[15:1] == 15'h7600);
wire        rd_cmd  = ~mreq_n & ~rd_n & (a == 16'hF800);

reg   [7:0] latch = 0, adp = 0;
reg   [3:0] bank = 0;                                // 2-0 ROM, 3 stops the samples
reg         pending = 0, toggle = 0;
always @(posedge clk) begin
	if (rd_cmd) pending <= 0;
	if (latch_wr) begin latch <= latch_d; pending <= 1; end
	if (wr_bank) bank <= dout[3:0];
	if (wr_adp)  adp <= dout;
	if (sample)  toggle <= ~toggle;                  // the low half of a byte is played first
	if (reset) begin pending <= 0; latch <= 0; bank <= 0; adp <= 0; toggle <= 0; end
end

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n)                      din = 8'hFF;
	else if (~a[15] | ~a[14])         din = prg_q;
	else if (a == 16'hF800)           din = latch;
	else if (a[15:11] == 5'b11110)    din = ram_q;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~pending), .NMI_n(~toggle), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(17) prg (.clk(clk), .we(rom_wr), .waddr(rom_addr), .din(rom_data), .addr(a[15] ? {bank[2:0], a[13:0]} : {2'b00, a[14:0]}), .dout(prg_q));
rom #(11) ram (.clk(clk), .we(mem_wr & (a[15:11] == 5'b11110)), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

////////////////////   CHIPS   ////////////////////

wire signed [15:0] fm;
jtopl #(.OPL_TYPE(2)) ym3812
(
	.rst(reset), .clk(clk), .cen(ce_ym), .din(dout), .addr(a[0]),
	.cs_n(~wr_ym), .wr_n(~wr_ym | reset), .dout(), .irq_n(), .snd(fm), .sample()
);

reg s1 = 0, s2 = 0;
always @(posedge clk) begin s1 <= sample; s2 <= s1; end
wire signed [11:0] voice;
msm5205 msm (.clk(clk), .sample(s2), .hold_in(bank[3]), .din(toggle ? adp[7:4] : adp[3:0]), .out(voice));

////////////////////   MIX   ////////////////////

// The mix of the board is not known; this is the one MAME uses, 1.25 times as loud.
wire signed [17:0] sum = 18'($signed(fm)) - 18'($signed(fm[15:2])) + 18'($signed({voice, 3'd0}));
always @(posedge clk) audio <= (sum > 18'sd32767) ? 16'sh7FFF : (sum < -18'sd32768) ? 16'sh8000 : sum[15:0];

endmodule
