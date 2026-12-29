//============================================================================
//  SDRAM for the ROMs, at 55.296 MHz. An operation starts at any clock and
//  takes 7: activate, read (one word) or write (one byte), both with automatic
//  precharge. The chip gets the inverted clock and its data are taken at the
//  falling edge, a whole clock after the chip was told to give them.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             locked,      // the clock is good; the start-up begins anew without it

	// The first request in this order is taken when idle; gnt marks that clock
	input             rd_a, rd_b, wr, refresh,
	input      [21:0] addr_a, addr_b, addr_w,    // byte addresses
	input       [7:0] din,
	output            gnt_a, gnt_b, gnt_w, gnt_r,

	output reg [15:0] q,           // even byte in 15:8
	output reg        ok_a = 0, ok_b = 0,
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

reg   [2:0] st = 0;                // 0 idle
wire        idle = (st == 0) & ready;
assign gnt_a = idle & rd_a;
assign gnt_b = idle & rd_b & ~rd_a;
// a refresh that is due goes before the ROM loader
assign gnt_r = idle & refresh & ~rd_a & ~rd_b;
assign gnt_w = idle & wr & ~rd_a & ~rd_b & ~refresh;
wire [21:0] addr = rd_a ? addr_a : rd_b ? addr_b : addr_w;

reg         is_a = 0, is_b = 0, is_w = 0;
reg   [9:0] col;
reg   [7:0] d;
reg   [1:0] lock = 0;
reg  [13:0] start = 0;             // clocks since the lock: 12000 = 217 us of rest first
wire  [3:0] turn = start[6:3];     // then one command every 8 clocks

always @(posedge clk) begin
	{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP;
	{SDRAM_DQMH, SDRAM_DQML} <= {2{~ready}};
	dq_oe <= 0; ok_a <= 0; ok_b <= 0;

	if (st != 0) st <= (st == 3'd6) ? 3'd0 : st + 1'd1;

	if (~ready) begin
		start <= start + 1'd1;
		SDRAM_A <= 13'h1C00;                                                // all banks
		if (start[13:7] == 7'd94 && start[2:0] == 0) begin
			if (turn == 0) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= PRE;
			else if (turn < 4'd12) {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
			else if (turn == 4'd12) begin
				{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= MRS;
				SDRAM_A <= 13'b000_1_00_010_0_000;                          // CL 2, single words
			end
			else if (turn == 4'd14) ready <= 1;
		end
	end
	else if (gnt_a | gnt_b | gnt_w) begin
		{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= ACT;
		SDRAM_A <= {1'b0, addr[21:10]};
		col <= addr[9:0]; d <= din; st <= 3'd1;
		is_a <= gnt_a; is_b <= gnt_b; is_w <= gnt_w;
	end
	else if (gnt_r) begin
		{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= REF;
		st <= 3'd1; {is_a, is_b, is_w} <= 0;
	end

	if (st == 3'd2 && (is_a | is_b | is_w)) begin
		{SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= is_w ? WRITE : READ;
		// the big modules take the byte masks from A12 and A11
		SDRAM_A <= {is_w & col[0], is_w & ~col[0], 1'b1, 1'b0, col[9:1]};
		{SDRAM_DQMH, SDRAM_DQML} <= {is_w & col[0], is_w & ~col[0]};
		dq_out <= {d, d};
		dq_oe <= is_w;
	end
	if (st == 3'd5) begin q <= dq_n; ok_a <= is_a; ok_b <= is_b; end

	lock <= {lock[0], locked};
	if (~lock[1]) begin start <= 0; ready <= 0; st <= 0; {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} <= NOP; dq_oe <= 0; ok_a <= 0; ok_b <= 0; end
end

endmodule
