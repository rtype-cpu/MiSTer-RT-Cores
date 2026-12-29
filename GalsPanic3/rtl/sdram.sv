//============================================================================
//  SDRAM at 57.27 MHz, CAS latency 2, for many users
//
//  A request reads or writes 1 to 8 words of one row. The chip gets the
//  inverted clock and its data is taken at the falling edge of clk.
//  Lower port number = served first.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram #(parameter N = 9)
(
	input                 clk,
	input                 init,      // starts the chip again
	output reg            ready = 0,

	input         [N-1:0] req,       // stays until ack
	input         [N-1:0] we,
	input  [N-1:0][23:0]  addr,      // word: bank, row, column
	input  [N-1:0] [2:0]  len,       // words - 1, must stay in the row
	input  [N-1:0][15:0]  wdata,     // word number widx of a write
	input  [N-1:0] [1:0]  wmask,     // 1 = write this byte
	output reg    [N-1:0] ack,       // reading: accepted. Writing: all words written
	output reg      [2:0] widx,

	output reg     [15:0] rdata,
	output reg    [N-1:0] rvalid,
	output reg            rlast,

	inout          [15:0] SDRAM_DQ,
	output reg     [12:0] SDRAM_A,
	output reg      [1:0] SDRAM_BA,
	output                SDRAM_DQML,
	output                SDRAM_DQMH,
	output                SDRAM_nCS,
	output                SDRAM_nRAS,
	output                SDRAM_nCAS,
	output                SDRAM_nWE,
	output                SDRAM_CKE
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

localparam [2:0] START = 0, IDLE = 1, ROW = 2, RD = 3, WR = 4, REST = 5;
reg   [2:0] op = START;
reg  [13:0] boot = 0;
reg   [8:0] rtimer = 0;
reg   [2:0] owed = 0;               // refreshes to do
reg   [2:0] rest = 0;
reg   [1:0] last_ba = 0;
reg         fresh = 0;              // the bank of the last access still closes
reg [N-1:0] own, own_n;
reg   [8:0] col;
reg   [2:0] left;
reg         wr;

// reads under way
reg [N-1:0] t0, t1, t2;
reg         l0, l1, l2;

// the user served next
reg         any, s_we;
reg  [23:0] s_addr;
reg   [2:0] s_len;
wire [N-1:0] ask = req & ~ack;
always @* begin
	any = 0; own_n = 0; s_we = 0; s_addr = 0; s_len = 0;
	for (int i = N - 1; i >= 0; i--) if (ask[i]) begin
		any = 1; own_n = 0; own_n[i] = 1'b1; s_we = we[i]; s_addr = addr[i]; s_len = len[i];
	end
end

// Simulation only: the memory answers at random times
`ifdef CHK
reg       stall = 0;
int       still = 0;
always @(posedge clk) begin
	stall <= still != 0 || $urandom % 2 == 0;
	if (still != 0) still <= still - 1; else if ($urandom % 256 == 0) still <= $urandom % 80;
end
`else
wire      stall = 0;
`endif

reg [15:0] wd;
reg  [1:0] wm;
always @* begin
	wd = 0; wm = 0;
	for (int i = 0; i < N; i++) if (own[i]) begin wd = wd | wdata[i]; wm = wm | wmask[i]; end
end

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00; ack <= 0;
	t0 <= 0; t1 <= t0; t2 <= t1; l0 <= 0; l1 <= l0; l2 <= l1;
	rvalid <= t2; rlast <= l2; rdata <= dq_in;
	fresh <= 0;

	rtimer <= rtimer == 9'd440 ? 9'd0 : rtimer + 1'd1;
	if (rtimer == 9'd440 && owed != 7) owed <= owed + 1'd1;

	case (op)
	START: begin
		ready <= 0; dqm <= 2'b11; owed <= 0;
		boot <= boot + 1'd1;
		if (boot == 14'd12000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 14'd12010 || boot == 14'd12020) cmd <= REF;
		if (boot == 14'd12030) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd12040) begin op <= IDLE; ready <= 1; end
	end

	IDLE:
		if (owed != 0) begin
			// one more clock for the row of the last access to close
			if (!fresh) begin cmd <= REF; owed <= owed - 1'd1; op <= REST; rest <= 3'd3; end
		end
		else if (any && !stall && !(fresh && s_addr[23:22] == last_ba)) begin
			cmd <= ACT; {SDRAM_BA, SDRAM_A} <= s_addr[23:9];
			own <= own_n; col <= s_addr[8:0]; left <= s_len; wr <= s_we; last_ba <= s_addr[23:22];
			widx <= 0;
			if (!s_we) ack <= own_n;
			op <= ROW;
		end

	ROW: op <= wr ? WR : RD;

	RD: begin
		cmd <= READ; SDRAM_A <= {2'b00, left == 0, 1'b0, col};
		t0 <= own; l0 <= left == 0;
		col <= col + 1'd1; left <= left - 1'd1;
		if (left == 0) begin op <= REST; rest <= 0; end
	end

	WR: begin
		cmd <= WRITE; SDRAM_A <= {~wm, left == 0, 1'b0, col}; dqm <= ~wm;
		dq_oe <= 1; dq_out <= wd;
		col <= col + 1'd1; left <= left - 1'd1; widx <= widx + 1'd1;
		if (left == 0) begin op <= REST; rest <= 3'd1; ack <= own; end
	end

	REST: begin
		rest <= rest - 1'd1;
		if (rest == 0) begin op <= IDLE; fresh <= 1; end
	end
	default: ;
	endcase

	if (init) begin op <= START; boot <= 0; end
end

endmodule
