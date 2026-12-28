//============================================================================
//  SDRAM: one operation in every 7 clocks of 48 MHz
//
//  phase 0 activate, 2 read (4 words) or write (1 byte), both with automatic
//  precharge. The chip starts to close the row 4 clocks after the read command and
//  needs one more, so the next activate can't come before clock 7. The chip gets the inverted clock. Its data are taken at the
//  falling edge, in the middle of the time they are steady.
//  Reads: the wanted word comes first and is in q0 from phase 5 on, marked by
//  q0_ok. All four are in q three clocks later (q_ok), in the order of the
//  addresses.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             steady,      // 0 while the clock is not steady yet: starts again
	output reg  [2:0] phase = 0,

	// taken at phase 6
	input             rd,
	input             wr,
	input             refresh,
	input      [21:0] addr,        // byte address
	input       [7:0] din,

	output reg [15:0] q0,
	output reg        q0_ok = 0,
	output reg [63:0] q,
	output reg        q_ok = 0,
	output reg        ready = 0,

	output reg [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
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
assign SDRAM_BA  = 0;

reg [15:0] dq_out;
reg        dq_oe = 0;
assign SDRAM_DQ = dq_oe ? dq_out : 16'hZZZZ;

reg [15:0] dq_n;
always @(negedge clk) dq_n <= SDRAM_DQ;

reg        rd_r = 0, wr_r = 0;
reg [21:0] a;
reg  [7:0] d;
reg [10:0] start = 0;              // slots since power on: 1700 = 248 us of rest first
reg  [5:0] got = 0;
reg  [1:0] w0, w1, w2;             // first word of the burst

always @(posedge clk) begin
	phase <= (phase == 3'd6) ? 3'd0 : phase + 1'd1;
	{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP;
	{SDRAM_DQMH, SDRAM_DQML} <= {2{~ready}};                              // no bytes before the chip is started
	dq_oe <= 0;

	if (phase == 6) begin
		rd_r <= 0; wr_r <= 0;
		a <= addr; d <= din;
		if (!ready) begin
			start <= start + 1'd1;
			SDRAM_A <= 13'h0400;                                            // all banks
			if (start == 11'd1700) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= PRE;
			if (start > 11'd1700 && start < 11'd1716) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
			if (start == 11'd1716) begin
				{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= MRS;
				SDRAM_A <= 13'b000_1_00_010_0_010;                          // single writes, CL 2, bursts of 4
			end
			if (start == 11'd1717) ready <= 1;
		end
		else if (rd | wr) begin
			rd_r <= rd; wr_r <= ~rd;
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= ACT;
			SDRAM_A <= {1'b0, addr[21:10]};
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
		w0 <= a[2:1];
	end

	// command at the pins after phase 1, first word in dq_n two and a half clocks later
	got <= {got[4:0], phase == 1 && rd_r};
	q0_ok <= got[2];
	if (got[2]) begin q0 <= dq_n; w1 <= w0; q[{w0, 4'd0} +: 16] <= dq_n; end
	if (got[3]) q[{w1 + 2'd1, 4'd0} +: 16] <= dq_n;
	if (got[4]) q[{w1 + 2'd2, 4'd0} +: 16] <= dq_n;
	if (got[5]) q[{w1 + 2'd3, 4'd0} +: 16] <= dq_n;
	q_ok <= got[5];
	if (~steady) begin start <= 0; ready <= 0; end
end

endmodule
