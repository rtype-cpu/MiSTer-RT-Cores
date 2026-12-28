//
// SDRAM at 80 MHz, CAS latency 2. The chip gets the inverted clock and its data is taken at the falling
// edge of clk. All requests come from the 40 MHz side, which runs in step with this clock.
// Bank 0: main program, bank 1: object board, bank 2: disk.
//
module sdram
(
	input             clk,           // 80 MHz
	input             clk_sys,       // 40 MHz
	input             init,
	output reg        ready,

	// 0 main processor, 1 object processor, 2 disk, 3 loader. One byte each, req is one clock.
	// busy goes up with the request and down when the data is there, or the write is done.
	input       [3:0] req,
	input       [3:0] we,
	input      [23:0] addr0, addr1, addr2, addr3,     // bit 23..22: bank
	input       [7:0] din0, din1, din2, din3,
	output reg  [7:0] q0, q1, q2,
	output      [3:0] busy,
	output reg  [3:0] ok,            // one clock of clk_sys

	// blitter: 8 bytes
	input             blt_req,
	input      [17:0] blt_addr,
	output reg [63:0] blt_q,
	output reg        blt_ok,        // one clock of clk_sys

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

////////////////////   REQUESTS, 40 MHz   ////////////////////

reg  [4:0] r_tog = 0, a_tog = 0, a_sys = 0;      // 4 = blitter
reg [23:0] r_addr [0:3];
reg  [7:0] r_din  [0:3];
reg  [3:0] r_we;
reg [17:0] r_blt;
always @(posedge clk_sys) begin
	a_sys <= a_tog;
	for (int i = 0; i < 4; i++) if (req[i]) begin r_tog[i] <= ~r_tog[i]; r_we[i] <= we[i]; end
	if (req[0]) begin r_addr[0] <= addr0; r_din[0] <= din0; end
	if (req[1]) begin r_addr[1] <= addr1; r_din[1] <= din1; end
	if (req[2]) begin r_addr[2] <= addr2; r_din[2] <= din2; end
	if (req[3]) begin r_addr[3] <= addr3; r_din[3] <= din3; end
	if (blt_req) begin r_tog[4] <= ~r_tog[4]; r_blt <= blt_addr; end
	ok     <= a_tog[3:0] ^ a_sys[3:0];
	blt_ok <= a_tog[4] ^ a_sys[4];
end
assign busy = r_tog[3:0] ^ a_sys[3:0];

////////////////////   CHIP, 80 MHz   ////////////////////

reg  [2:0] cmd = NOP;
reg  [1:0] dqm = 2'b11;
reg        dq_oe = 0;
reg [15:0] dq_out;
assign {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = cmd;
assign {SDRAM_DQMH, SDRAM_DQML} = dqm;
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;

// The chip gets its clock half a clock late, so the word is read 1.5 clocks after the edge that sends it.
reg [15:0] dq_in;
always @(posedge clk) dq_in <= SDRAM_DQ;

reg  [4:0] started = 0;                          // the last request of each kind that was begun
wire [4:0] want = r_tog ^ started;
reg  [2:0] who;
reg [23:0] ad;
reg  [7:0] wd;
reg        wr_op;
reg  [3:0] cnt = 0;
reg        idle = 0, refresh = 0, rfsh_need = 0, booting = 1;
reg [14:0] boot = 0;
reg  [9:0] rtimer = 0;

wire [2:0] pick = want[0] ? 3'd0 : want[1] ? 3'd1 : want[4] ? 3'd4 : want[2] ? 3'd2 : 3'd3;
wire [23:0] pick_ad = pick[2] ? {2'd1, 4'd0, r_blt} : r_addr[pick[1:0]];

wire do_wr = ~booting & ~idle & ~refresh & ~who[2] & wr_op & (cnt == 4'd1);
always @(posedge clk) begin dq_oe <= do_wr; dq_out <= {wd, wd}; end

always @(posedge clk) begin
	cmd <= NOP; dqm <= 2'b00;
	cnt <= cnt + 1'd1;
	rtimer <= rtimer == 10'd599 ? 10'd0 : rtimer + 1'd1;
	if (rtimer == 10'd599) rfsh_need <= 1;

	if (booting) begin
		idle <= 0; ready <= 0; dqm <= 2'b11; refresh <= 0;
		boot <= boot + 1'd1;
		if (boot == 15'd20000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 15'd20010 || boot == 15'd20020) cmd <= REF;
		if (boot == 15'd20030) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 15'd20040) begin booting <= 0; idle <= 1; ready <= 1; end
	end
	else if (idle) begin
		cnt <= 0;
		if (rfsh_need & want[1:0] == 0) begin idle <= 0; refresh <= 1; rfsh_need <= 0; cmd <= REF; end
		else if (want != 0) begin
			idle <= 0; who <= pick; started[pick] <= r_tog[pick];
			ad <= pick_ad; wd <= r_din[pick[1:0]]; wr_op <= ~pick[2] & r_we[pick[1:0]];
			cmd <= ACT; SDRAM_BA <= pick_ad[23:22]; SDRAM_A <= {1'b0, pick_ad[21:10]};
		end
	end
	else if (refresh) begin
		if (cnt == 4'd5) begin idle <= 1; refresh <= 0; end
	end
	else if (who[2]) begin                                   // four words
		// the column goes out 2..5 clocks after the row, the words come back 4 clocks after that
		if (cnt >= 4'd1 && cnt <= 4'd4) begin cmd <= READ; SDRAM_A <= {2'b00, cnt == 4'd4, 1'b0, ad[9:3], cnt[1:0] - 2'd1}; end
		if (cnt >= 4'd5 && cnt <= 4'd8) blt_q <= {dq_in, blt_q[63:16]};
		if (cnt == 4'd8) begin a_tog[4] <= started[4]; idle <= 1; end
	end
	else if (wr_op) begin
		if (cnt == 4'd1) begin
			cmd <= WRITE; SDRAM_A <= {~ad[0], ad[0], 2'b10, ad[9:1]}; dqm <= {~ad[0], ad[0]};
			a_tog[who[1:0]] <= started[who[1:0]];
		end
		if (cnt == 4'd5) idle <= 1;
	end
	else begin
		// one clock later than it could be, so that the row stays open long enough
		if (cnt == 4'd2) begin cmd <= READ; SDRAM_A <= {4'b0010, ad[9:1]}; end
		if (cnt == 4'd6) begin
			case (who[1:0])
				2'd0: q0 <= ad[0] ? dq_in[15:8] : dq_in[7:0];
				2'd1: q1 <= ad[0] ? dq_in[15:8] : dq_in[7:0];
				2'd2: q2 <= ad[0] ? dq_in[15:8] : dq_in[7:0];
				default: ;
			endcase
			a_tog[who[1:0]] <= started[who[1:0]];
			idle <= 1;
		end
	end

	if (init) begin booting <= 1; boot <= 0; end
end
endmodule
