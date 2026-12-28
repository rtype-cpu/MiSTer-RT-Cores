//============================================================================
//  SDRAM at 48 MHz, CAS latency 2. The chip gets the inverted clock, its data
//  is taken at the falling edge of clk.
//
//  Bank 0 holds the program (single words), bank 1 the vectors (two words), so
//  the program need not wait until the bank of the vectors is closed again.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             init,         // starts the chip again
	output reg        ready,

	input             rom_req,      // one clock; the data stays until the next request
	input      [15:0] rom_addr,     // word
	output reg [15:0] rom_q,
	output reg        rom_ok,       // from two clocks before rom_q on

	input             vec_req,      // stays until vec_ok
	input      [15:0] vec_addr,     // double word
	output reg [31:0] vec_q,
	output reg        vec_ok,       // one clock, with the data

	input             wr_req,       // stays until wr_ack
	input      [18:0] wr_addr,      // byte: 00000 program, 20000 vectors
	input       [7:0] wr_data,
	output reg        wr_ack,

	inout      [15:0] SDRAM_DQ,
	output reg [12:0] SDRAM_A,
	output reg  [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

localparam [2:0] NOP = 3'b111, ACT = 3'b011, READ = 3'b101, WRITE = 3'b100, PRE = 3'b010, REF = 3'b001, MRS = 3'b000;

reg  [2:0] cmd = NOP;
reg  [1:0] dqm = 2'b11;
reg        dq_oe = 0;
reg [15:0] dq_out;
assign {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = cmd;
assign {SDRAM_DQMH, SDRAM_DQML} = dqm;
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;

reg [15:0] dq_in;
always @(negedge clk) dq_in <= SDRAM_DQ;

localparam [2:0] IDLE = 0, ROM = 1, VEC = 2, WR = 3, RFSH = 4, START = 5;
reg  [2:0] op = START;
reg  [3:0] cnt = 0;
reg [13:0] boot = 0;
reg  [8:0] rtimer = 0;
reg        rfsh_need = 0;
reg  [2:0] quiet = 0;               // clocks until all banks are closed
reg        rom_wait = 0, vec_busy = 0;
reg [15:0] ra, va;
reg [18:0] wa;
reg  [7:0] wd;
reg  [1:0] tag [0:2];               // reads under way: 1 program, 2 and 3 vector

// vectors: {length, y} in the first word, {angle, x} in the second, low address in the high byte
always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	vec_ok <= 0; wr_ack <= 0;
	tag[0] <= 0; tag[1] <= tag[0]; tag[2] <= tag[1];
	if (quiet != 0) quiet <= quiet - 1'd1;

	if (rom_req) begin rom_wait <= 1; rom_ok <= 0; ra <= rom_addr; end

	rtimer <= rtimer == 9'd359 ? 9'd0 : rtimer + 1'd1;
	if (rtimer == 9'd359) rfsh_need <= 1;

	if (tag[0] == 2'd1 && !rom_req) rom_ok <= 1;
	case (tag[2])
		1: rom_q <= dq_in;
		2: vec_q[15:0] <= {dq_in[7:0], dq_in[15:8]};
		3: begin vec_q[31:16] <= {dq_in[7:0], dq_in[15:8]}; vec_ok <= 1; end
		default: ;
	endcase
	if (vec_ok) vec_busy <= 0;

	cnt <= cnt + 1'd1;
	case (op)
	START: begin
		cnt <= 0; ready <= 0; dqm <= 2'b11;
		boot <= boot + 1'd1;
		if (boot == 14'd12000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 14'd12010 || boot == 14'd12020) cmd <= REF;
		if (boot == 14'd12030) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd12040) begin op <= IDLE; ready <= 1; end
	end
	ROM: if (cnt == 1) begin
		cmd <= READ; SDRAM_A <= {4'b0010, ra[8:0]}; tag[0] <= 2'd1;
		op <= IDLE; quiet <= 3'd3;
	end
	VEC: if (cnt != 0) begin
		cmd <= READ; SDRAM_A <= {2'b00, cnt[1], 1'b0, va[7:0], cnt[1]}; tag[0] <= {1'b1, cnt[1]};
		if (cnt == 2) begin op <= IDLE; quiet <= 3'd3; end
	end
	WR: if (cnt == 1) begin
		cmd <= WRITE; SDRAM_A <= {wa[0], ~wa[0], 2'b10, wa[9:1]}; dqm <= {wa[0], ~wa[0]};
		dq_oe <= 1; dq_out <= {wd, wd};
	end else if (cnt == 5) op <= IDLE;
	RFSH: if (cnt == 4) op <= IDLE;
	default: ;
	endcase

	if (op == IDLE) begin
		cnt <= 0;
		if (rom_wait | rom_req) begin
			op <= ROM; cmd <= ACT; SDRAM_BA <= 2'd0; rom_wait <= 0;
			SDRAM_A <= {6'd0, rom_req ? rom_addr[15:9] : ra[15:9]};
		end else if (rfsh_need) begin
			if (quiet == 0) begin op <= RFSH; cmd <= REF; rfsh_need <= 0; end
		end else if (vec_req & ~vec_busy & ~vec_ok & quiet == 0) begin
			op <= VEC; cmd <= ACT; SDRAM_BA <= 2'd1; vec_busy <= 1;
			va <= vec_addr; SDRAM_A <= {5'd0, vec_addr[15:8]};
		end else if (wr_req & ~wr_ack & quiet == 0) begin
			op <= WR; cmd <= ACT; SDRAM_BA <= {1'b0, wr_addr >= 19'h20000}; wr_ack <= 1;
			wa <= wr_addr >= 19'h20000 ? wr_addr - 19'h20000 : wr_addr; wd <= wr_data;
			SDRAM_A <= wr_addr >= 19'h20000 ? {4'd0, 9'((wr_addr - 19'h20000) >> 10)} : {4'd0, wr_addr[18:10]};
		end
	end

	if (init) begin op <= START; boot <= 0; rom_wait <= 0; rom_ok <= 0; vec_busy <= 0; vec_ok <= 0; end
end

endmodule
