//============================================================================
//  SDRAM at 48 MHz, CAS latency 2: loads bytes, reads pairs of words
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
	output reg        ready = 0,

	// reading: rd stays until rd_ack, rd_ok comes with the data
	input             rd,
	input      [18:0] rd_addr,      // word, the pair it belongs to is read
	output reg        rd_ack = 0,
	output reg [31:0] rd_q,         // even word in the lower half
	output reg        rd_ok = 0,

	// loading: wr stays until wr_ack
	input             wr,
	input      [19:0] wr_addr,      // byte
	input       [7:0] wr_data,
	output reg        wr_ack = 0,

	inout      [15:0] SDRAM_DQ,
	output reg [12:0] SDRAM_A = 0,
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
reg [15:0] dq_out = 0;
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
reg [18:0] ra;
reg [19:0] wa;
reg  [7:0] wd;
reg  [1:0] tag [0:2];               // reads under way: 1 first word, 2 second word
`ifdef VERILATOR
reg busy /* verilator public_flat_rw */ = 0, more_rfsh /* verilator public_flat_rw */ = 0;      // set by the test program
`endif

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 0;
	rd_ack <= 0; rd_ok <= 0; wr_ack <= 0;
	tag[0] <= 0; tag[1] <= tag[0]; tag[2] <= tag[1];
	if (tag[2] == 1) rd_q[15:0] <= dq_in;
	if (tag[2] == 2) begin rd_q[31:16] <= dq_in; rd_ok <= 1; end

`ifdef VERILATOR
	if (more_rfsh) rfsh_need <= 1;
`endif
	rtimer <= rtimer == 9'd359 ? 9'd0 : rtimer + 1'd1;     // 8192 in 61 ms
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
`ifdef VERILATOR
		if (busy) ; else
`endif
		if (rfsh_need) begin
			op <= RFSH; cmd <= REF; rfsh_need <= 0;
		end else if (rd & ~rd_ack) begin
			op <= RD; cmd <= ACT; ra <= rd_addr; SDRAM_A <= {3'd0, rd_addr[18:9]}; rd_ack <= 1;
		end else if (wr & ~wr_ack) begin
			op <= WR; cmd <= ACT; wa <= wr_addr; wd <= wr_data; SDRAM_A <= {3'd0, wr_addr[19:10]}; wr_ack <= 1;
		end
	end
	RD: begin
		if (cnt == 1) begin cmd <= READ; SDRAM_A <= {4'b0000, ra[8:1], 1'b0}; tag[0] <= 1; end
		if (cnt == 2) begin cmd <= READ; SDRAM_A <= {4'b0010, ra[8:1], 1'b1}; tag[0] <= 2; end
		if (cnt == 5) op <= IDLE;
	end
	WR: begin
		if (cnt == 1) begin
			cmd <= WRITE; SDRAM_A <= {~wa[0], wa[0], 2'b10, wa[9:1]}; dqm <= {~wa[0], wa[0]};
			dq_oe <= 1; dq_out <= {wd, wd};
		end
		if (cnt == 5) op <= IDLE;
	end
	RFSH: if (cnt == 4) op <= IDLE;
	default: op <= START;
	endcase

	if (init) begin op <= START; boot <= 0; end
	if (init) begin tag[0] <= 0; tag[1] <= 0; tag[2] <= 0; end
end

endmodule
