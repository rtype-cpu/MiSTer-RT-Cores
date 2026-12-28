//============================================================================
//  One byte at a time out of the MiSTer SDRAM, for the two program ROMs
//
//  40 MHz, CAS latency 2. A byte sits alone in its 16 bit word. It is there 6
//  clocks after rd, 11 if something else was under way. The second reader
//  comes after the first: 17 clocks at worst. The memory's clock is the
//  other way round, so commands and answers have half a clock on each side.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             init,         // clock not steady yet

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

	input             rd,
	input      [15:0] rd_addr,
	input             rd2,
	input      [15:0] rd2_addr,
	input             wr,
	input      [16:0] wr_addr,      // bit 16: the second reader's
	input       [7:0] din,
	output reg  [7:0] dout,
	output reg  [7:0] dout2,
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

reg  [7:0] sampled;
always @(negedge clk) sampled <= dq_in[7:0];

reg  [1:0] hold = '1;
always @(posedge clk) hold <= {hold[0], init};
reg [13:0] boot = 0;                // 16384 clocks, 410 us, counted from a steady clock
wire       ready = &boot;
reg  [2:0] state = 0;
reg        writing = 0, refreshing = 0, rd_wait = 0, rd2_wait = 0, wr_wait = 0, second = 0;
reg  [6:0] col;
reg [16:0] wr_a;
reg  [7:0] data;
reg  [7:0] age = 0;                 // a refresh every 256 clocks, 6.4 us
reg        due = 0;
assign busy = !ready || wr_wait || wr;

always @(posedge clk) begin
	command <= NOP;
	drive   <= 0;
	age     <= age + 1'd1;
	if (&age) due <= 1;
	if (rd)  rd_wait  <= 1;
	if (rd2) rd2_wait <= 1;
	if (wr) begin wr_wait <= 1; data <= din; wr_a <= wr_addr; end

	if (!ready) begin
		boot <= boot + 1'd1;
		a    <= 13'h0400;
		if (boot == 14'd12000) command <= PRECHARGE;
		if (boot[13:8] >= 6'd50 && boot[13:8] < 6'd58 && boot[7:0] == 0) command <= REFRESH;
		if (boot == 14'd15000) begin command <= MODE; a <= 13'b000_0_00_010_0_000; end
		{state, refreshing, writing} <= 0;
		if (hold[1]) begin boot <= 0; command <= NOP; end
	end
	else case (state)
	0:	if (rd | rd_wait) begin
			command <= ACTIVE; a <= {4'd0, rd_addr[15:7]}; col <= rd_addr[6:0];
			rd_wait <= 0; second <= 0; writing <= 0; state <= 1;
		end
		else if (rd2 | rd2_wait) begin
			command <= ACTIVE; a <= {4'd1, rd2_addr[15:7]}; col <= rd2_addr[6:0];
			rd2_wait <= 0; second <= 1; writing <= 0; state <= 1;
		end
		else if (wr_wait) begin
			command <= ACTIVE; a <= {3'd0, wr_a[16:7]}; col <= wr_a[6:0];
			writing <= 1; state <= 1;
		end
		else if (due) begin
			command <= REFRESH; due <= 0; refreshing <= 1; writing <= 0; state <= 3;
		end
	2:	begin
			command <= writing ? WRITE : READ; a <= {2'b00, 1'b1, 3'd0, col};    // A10: closes the row
			drive <= writing; q <= {data, data};
			state <= 3;
		end
	5:	begin
			if (!writing && !refreshing) begin
				if (second) dout2 <= sampled; else dout <= sampled;
			end
			state <= 6;
		end
	6:	begin
			if (writing) wr_wait <= 0;
			refreshing <= 0;
			state <= 0;
		end
	default: state <= state + 1'd1;
	endcase
end

endmodule
