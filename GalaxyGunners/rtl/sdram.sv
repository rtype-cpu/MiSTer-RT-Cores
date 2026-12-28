//
// SDRAM at 48 MHz, CAS latency 2, single words. The chip gets the inverted clock and its data is
// taken at the falling edge of clk.
// Bank 0 holds the main program, bank 1 the pictures, so a program read can start while the bank
// of the pictures still closes.
//
module sdram (
	input             clk,
	input             init,         // the clock is not steady: the start of the chip waits
	input             restart,      // one clock: starts the chip again after the access under way
	output reg        ready,

	// program: one word. The data stays until the next request.
	input             rom_req,      // one clock
	input      [16:0] rom_addr,     // word
	output reg [15:0] rom_q,
	output reg        rom_ok,

	// pictures: 6 words of one tile row
	input             gfx_req,      // stays until gfx_ack
	input      [17:0] gfx_addr,     // tile, row
	output reg        gfx_ack,
	output reg [95:0] gfx_q,        // first word in the lowest bits
	output reg        gfx_ok,       // one clock, gfx_q complete

	// loading
	input             wr_req,       // stays until wr_ack
	input             wr_bank,
	input      [21:0] wr_addr,      // byte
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

localparam [2:0] IDLE = 0, ROM = 1, GFX = 2, WR = 3, RFSH = 4, START = 5;
reg  [2:0] op = START;
reg  [3:0] cnt = 0;
reg [13:0] boot = 0;
reg        again = 0;
reg  [8:0] rtimer = 0;
reg        rfsh_need = 0;
reg  [2:0] quiet = 0;               // clocks until all banks are closed
reg        rom_wait = 0;
reg [16:0] ra;
reg [20:0] ga;
reg [21:0] wa;
reg  [7:0] wd;
reg  [3:0] tag [0:2];               // reads under way: 8 = program, 1..6 = picture words, 0 = none

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	gfx_ack <= 0; gfx_ok <= 0; wr_ack <= 0;
	tag[0] <= 0; tag[1] <= tag[0]; tag[2] <= tag[1];
	if (quiet != 0) quiet <= quiet - 1'd1;

	if (rom_req) begin rom_wait <= 1; rom_ok <= 0; ra <= rom_addr; end

	rtimer <= rtimer == 9'd359 ? 9'd0 : rtimer + 1'd1;
	if (rtimer == 9'd359) rfsh_need <= 1;

	if (tag[2] == 4'd8) begin rom_q <= dq_in; rom_ok <= ~rom_req; end
	else if (tag[2] != 0) begin
		gfx_q <= {dq_in, gfx_q[95:16]};
		gfx_ok <= tag[2] == 4'd6;
	end

	cnt <= cnt + 1'd1;
	case (op)
	START: begin
		cnt <= 0; ready <= 0; dqm <= 2'b11;
		boot <= boot + 1'd1;
		if (boot == 14'd12000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		case (boot)
			14'd12010, 14'd12020, 14'd12030, 14'd12040, 14'd12050, 14'd12060, 14'd12070, 14'd12080: cmd <= REF;
			default: ;
		endcase
		if (boot == 14'd12090) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 14'd12100) begin op <= IDLE; ready <= 1; end
		if (again) begin op <= START; ready <= 0; boot <= 0; again <= 0; end
	end
	ROM: if (cnt == 1) begin
		cmd <= READ; SDRAM_A <= {4'b0010, ra[8:0]}; tag[0] <= 4'd8;
		op <= IDLE; quiet <= 3'd3;
	end
	GFX: if (cnt != 0) begin
		cmd <= READ; SDRAM_A <= {2'b00, cnt == 6, 1'b0, ga[8:3], cnt[2:0] - 3'd1}; tag[0] <= cnt;
		if (cnt == 6) begin op <= IDLE; quiet <= 3'd3; end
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
		if (again) begin
			if (quiet == 0) begin op <= START; boot <= 0; again <= 0; rom_wait <= 0; rom_ok <= 0; end
		end else if (rom_wait | rom_req) begin
			op <= ROM; cmd <= ACT; SDRAM_BA <= 2'd0; rom_wait <= 0;
			SDRAM_A <= {5'd0, rom_req ? rom_addr[16:9] : ra[16:9]};
		end else if (rfsh_need) begin
			if (quiet == 0) begin op <= RFSH; cmd <= REF; rfsh_need <= 0; end
		end else if (gfx_req & ~gfx_ack & quiet == 0) begin
			op <= GFX; cmd <= ACT; SDRAM_BA <= 2'd1; gfx_ack <= 1;
			ga <= {gfx_addr, 3'd0}; SDRAM_A <= {1'b0, gfx_addr[17:6]};
		end else if (wr_req & ~wr_ack & quiet == 0) begin
			op <= WR; cmd <= ACT; SDRAM_BA <= {1'b0, wr_bank}; wr_ack <= 1;
			wa <= wr_addr; wd <= wr_data; SDRAM_A <= {1'b0, wr_addr[21:10]};
		end
	end

	if (restart) begin again <= 1; ready <= 0; end
	if (init) begin op <= START; ready <= 0; boot <= 0; again <= 0; rom_wait <= 0; rom_ok <= 0; end
end

endmodule
