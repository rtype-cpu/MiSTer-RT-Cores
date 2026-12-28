//============================================================================
//  The sprite ROMs, kept in the MiSTer SDRAM
//
//  48 MHz, CAS latency 2, bursts of 4 words = 16 dots. A request reads 1 or
//  2 bursts that follow each other in a row of the memory (1 KB, two 32 x 32
//  sprites). The memory's clock is the other way round, so commands and answers
//  have half a clock on each side.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sprite_rom
(
	input             clk,
	input             locked,       // the clock is good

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

	input             line,         // start of a line: time for the refreshes

	input             rd,           // held until taken
	input      [19:3] rd_addr,
	input       [2:0] rd_len,       // bursts
	output            taken,
	output            burst,        // a read has started, its words come 4 clocks later
	output reg [15:0] dout,

	input             wr,
	input      [19:0] wr_addr,
	input       [7:0] din,
	output            busy          // no writes now
);

localparam [3:0] NOP = 4'b1111, ACTIVE = 4'b0011, READ = 4'b0101, WRITE = 4'b0100,
	PRECHARGE = 4'b0010, REFRESH = 4'b0001, MODE = 4'b0000;   // nCS nRAS nCAS nWE

reg  [3:0] command = NOP;
reg [12:0] a = 0;
reg [15:0] q = 0;
reg        drive = 0;
assign {SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = command;
assign SDRAM_A   = a;               // A12 and A11 are also the byte masks on some boards
assign SDRAM_BA  = 0;
assign SDRAM_CKE = 1;
assign {SDRAM_DQMH, SDRAM_DQML} = a[12:11];
assign dq_out    = q;
assign dq_oe     = drive;

reg [15:0] sampled;
always @(negedge clk) sampled <= dq_in;
always @(posedge clk) dout <= sampled;

reg [14:0] boot = 0;                // 32768 clocks, 683 us
wire       ready = &boot;
reg  [3:0] wait_cnt = 0;            // clocks until the next command
reg  [3:0] refresh = 0;             // refreshes left in this line
reg  [2:0] left = 0;                // bursts left
reg  [8:0] col;
reg        wr_wait = 0, wr_open = 0;
reg [19:0] wr_a;
reg  [7:0] data;
assign busy = !ready || wr_wait || wr;

wire idle = ready && wait_cnt == 0 && left == 0 && !wr_open;
assign taken = idle && refresh == 0 && !wr_wait && rd;
wire   read_now = ready && wait_cnt == 0 && left != 0;
assign burst = read_now;

always @(posedge clk) begin
	command <= NOP;
	drive   <= 0;
	if (wait_cnt != 0) wait_cnt <= wait_cnt - 1'd1;
	if (wr) begin wr_wait <= 1; wr_a <= wr_addr; data <= din; end

	if (!ready) begin
		boot <= locked ? boot + 1'd1 : 15'd0;
		a    <= 13'h0400;
		if (boot == 15'd20000) command <= PRECHARGE;
		if (boot[14:8] >= 7'd80 && boot[14:8] < 7'd88 && boot[7:0] == 0) command <= REFRESH;
		if (boot == 15'd24000) begin command <= MODE; a <= 13'b000_1_00_010_0_010; end    // single writes, CL 2, 4 words
	end
	else begin
		if (read_now) begin
			command <= READ; a <= {2'b00, left == 3'd1, 1'b0, col};      // A10: the last one closes the row
			col     <= col + 9'd4;
			left    <= left - 1'd1;
			wait_cnt <= (left == 3'd1) ? 4'd5 : 4'd3;
		end
		else if (wr_open && wait_cnt == 0) begin
			command <= WRITE; a <= {~wr_a[0], wr_a[0], 1'b1, 1'b0, wr_a[9:1]};
			q <= {data, data}; drive <= 1;
			wr_open <= 0; wr_wait <= 0;
			wait_cnt <= 4'd5;
		end
		else if (idle) begin
			if (refresh != 0) begin
				command <= REFRESH; refresh <= refresh - 1'd1; wait_cnt <= 4'd4;
			end
			else if (wr_wait) begin
				command <= ACTIVE; a <= {3'd0, wr_a[19:10]}; wr_open <= 1; wait_cnt <= 4'd1;
			end
			else if (rd) begin
				command <= ACTIVE; a <= {3'd0, rd_addr[19:10]}; col <= {rd_addr[9:3], 2'b00};
				left <= rd_len; wait_cnt <= 4'd1;
			end
		end
		if (line) refresh <= 4'd9;      // 8.2 are needed in 64 us
	end
end

endmodule
