//
// SDRAM at 48 MHz, CAS latency 2: one operation in every 8 clocks. Bursts of 4 words, single writes,
// all with automatic precharge: after a read command the chip begins to close the row 4 clocks later and needs 20 ns for it,
// so 7 clocks are the least from one row to the next. The chip gets the inverted clock, its data are taken at the falling edge.
//
module sdram
(
	input             clk,
	input             locked,       // the clock is steady: the start of the chip is counted from here
	output reg  [2:0] phase = 0,

	// taken at phase 7
	input             rd,
	input             wr,
	input             refresh,
	input      [24:0] addr,         // byte address: bank, row, column
	input       [7:0] din,

	output reg [15:0] q0,           // the wanted word, first
	output reg        q0_ok = 0,
	output reg [63:0] q,            // all four, in the order of the addresses
	output reg        q_ok = 0,
	output reg        ready = 0,

	output reg [12:0] SDRAM_A,
	output reg  [1:0] SDRAM_BA = 0,
	inout      [15:0] SDRAM_DQ,
	output reg        SDRAM_DQML,
	output reg        SDRAM_DQMH,
	output            SDRAM_nCS,
	output reg        SDRAM_nRAS = 1,
	output reg        SDRAM_nCAS = 1,
	output reg        SDRAM_nWE = 1,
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

reg        rd_r = 0, wr_r = 0;
reg  [9:0] a;
reg  [7:0] d;
reg [10:0] start = 0;               // turns since power on; 1700 = 283 us of rest first
reg  [5:0] got = 0;
reg  [1:0] lock = 0;
reg  [1:0] w0, w1;                  // first word of the burst

always @(posedge clk) begin
	phase <= phase + 1'd1;
	{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP;
	{SDRAM_DQMH, SDRAM_DQML} <= 2'b00;
	dq_oe <= 0;

	if (phase == 7) begin
		rd_r <= 0; wr_r <= 0;
		a <= addr[9:0]; d <= din;
		if (!ready) begin
			start <= start + 1'd1;
			SDRAM_A <= 13'h0400; SDRAM_BA <= 0;
			if (start == 11'd1700) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= PRE;
			if (start > 11'd1700 && start < 11'd1716) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
			if (start == 11'd1716) begin
				{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= MRS;
				SDRAM_A <= 13'b000_1_00_010_0_010;
			end
			if (start == 11'd1717) ready <= 1;
		end
		else if (rd | wr) begin
			rd_r <= rd; wr_r <= ~rd;
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= ACT;
			SDRAM_BA <= addr[24:23]; SDRAM_A <= addr[22:10];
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

	got <= {got[4:0], phase == 1 && rd_r};
	q0_ok <= got[2];
	if (got[2]) begin q0 <= dq_n; w1 <= w0; q[{w0, 4'd0} +: 16] <= dq_n; end
	if (got[3]) q[{w1 + 2'd1, 4'd0} +: 16] <= dq_n;
	if (got[4]) q[{w1 + 2'd2, 4'd0} +: 16] <= dq_n;
	if (got[5]) q[{w1 + 2'd3, 4'd0} +: 16] <= dq_n;
	q_ok <= got[5];
	lock <= {lock[0], locked};
	if (!lock[1]) begin start <= 0; ready <= 0; {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP; end
end

endmodule
