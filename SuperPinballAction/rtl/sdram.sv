//============================================================================
//  SDRAM for the pictures: one operation in every 8 clocks of 48 MHz
//
//  phase 0 activate, 2 read (4 words) or write (1 byte), both with automatic
//  precharge. The chip gets the inverted clock. Its data are taken at the
//  falling edge, in the middle of the time they are steady.
//  Read data: q holds the 64 bits from phase 1 of the next slot on, q_ok marks
//  that clock.
//  The start of the chip (rest, precharge, refresh, mode) waits until the clock is
//  steady: a mode set sent before that is lost, the chip then keeps reads of one
//  word from the core before, and all four words come out the same. again starts
//  the chip once more, after the operation that runs.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             steady,      // 0 while the clock is not steady yet
	input             again,       // one clock: start the chip again, its words may get lost
	output reg  [2:0] phase = 0,

	// taken at phase 7
	input             rd,
	input             wr,
	input             refresh,
	input      [20:0] addr,        // byte address, reads: 4 words, addr[2:1] first
	input       [7:0] din,

	output reg [63:0] q,
	output reg        q_ok = 0,
	output            ready,

	output reg [12:0] SDRAM_A,
	output reg  [1:0] SDRAM_BA = 0,
	inout      [15:0] SDRAM_DQ,
	output reg        SDRAM_DQML,
	output reg        SDRAM_DQMH,
	output            SDRAM_nCS,
	output reg        SDRAM_nRAS,
	output reg        SDRAM_nCAS,
	output reg        SDRAM_nWE,
	output            SDRAM_CKE
);

localparam [2:0] NOP = 3'b111, ACT = 3'b011, READ = 3'b101, WRITE = 3'b100, PRE = 3'b010, REF = 3'b001, MRS = 3'b000;

assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;

reg [15:0] dq_out;
reg        dq_oe = 0;
assign SDRAM_DQ = dq_oe ? dq_out : 16'hZZZZ;

reg [15:0] dq_n;
always @(negedge clk) dq_n <= SDRAM_DQ;
reg [15:0] dq;
always @(posedge clk) dq <= dq_n;

reg        rd_r = 0, wr_r = 0;
reg [20:0] a;
reg  [7:0] d;
reg [10:0] start = 0;              // slots since power on: 1280 = 213 us of rest first
reg  [6:0] got = 0;
reg        redo = 0, up = 0;
assign ready = up & ~redo;

always @(posedge clk) begin
	phase <= phase + 1'd1;
	{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP;
	{SDRAM_DQMH, SDRAM_DQML} <= {2{~up}};                              // no bytes before the chip is started
	dq_oe <= 0;

	if (phase == 7) begin
		rd_r <= 0; wr_r <= 0;
		a <= addr; d <= din;
		if (redo) begin start <= 0; up <= 0; redo <= 0; end
		else if (!up) begin
			start <= start + 1'd1;
			SDRAM_A <= 13'h0400;                                            // all banks
			if (start == 11'd1280) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= PRE;
			if (start > 11'd1280 && start < 11'd1296) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
			if (start == 11'd1296) begin
				{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= MRS;
				SDRAM_A <= 13'b000_1_00_010_0_010;                          // single writes, CL 2, bursts of 4
			end
			if (start == 11'd1297) up <= 1;
		end
		else if (rd | wr) begin
			rd_r <= rd; wr_r <= ~rd;
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= ACT;
			SDRAM_A <= {2'b00, addr[20:10]};
		end
		else if (refresh) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
	end

	if (phase == 1 && (rd_r | wr_r)) begin
		{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= rd_r ? READ : WRITE;
		// the big modules take the byte masks from A12 and A11
		SDRAM_A <= {wr_r & ~a[0], wr_r & a[0], 1'b1, 1'b0, a[9:1]};
		{SDRAM_DQMH, SDRAM_DQML} <= {wr_r & ~a[0], wr_r & a[0]};
		dq_out <= {d, d};
		dq_oe <= wr_r;
	end

	// command at the pins after this clock, first word in dq three clocks later
	got <= {got[5:0], phase == 1 && rd_r};
	if (got[3]) q[15:0]  <= dq;
	if (got[4]) q[31:16] <= dq;
	if (got[5]) q[47:32] <= dq;
	if (got[6]) q[63:48] <= dq;
	q_ok <= got[6];

	if (again) redo <= 1;
	if (~steady) begin start <= 0; up <= 0; rd_r <= 0; wr_r <= 0; redo <= 0; {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP; dq_oe <= 0; end
end

endmodule
