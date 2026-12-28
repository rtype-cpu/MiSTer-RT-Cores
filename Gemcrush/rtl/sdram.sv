//============================================================================
//  SDRAM at 56 MHz, CAS latency 2. Reads give two words, writes are bytes.
//
//  The chip gets the inverted clock and its data is taken at the falling edge
//  of clk. Only bank 0 is used.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             init,         // starts the chip again
	output reg        ready,

	// reading: rd stays until rd_ok, which lasts one clock
	input             rd,
	input      [19:0] rd_addr,      // pair of words
	output reg [31:0] rd_q,         // first word in the low half
	output reg        rd_ok,

	// loading: wr stays until wr_ok, which lasts one clock
	input             wr,
	input      [21:0] wr_addr,      // byte
	input       [7:0] wr_data,
	output reg        wr_ok,

	inout      [15:0] SDRAM_DQ,
	output reg [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML,
	output            SDRAM_DQMH,
	output            SDRAM_nCS,
	output            SDRAM_nRAS,
	output            SDRAM_nCAS,
	output            SDRAM_nWE,
	output            SDRAM_CKE
);

localparam [2:0] NOP = 3'b111, ACT = 3'b011, READ = 3'b101, WRITE = 3'b100, PRE = 3'b010, REF = 3'b001, MRS = 3'b000;

reg  [2:0] cmd = NOP;
reg  [1:0] dqm = 2'b11;
reg        dq_oe = 0;
reg [15:0] dq_out;
assign {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = cmd;
assign {SDRAM_DQMH, SDRAM_DQML} = dqm;
assign SDRAM_BA  = 0;
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;

reg [15:0] dq_in;
always @(negedge clk) dq_in <= SDRAM_DQ;

localparam [2:0] START = 0, IDLE = 1, RD = 2, WR = 3, RFSH = 4;
reg  [2:0] op = START;
reg  [2:0] cnt = 0;
reg [13:0] boot = 0;
reg  [8:0] rtimer = 0;
reg        rfsh_need = 0;

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 0;
	rd_ok <= 0; wr_ok <= 0;

	rtimer <= rtimer == 9'd359 ? 9'd0 : rtimer + 1'd1;     // 8192 in 53 ms
	if (rtimer == 9'd359) rfsh_need <= 1;

	cnt <= cnt + 1'd1;
	case (op)
	START: begin
		ready <= 0; dqm <= 2'b11;
		boot <= boot + 1'd1;
		if (boot == 14'd12000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 14'd12010 || boot == 14'd12020) cmd <= REF;
		if (boot == 14'd12030) begin cmd <= MRS; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd12040) begin op <= IDLE; ready <= 1; end
	end
	IDLE: begin
		cnt <= 0;
		if (rfsh_need) begin
			op <= RFSH; cmd <= REF; rfsh_need <= 0;
		end else if (wr & ~wr_ok) begin
			op <= WR; cmd <= ACT; SDRAM_A <= {1'b0, wr_addr[21:10]};
		end else if (rd & ~rd_ok) begin
			op <= RD; cmd <= ACT; SDRAM_A <= {1'b0, rd_addr[19:8]};
		end
	end
	RD: begin
		// a row needs 18 ns to open, a clock is 17.9 ns: one is left out
		if (cnt == 1) begin cmd <= READ; SDRAM_A <= {4'b0000, rd_addr[7:0], 1'b0}; end
		if (cnt == 2) begin cmd <= READ; SDRAM_A <= {4'b0010, rd_addr[7:0], 1'b1}; end
		if (cnt == 4) rd_q[15:0] <= dq_in;
		if (cnt == 5) begin rd_q[31:16] <= dq_in; rd_ok <= 1; op <= IDLE; end
	end
	WR: begin
		if (cnt == 1) begin
			cmd <= WRITE; SDRAM_A <= {~wr_addr[0], wr_addr[0], 2'b10, wr_addr[9:1]}; dqm <= {~wr_addr[0], wr_addr[0]};
			dq_oe <= 1; dq_out <= {wr_data, wr_data};
		end
		if (cnt == 5) begin wr_ok <= 1; op <= IDLE; end
	end
	RFSH: if (cnt == 3) op <= IDLE;
	default: op <= START;
	endcase

	if (init) begin op <= START; boot <= 0; end
end

endmodule
