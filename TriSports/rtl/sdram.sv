//============================================================================
//  SDRAM at 40 MHz, CAS latency 2. The chip gets the inverted clock, its data
//  is taken at the falling edge of clk.
//
//  Bank 0 program (one word), bank 1 pictures (eight words), bank 2 sound (one
//  word). Every clock carries one command; the program goes first, so it can
//  slip in between the words of a picture row.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             init,         // starts the chip again
	output reg        ready,

	input             rom_req,      // one clock; the data stays until the next request
	input      [16:0] rom_addr,     // word
	output reg [15:0] rom_q,
	output reg        rom_ok,       // from two clocks before rom_q on

	input             snd_req,      // one clock; the data stays
	input      [17:0] snd_addr,     // byte
	output reg  [7:0] snd_q,

	input             spr_req,      // stays until spr_ack
	input      [14:0] spr_addr,     // row of 16 bytes
	output reg        spr_ack,
	output reg [15:0] spr_q,        // eight words, first pixel in the high bits
	output reg        spr_we,
	output reg  [2:0] spr_n,

	input             wr_req,       // stays until wr_ack
	input      [19:0] wr_addr,      // byte: 00000 program, 40000 pictures, C0000 sound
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

reg [13:0] boot = 0;
reg  [8:0] rtimer = 0;
reg        rfsh_need = 0;
reg  [2:0] t0 = 0, t1 = 0, t2 = 0;   // clocks until the bank can be opened again
reg        rom_wait = 0, rom_open = 0, snd_wait = 0, snd_open = 0, spr_open = 0, wr_open = 0;
reg [16:0] ra;
reg [17:0] sa;
reg [14:0] pa;
reg  [2:0] pn;
reg [19:0] wa;
reg  [1:0] wb;
reg        acted = 0;                // a row was opened in the clock before: two rows need two clocks between them (tRRD)
reg  [7:0] wd;
reg        sb0, sb1, sb2;
reg  [2:0] tn0, tn1, tn2;
reg  [1:0] tag0, tag1, tag2;         // reads under way: 1 program, 2 sound, 3 picture

// a bank stays busy for tRC: opened, two more clocks, closed
wire idle = ~rom_open & ~snd_open & ~spr_open & ~wr_open & t0 == 0 & t1 == 0 & t2 == 0;

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	wr_ack <= 0; spr_ack <= 0; spr_we <= 0; acted <= 0;
	tag0 <= 0; tag1 <= tag0; tag2 <= tag1;
	tn1 <= tn0; tn2 <= tn1; sb1 <= sb0; sb2 <= sb1;
	if (t0 != 0) t0 <= t0 - 1'd1;
	if (t1 != 0) t1 <= t1 - 1'd1;
	if (t2 != 0) t2 <= t2 - 1'd1;

	rtimer <= rtimer == 9'd299 ? 9'd0 : rtimer + 1'd1;
	if (rtimer == 9'd299) rfsh_need <= 1;

	if (tag0 == 2'd1) rom_ok <= 1;
	case (tag2)
		1: rom_q <= dq_in;
		2: snd_q <= sb2 ? dq_in[7:0] : dq_in[15:8];
		3: begin spr_q <= dq_in; spr_n <= tn2; spr_we <= 1; end
		default: ;
	endcase

	if (!ready) begin
		dqm <= 2'b11;
		boot <= boot + 1'd1;
		if (boot == 14'd10100) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot[13:7] == 7'd79 && boot[3:0] == 0) cmd <= REF;      // eight times, 16 clocks apart
		if (boot == 14'd10250) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd10260) ready <= 1;
	end
	// an open row for a write comes before everything else: nothing may get between the two commands
	else if (wr_open) begin
		cmd <= WRITE; SDRAM_BA <= wb; SDRAM_A <= {wa[0], ~wa[0], 2'b10, wa[9:1]}; dqm <= {wa[0], ~wa[0]};
		dq_oe <= 1; dq_out <= {wd, wd}; wr_open <= 0; t0 <= 3'd4; t1 <= 3'd4; t2 <= 3'd4;
	end
	else if (rom_open) begin
		cmd <= READ; SDRAM_BA <= 2'd0; SDRAM_A <= {4'b0010, ra[8:0]}; tag0 <= 2'd1;
		rom_open <= 0; t0 <= 3'd2;
	end
	else if (rom_wait & t0 == 0 & ~acted) begin
		cmd <= ACT; acted <= 1; SDRAM_BA <= 2'd0; SDRAM_A <= {5'd0, ra[16:9]}; rom_open <= 1; rom_wait <= 0;
	end
	else if (snd_open) begin
		cmd <= READ; SDRAM_BA <= 2'd2; SDRAM_A <= {4'b0010, sa[9:1]}; tag0 <= 2'd2; sb0 <= sa[0];
		snd_open <= 0; t2 <= 3'd2;
	end
	else if (snd_wait & t2 == 0 & ~acted) begin
		cmd <= ACT; acted <= 1; SDRAM_BA <= 2'd2; SDRAM_A <= {5'd0, sa[17:10]}; snd_open <= 1; snd_wait <= 0;
	end
	else if (spr_open) begin
		cmd <= READ; SDRAM_BA <= 2'd1; SDRAM_A <= {2'b00, &pn, 1'b0, pa[5:0], pn}; tag0 <= 2'd3; tn0 <= pn;
		pn <= pn + 1'd1;
		if (&pn) begin spr_open <= 0; t1 <= 3'd2; end
	end
	else if (rfsh_need) begin
		if (idle) begin cmd <= REF; rfsh_need <= 0; t0 <= 3'd2; t1 <= 3'd2; t2 <= 3'd2; end
	end
	else if (spr_req & ~spr_ack & t1 == 0 & ~acted) begin
		cmd <= ACT; acted <= 1; SDRAM_BA <= 2'd1; SDRAM_A <= {4'd0, spr_addr[14:6]}; pa <= spr_addr; pn <= 0; spr_open <= 1; spr_ack <= 1;
	end
	else if (wr_req & ~wr_ack & idle) begin
		cmd <= ACT; wr_open <= 1; wr_ack <= 1; wa <= wr_addr; wd <= wr_data;
		if (wr_addr[19:18] == 0)      begin SDRAM_BA <= 2'd0; wb <= 2'd0; SDRAM_A <= {5'd0, wr_addr[17:10]}; end
		else if (wr_addr[19:18] == 3) begin SDRAM_BA <= 2'd2; wb <= 2'd2; SDRAM_A <= {5'd0, wr_addr[17:10]}; end
		else                          begin SDRAM_BA <= 2'd1; wb <= 2'd1; SDRAM_A <= {4'd0, wr_addr[19], wr_addr[17:10]}; end
	end

	if (rom_req) begin rom_wait <= 1; rom_ok <= 0; ra <= rom_addr; end
	if (snd_req) begin snd_wait <= 1; sa <= snd_addr; end

	if (init) begin
		ready <= 0; boot <= 0; rom_wait <= 0; rom_open <= 0; snd_wait <= 0; snd_open <= 0; spr_open <= 0; wr_open <= 0; rom_ok <= 0;
		t0 <= 0; t1 <= 0; t2 <= 0; rfsh_need <= 0;
	end
end

endmodule
