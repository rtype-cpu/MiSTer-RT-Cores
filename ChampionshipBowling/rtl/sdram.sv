//
// SDRAM at 48 MHz, CAS latency 2, single words. The chip gets the inverted clock and its data is
// taken at the falling edge of clk.
// Bank 1 holds the pictures, bank 2 the sound samples, so a sample can start while the bank of the
// pictures still closes.
//
module sdram (
	input             clk,
	input             init,         // starts the chip again
	output reg        ready = 0,

	// sound samples: one byte
	input             pcm_req,      // one clock
	input      [19:0] pcm_addr,
	output reg  [7:0] pcm_q,
	output reg        pcm_ok,       // one clock

	// pictures: the 4 words of one tile row
	input             gfx_req,      // stays until gfx_ack
	input      [15:0] gfx_addr,     // tile, row
	output reg        gfx_ack,
	output reg [63:0] gfx_q,        // first word in the lowest bits
	output reg        gfx_ok,       // one clock, gfx_q complete

	// loading
	input             wr_req,       // stays until wr_ack
	input             wr_pcm,       // 1: samples
	input      [19:0] wr_addr,      // byte
	input       [7:0] wr_data,
	output reg        wr_ack,

	inout      [15:0] SDRAM_DQ,
	output reg [12:0] SDRAM_A,
	output reg  [1:0] SDRAM_BA,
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
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;

reg [15:0] dq_in;
always @(negedge clk) dq_in <= SDRAM_DQ;

localparam [2:0] IDLE = 0, PCM = 1, GFX = 2, WR = 3, RFSH = 4, START = 5;
reg  [2:0] op = START;
reg  [3:0] cnt = 0;
reg [13:0] boot = 0;
reg  [3:0] gap = 0;
reg  [8:0] rtimer = 0;
reg        rfsh_need = 0;
reg  [2:0] quiet = 0;               // clocks until all banks are closed
reg        pcm_wait = 0;
reg        pcm_lsb;
reg [19:0] pa, wa;
reg [15:0] ga;
reg  [7:0] wd;
reg  [3:0] tag [0:2];               // reads under way: 8 = sample, 1..4 = picture words, 0 = none

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	gfx_ack <= 0; gfx_ok <= 0; wr_ack <= 0; pcm_ok <= 0;
	tag[0] <= 0; tag[1] <= tag[0]; tag[2] <= tag[1];
	if (quiet != 0) quiet <= quiet - 1'd1;

	if (pcm_req) begin pcm_wait <= 1; pa <= pcm_addr; end

	rtimer <= rtimer == 9'd359 ? 9'd0 : rtimer + 1'd1;
	if (rtimer == 9'd359) rfsh_need <= 1;

	if (tag[2] == 4'd8) begin pcm_q <= pcm_lsb ? dq_in[15:8] : dq_in[7:0]; pcm_ok <= 1; end
	else if (tag[2] != 0) begin
		gfx_q <= {dq_in, gfx_q[63:16]};
		gfx_ok <= tag[2] == 4'd4;
	end

	cnt <= cnt + 1'd1;
	case (op)
	START: begin
		cnt <= 0; ready <= 0; dqm <= 2'b11;
		boot <= boot + 1'd1;
		if (boot == 14'd12000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		gap <= boot < 14'd12000 || gap == 4'd9 ? 4'd0 : gap + 1'd1;
		if (gap == 4'd9 && boot < 14'd12085) cmd <= REF;                // 8 refreshes, 10 clocks apart
		if (boot == 14'd12100) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd12110) begin op <= IDLE; ready <= 1; end
	end
	PCM: if (cnt == 1) begin
		cmd <= READ; SDRAM_A <= {4'b0010, pa[9:1]}; tag[0] <= 4'd8; pcm_lsb <= pa[0];
		op <= IDLE; quiet <= 3'd3;
	end
	GFX: if (cnt != 0) begin
		cmd <= READ; SDRAM_A <= {2'b00, cnt == 4, 1'b0, ga[6:0], cnt[1:0] - 2'd1}; tag[0] <= cnt;
		if (cnt == 4) begin op <= IDLE; quiet <= 3'd3; end
	end
	WR: if (cnt == 1) begin
		cmd <= WRITE; SDRAM_A <= {~wa[0], wa[0], 2'b10, wa[9:1]}; dqm <= {~wa[0], wa[0]};
		dq_oe <= 1; dq_out <= {wd, wd};
	end else if (cnt == 5) op <= IDLE;
	RFSH: if (cnt == 4) op <= IDLE;
	default: ;
	endcase

	if (op == IDLE) begin
		cnt <= 0;
		if (pcm_wait) begin
			if (quiet < 3) begin     // time from one sample's row to the next
				op <= PCM; cmd <= ACT; SDRAM_BA <= 2'd2; pcm_wait <= 0;
				SDRAM_A <= {3'd0, pa[19:10]};
			end
		end else if (rfsh_need) begin
			if (quiet == 0) begin op <= RFSH; cmd <= REF; rfsh_need <= 0; end
		end else if (gfx_req & ~gfx_ack & quiet == 0) begin
			op <= GFX; cmd <= ACT; SDRAM_BA <= 2'd1; gfx_ack <= 1;
			ga <= gfx_addr; SDRAM_A <= {4'd0, gfx_addr[15:7]};
		end else if (wr_req & ~wr_ack & quiet == 0) begin
			op <= WR; cmd <= ACT; SDRAM_BA <= wr_pcm ? 2'd2 : 2'd1; wr_ack <= 1;
			wa <= wr_addr; wd <= wr_data; SDRAM_A <= {3'd0, wr_addr[19:10]};
		end
	end

	if (init) begin op <= START; ready <= 0; boot <= 0; pcm_wait <= 0; end
end

endmodule
