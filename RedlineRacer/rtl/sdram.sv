//
// SDRAM at 57.27 MHz, CAS latency 2, one word at a time, every access closes its row. The chip gets the
// inverted clock and its data is taken at the falling edge of clk.
//
module sdram
(
	input             clk,
	input             init,         // no steady clock yet: waits, then starts the chip
	input             again,        // one clk: closes everything and starts the chip once more
	output reg        ready,

	input             map_req,      // one clk; background map
	input      [18:0] map_a,
	output reg  [7:0] map_q,

	input             m_req, s_req, // the processors: stay until the word is there
	input      [18:1] m_a, s_a,
	output reg [15:0] m_q, s_q,
	output reg        m_ok, s_ok,   // one clk
	output reg [16:1] m_t, s_t,     // the address this word belongs to

	input             n_req,        // sound board, the same way
	input      [16:1] n_a,
	output reg [15:0] n_q,
	output reg        n_ok,
	output reg [16:1] n_t,

	input             wr_req,       // stays until wr_ack
	input      [19:0] wr_a,
	input       [7:0] wr_d,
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

localparam [2:0] IDLE = 0, MAP = 1, MST = 2, SLV = 3, WR = 4, RFSH = 5, START = 6, SND = 7;
reg  [2:0] op = START;
reg  [2:0] cnt = 0;
reg [13:0] boot = 0;
reg  [8:0] rtimer = 0;
reg        rfsh = 0, map_w = 0, turn = 0, anew = 0;
reg [18:0] ma;
reg [19:0] a;
always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	m_ok <= 0; s_ok <= 0; n_ok <= 0; wr_ack <= 0;
	if (map_req) begin map_w <= 1; ma <= map_a; end
	rtimer <= rtimer == 9'd400 ? 9'd0 : rtimer + 1'd1;
	if (rtimer == 9'd400) rfsh <= 1;

	cnt <= cnt + 1'd1;
	case (op)
	START: begin
		cnt <= 0; ready <= 0; dqm <= 2'b11;
		boot <= boot + 1'd1;
		// 209 us of rest, close all, eight refreshes, mode
		if (boot == 14'd12000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 14'd12010 || boot == 14'd12020 || boot == 14'd12030 || boot == 14'd12040 ||
			boot == 14'd12050 || boot == 14'd12060 || boot == 14'd12070 || boot == 14'd12080) cmd <= REF;
		if (boot == 14'd12090) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd12100) begin op <= IDLE; ready <= 1; end
	end
	MAP, MST, SLV, SND: begin
		if (cnt == 1) begin cmd <= READ; SDRAM_A <= {4'b0010, a[9:1]}; end
		if (cnt == 4) begin
			if (op == MAP) map_q <= a[0] ? dq_in[15:8] : dq_in[7:0];
			if (op == MST) begin m_q <= dq_in; m_ok <= 1; m_t <= a[16:1]; end
			if (op == SLV) begin s_q <= dq_in; s_ok <= 1; s_t <= a[16:1]; end
			if (op == SND) begin n_q <= dq_in; n_ok <= 1; n_t <= a[16:1]; end
			op <= IDLE;
		end
	end
	WR: begin
		if (cnt == 1) begin cmd <= WRITE; SDRAM_A <= {~a[0], a[0], 2'b10, a[9:1]}; dqm <= {~a[0], a[0]}; dq_oe <= 1; dq_out <= {wr_d, wr_d}; end
		if (cnt == 5) begin op <= IDLE; wr_ack <= 1; end
	end
	RFSH: if (cnt == 4) op <= IDLE;
	default: ;
	endcase

	if (op == IDLE) begin
		cnt <= 0;
		SDRAM_BA <= 0;
		if (anew)                  begin op <= START; boot <= 0; anew <= 0; ready <= 0; map_w <= 0; end
		else if (map_w)            begin op <= MAP; a <= {1'b0, ma};  cmd <= ACT; SDRAM_A <= {4'd0, ma[18:10]};  map_w <= map_req; end
		else if (rfsh)             begin op <= RFSH; cmd <= REF; rfsh <= 0; end
		else if (m_req & ~m_ok & (turn | ~s_req | s_ok)) begin op <= MST; a <= {1'b0, m_a, 1'b0}; cmd <= ACT; SDRAM_A <= {4'd0, m_a[18:10]}; turn <= 0; end
		else if (s_req & ~s_ok)    begin op <= SLV; a <= {1'b0, s_a, 1'b0}; cmd <= ACT; SDRAM_A <= {4'd0, s_a[18:10]}; turn <= 1; end
		else if (n_req & ~n_ok)    begin op <= SND; a <= {3'b100, n_a, 1'b0}; cmd <= ACT; SDRAM_A <= {6'b000100, n_a[16:10]}; end
		else if (wr_req & ~wr_ack) begin op <= WR;  a <= wr_a;        cmd <= ACT; SDRAM_A <= {3'd0, wr_a[19:10]}; end
	end
	if (again) begin anew <= 1; ready <= 0; end
	if (init) begin op <= START; boot <= 0; map_w <= 0; anew <= 0; ready <= 0; end
end
endmodule

// The PLL may give clocks before it is locked, and what the memory chip is told then can be lost. It would keep the
// mode of the core that ran before. So the start waits for 2.3 ms of steady lock, and begins anew if the lock is lost.
// Before the ROMs come the chip is started once more.
module mem_start
(
	input      clk, locked, load,       // load: the ROMs are being sent
	output     init,
	output reg again
);
parameter W = 17;
reg   [1:0] lk = 0;
reg [W-1:0] n = 0;
reg         load_o = 0;
assign init = ~&n;
always @(posedge clk) begin
	lk <= {lk[0], locked};
	if (~lk[1]) n <= 0; else if (init) n <= n + 1'd1;
	load_o <= load; again <= load & ~load_o & ~init;
end
endmodule

// One word kept for a processor. It goes with the address it was read from: a processor that is reset
// in the middle of a read has another address when the word comes.
module rom_word
(
	input             clk, reset,
	input             rd,
	input      [16:0] a,
	output      [7:0] q,
	output reg        ok,           // q was right one clk ago already
	output            req,
	input             got,
	input      [16:1] t,
	input      [15:0] d
);
reg [16:1] tag; reg [15:0] w; reg v = 0;
wire hit = v & tag == a[16:1];
assign q   = a[0] ? w[15:8] : w[7:0];
assign req = rd & ~hit;
always @(posedge clk) begin
	ok <= rd & hit;
	if (got) begin w <= d; tag <= t; v <= 1; end
	if (reset) v <= 0;
end
endmodule
