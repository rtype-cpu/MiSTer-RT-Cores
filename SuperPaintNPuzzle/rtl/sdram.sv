//
// SDRAM at 55 MHz, CAS latency 2: reads of 4 words, single bytes written while the ROMs are loaded, all with automatic
// precharge. The chip gets the inverted clock, its data are taken at the falling edge.
// A read is finished 17 clocks after its request at the latest, also when a refresh is under way.
//
module sdram
(
	input             clk,
	input             hold,         // 1 while the clock is not steady yet: the start waits for it
	input             rd,           // one clock; not while a read or a write is waiting
	input             wr,
	input      [24:0] addr,         // byte address: bank, row, column
	input       [7:0] din,
	output reg [63:0] q,            // four words in the order of their addresses
	output            busy,
	output reg        ready = 0,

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

reg        want_rd = 0, want_wr = 0, is_rd = 0;
reg [24:0] a;
reg  [7:0] d;
reg  [3:0] t = 0;                   // clocks left in this operation
reg [13:0] start = 0;               // 11000 clocks = 200 us of rest after power on
reg  [8:0] due = 0;                 // refresh every 400 clocks (7.3 us)
reg        want_ref = 0;
reg  [6:0] got = 0;
reg  [1:0] hold_s = 2'b11;
assign busy = want_rd | want_wr | ~ready;

always @(posedge clk) begin
	{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP;
	{SDRAM_DQMH, SDRAM_DQML} <= 2'b00;
	dq_oe <= 0;
	due <= due == 9'd399 ? 9'd0 : due + 1'd1;
	if (due == 9'd399) want_ref <= 1;
	if (rd) begin want_rd <= 1; a <= addr; end
	if (wr) begin want_wr <= 1; a <= addr; d <= din; end
	if (t != 0) t <= t - 1'd1;
	got <= {got[5:0], 1'b0};

	if (!ready) begin
		start <= start + 1'd1;
		SDRAM_A <= 13'h0400; SDRAM_BA <= 0;
		{SDRAM_DQMH, SDRAM_DQML} <= 2'b11;
		if (start == 14'd11000) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= PRE;
		if (start > 14'd11008 && start < 14'd11136 && start[2:0] == 0) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
		if (start == 14'd11144) begin
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= MRS;
			SDRAM_A <= 13'b000_1_00_010_0_010;      // bursts of 4 for reading, single writes (A9 = 1)
		end
		if (start == 14'd11152) ready <= 1;
	end
	else if (t == 0) begin
		if (want_ref) begin
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF; want_ref <= 0; t <= 4'd4;
		end
		else if (want_rd | want_wr) begin
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= ACT;
			SDRAM_BA <= a[24:23]; SDRAM_A <= a[22:10];
			is_rd <= want_rd; t <= 4'd8;
		end
	end
	if (t == 4'd7) begin
		if (is_rd | want_wr) begin
			{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= is_rd ? READ : WRITE;
			// the big modules take the byte masks from A12 and A11
			SDRAM_A <= {~is_rd & ~a[0], ~is_rd & a[0], 1'b1, 1'b0, a[9:3], is_rd ? 2'b00 : a[2:1]};
			{SDRAM_DQMH, SDRAM_DQML} <= {~is_rd & ~a[0], ~is_rd & a[0]};
			dq_out <= {d, d};
			dq_oe <= ~is_rd;
			got[0] <= is_rd;
			if (~is_rd) want_wr <= 0;
		end
	end
	if (got[2]) q[15:0]  <= dq_n;
	if (got[3]) q[31:16] <= dq_n;
	if (got[4]) q[47:32] <= dq_n;
	if (got[5]) begin q[63:48] <= dq_n; want_rd <= 0; end

	hold_s <= {hold_s[0], hold};
	if (hold_s[1]) begin
		{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP; dq_oe <= 0;
		start <= 0; ready <= 0; t <= 0; got <= 0; want_rd <= 0; want_wr <= 0; want_ref <= 0;
	end
end
endmodule
