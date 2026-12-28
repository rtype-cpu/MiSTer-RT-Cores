//============================================================================
//  Sprite and background ROMs in the MiSTer SDRAM
//
//  48 MHz, CAS latency 2, two words per read. The answer comes 9 clocks after
//  the question, or later if something else was under way. The memory's clock
//  is the other way round, so commands and answers have half a clock on each
//  side.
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

	input             bg_rd,        // one clock long, with the address
	input      [15:0] bg_a,
	output reg        bg_ok = 0,    // one clock long, q stays
	output reg [31:0] bg_q,

	input             obj_rd,
	input      [15:0] obj_a,
	output reg        obj_ok = 0,
	output reg [31:0] obj_q,

	input             wr,
	input      [17:0] wr_a,
	input             wr_hi,
	input       [7:0] wr_d,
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
// some boards have the byte masks on the address lines 12 and 11
assign {SDRAM_DQMH, SDRAM_DQML} = a[12:11];
assign dq_out     = q;
assign dq_oe      = drive;

reg [15:0] sampled;
always @(negedge clk) sampled <= dq_in;

reg [13:0] boot = 0;                // 16384 clocks, 341 us
wire       ready = &boot;
reg  [3:0] state = 0;
reg        bg_wait = 0, obj_wait = 0, wr_wait = 0;
reg  [1:0] job = 0;                 // 0 background, 1 sprite, 2 write, 3 refresh
reg [17:0] word;
reg [17:0] w_a;
reg        w_hi;
reg  [7:0] w_d;
reg [15:0] first;
reg  [8:0] age = 0;
reg        due = 0;                 // a refresh every 320 clocks, 6.7 us
assign busy = !ready || wr_wait || wr;

always @(posedge clk) begin
	command <= NOP;
	drive   <= 0;
	bg_ok   <= 0;
	obj_ok  <= 0;
	age     <= (age == 9'd319) ? 9'd0 : age + 1'd1;
	if (age == 9'd319) due <= 1;
	if (bg_rd)  bg_wait  <= 1;
	if (obj_rd) obj_wait <= 1;
	if (wr) begin wr_wait <= 1; w_a <= wr_a; w_hi <= wr_hi; w_d <= wr_d; end

	if (!ready) begin
		boot <= boot + 1'd1;
		a    <= 13'h0400;
		if (boot == 14'd12000) command <= PRECHARGE;
		if (boot[13:8] >= 6'd50 && boot[13:8] < 6'd58 && boot[7:0] == 0) command <= REFRESH;
		if (boot == 14'd15000) begin command <= MODE; a <= 13'b000_1_00_010_0_001; end  // CL 2, reads 2 words, writes 1
		state <= 0; bg_wait <= 0; obj_wait <= 0;
	end
	else case (state)
	4'd0: begin
		if (due)          begin command <= REFRESH; due <= 0; job <= 2'd3; state <= 4'd1; end
		else if (bg_wait) begin command <= ACTIVE; a <= {4'd0, 1'b1, bg_a[15:8]};  word <= {1'b1, bg_a, 1'b0};  job <= 2'd0; bg_wait <= 0;  state <= 4'd1; end
		else if (obj_wait)begin command <= ACTIVE; a <= {4'd0, 1'b0, obj_a[15:8]}; word <= {1'b0, obj_a, 1'b0}; job <= 2'd1; obj_wait <= 0; state <= 4'd1; end
		else if (wr_wait) begin command <= ACTIVE; a <= {4'd0, w_a[17:9]};         word <= w_a;                 job <= 2'd2; state <= 4'd1; end
	end
	4'd2: begin
		// A10 closes the row afterwards
		if (job == 2'd2) begin command <= WRITE; a <= {~w_hi, w_hi, 1'b1, 1'b0, word[8:0]}; q <= {w_d, w_d}; drive <= 1; end
		else if (job != 2'd3) begin command <= READ; a <= {2'b00, 1'b1, 1'b0, word[8:0]}; end
		state <= 4'd3;
	end
	4'd5: begin first <= sampled; state <= 4'd6; end
	4'd6: begin
		if (job == 2'd0) begin bg_q  <= {sampled, first}; bg_ok  <= 1; end
		if (job == 2'd1) begin obj_q <= {sampled, first}; obj_ok <= 1; end
		if (job == 2'd2) wr_wait <= 0;
		state <= 4'd0;
	end
	default: state <= state + 1'd1;
	endcase
end

endmodule
