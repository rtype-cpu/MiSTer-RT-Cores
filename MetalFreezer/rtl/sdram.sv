//============================================================================
//  Picture ROMs in the MiSTer SDRAM
//
//  48 MHz, CAS latency 2. A read gives words a, a+1, a+32 and a+33, all from
//  one row, 9 clocks after rd, 17 if a refresh was under way. The memory's
//  clock is the other way round, so commands and answers have half a clock on
//  each side.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,

	output     [12:0] SDRAM_A,
	output     [15:0] dq_out,
	output            dq_oe,
	input      [15:0] dq_in,
	output            SDRAM_DQML,
	output            SDRAM_DQMH,
	output            SDRAM_nWE,
	output            SDRAM_nCAS,
	output            SDRAM_nRAS,
	output            SDRAM_nCS,
	output      [1:0] SDRAM_BA,
	output            SDRAM_CKE,

	input             rd,           // one clock
	input      [17:0] rd_addr,      // stays until ok
	output reg        ok = 0,
	output reg [63:0] dout,         // first word in the high bits

	input             wr,           // one clock
	input      [17:0] wr_addr,
	input      [15:0] din,
	output            busy          // no writes now
);

localparam [3:0] NOP = 4'b1111, ACTIVE = 4'b0011, READ = 4'b0101, WRITE = 4'b0100,
	PRECHARGE = 4'b0010, REFRESH = 4'b0001, MODE = 4'b0000;   // nCS nRAS nCAS nWE

reg  [3:0] command = NOP;
reg [12:0] a = 0;
reg [15:0] q = 0;
reg        drive = 0;
assign {SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = command;
assign SDRAM_A    = a;
assign SDRAM_BA   = 0;
assign SDRAM_CKE  = 1;
assign {SDRAM_DQMH, SDRAM_DQML} = 2'b00;
assign dq_out     = q;
assign dq_oe      = drive;

reg [15:0] sampled;
always @(negedge clk) sampled <= dq_in;

reg [13:0] boot = 0;                // 16384 clocks, 341 us
wire       ready = &boot;
reg  [3:0] state = 0;
reg        writing = 0, refreshing = 0, rd_wait = 0, wr_wait = 0;
reg  [8:0] col;
reg [17:0] wr_a;
reg [15:0] data;
reg  [7:0] age = 0;                 // a refresh every 256 clocks, 5.3 us
reg        due = 0;
assign busy = !ready || wr_wait || wr;

always @(posedge clk) begin
	command <= NOP;
	drive   <= 0;
	ok      <= 0;
	age     <= age + 1'd1;
	if (&age) due <= 1;
	if (rd) rd_wait <= 1;
	if (wr) begin wr_wait <= 1; data <= din; wr_a <= wr_addr; end

	if (!ready) begin
		boot <= boot + 1'd1;
		a    <= 13'h0400;
		if (boot == 14'd12000) command <= PRECHARGE;
		if (boot[13:8] >= 6'd50 && boot[13:8] < 6'd58 && boot[7:0] == 0) command <= REFRESH;
		if (boot == 14'd15000) begin command <= MODE; a <= 13'b000_0_00_010_0_000; end
		state <= 0; refreshing <= 0; writing <= 0;
	end
	else begin
		if (state != 0) state <= state + 1'd1;
		case (state)
		0:	if (rd | rd_wait) begin
				command <= ACTIVE; a <= {4'd0, rd_addr[17:9]}; col <= rd_addr[8:0];
				rd_wait <= 0; writing <= 0; state <= 1;
			end
			else if (wr_wait) begin
				command <= ACTIVE; a <= {4'd0, wr_a[17:9]}; col <= wr_a[8:0];
				writing <= 1; state <= 1;
			end
			else if (due) begin
				command <= REFRESH; due <= 0; refreshing <= 1; writing <= 0; state <= 1;
			end
		2:	if (!refreshing) begin
				command <= writing ? WRITE : READ; a <= {2'b00, writing, 1'b0, col};      // A10: closes the row
				drive <= writing; q <= data;
			end
		3:	if (!refreshing && !writing) begin command <= READ; a <= {4'd0, col | 9'd1}; end
		4:	if (!refreshing && !writing) begin command <= READ; a <= {4'd0, col | 9'd32}; end
		5:	if (!refreshing && !writing) begin command <= READ; a <= {4'b0010, col | 9'd33}; end
		6:	if (refreshing | writing) begin
				if (writing) wr_wait <= 0;
				refreshing <= 0; state <= 0;
			end
		8:	begin ok <= 1; state <= 0; end
		default: ;
		endcase
		if (!refreshing && !writing && state >= 5 && state <= 8) dout <= {dout[47:0], sampled};
	end
end

endmodule
