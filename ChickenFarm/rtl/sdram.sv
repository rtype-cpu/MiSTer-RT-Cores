//============================================================================
//  SDRAM at 90.3 MHz, CAS latency 2, one word for each command
//
//  clk_mem is twice clk, from the same PLL. The chip has its own clock, which
//  is late against clk_mem (see pll_0002.v); its data is taken three clocks
//  after the read command. In order: refresh, processor, sound, loading,
//  pictures (groups of 8 words).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk, clk_mem,
	input             init,         // starts the chip again
	output reg        ready,

	input             cpu_rd, cpu_wr,   // stay until cpu_ok
	input      [22:0] cpu_addr,     // word
	input      [15:0] cpu_d,
	output reg [15:0] cpu_q,
	output reg        cpu_ok,       // one clock of clk

	input             snd_rd,       // stays until snd_ok
	input      [23:0] snd_addr,     // byte
	output reg  [7:0] snd_q,
	output reg        snd_ok,

	input             gfx_rd,       // stays until gfx_take
	input      [18:0] gfx_addr,     // group of 8 words
	output reg        gfx_take, gfx_done,
	output reg        gfx_we,       // these three with clk_mem
	output reg  [4:0] gfx_wa,
	output reg [15:0] gfx_wd,
	input             gfx_reset,

	input             ld_wr,        // stays until ld_ok
	input      [22:0] ld_addr,      // word
	input      [15:0] ld_d,
	output reg        ld_ok,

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
(* useioff = 1 *) reg [15:0] dq_out;
reg        dq_oe = 0;
assign {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = cmd;
assign {SDRAM_DQMH, SDRAM_DQML} = 2'b00;
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;

(* useioff = 1 *) reg [15:0] dq_in;
always @(posedge clk_mem) dq_in <= SDRAM_DQ;

localparam [2:0] START = 0, IDLE = 1, ONE = 2, GROUP = 3, RFSH = 4;
localparam [1:0] CPU = 0, SND = 1, LOAD = 2;
reg  [2:0] op = START;
reg  [3:0] cnt = 0;
reg [14:0] boot = 0;
reg  [9:0] rtimer = 0;
reg        rfsh_need = 0;
reg  [1:0] who;
reg        write, odd;
reg [22:0] a;
reg [15:0] d;

// what is done, as levels that change; clk turns them into pulses
reg        t_cpu = 0, t_snd = 0, t_ld = 0, t_take = 0, t_done = 0;
reg        s_cpu = 0, s_snd = 0, s_ld = 0, s_take = 0, s_done = 0;
always @(posedge clk) begin
	s_cpu <= t_cpu; s_snd <= t_snd; s_ld <= t_ld; s_take <= t_take; s_done <= t_done;
	cpu_ok <= s_cpu ^ t_cpu; snd_ok <= s_snd ^ t_snd; ld_ok <= s_ld ^ t_ld; gfx_take <= s_take ^ t_take; gfx_done <= s_done ^ t_done;
end

// a request that is taken or already served still stands for some clocks
reg  [2:0] w_cpu = 0, w_snd = 0, w_ld = 0, w_gfx = 0;
wire       q_cpu = (cpu_rd | cpu_wr) & (w_cpu == 0);
wire       q_snd = snd_rd & (w_snd == 0);
wire       q_ld  = ld_wr & (w_ld == 0);
wire       q_gfx = gfx_rd & (w_gfx == 0);

// the data is in dq_in three clocks after the command
reg  [3:0] p_cpu = 0, p_snd = 0, p_grp = 0, p_end = 0;
reg  [4:0] wa = 0;
always @(posedge clk_mem) begin
	p_cpu <= {p_cpu[2:0], (op == ONE) & (cnt == 2) & ~write & (who == CPU)};
	p_snd <= {p_snd[2:0], (op == ONE) & (cnt == 2) & ~write & (who == SND)};
	p_grp <= {p_grp[2:0], (op == GROUP) & (cnt >= 1) & (cnt <= 8)};
	p_end <= {p_end[2:0], (op == GROUP) & (cnt == 8)};
	gfx_we <= p_grp[3]; gfx_wa <= wa; gfx_wd <= dq_in;
	if (p_grp[3]) wa <= wa + 1'd1;
	if (gfx_reset) begin wa <= 0; p_grp <= 0; p_end <= 0; gfx_we <= 0; end
end

always @(posedge clk_mem) begin
	cmd <= NOP; dq_oe <= 0;

	rtimer <= (rtimer == 10'd699) ? 10'd0 : rtimer + 1'd1;     // 8192 in 63.5 ms
	if (rtimer == 10'd699) rfsh_need <= 1;
	if (w_cpu != 0) w_cpu <= w_cpu - 1'd1;
	if (w_snd != 0) w_snd <= w_snd - 1'd1;
	if (w_ld  != 0) w_ld  <= w_ld  - 1'd1;
	if (w_gfx != 0) w_gfx <= w_gfx - 1'd1;

	if (p_cpu[3]) begin cpu_q <= dq_in; t_cpu <= ~t_cpu; w_cpu <= 3'd7; end
	if (p_snd[3]) begin snd_q <= odd ? dq_in[15:8] : dq_in[7:0]; t_snd <= ~t_snd; w_snd <= 3'd7; end
	if (p_end[3]) t_done <= ~t_done;

	cnt <= cnt + 1'd1;
	case (op)
	START: begin
		ready <= 0; cnt <= 0;
		boot <= boot + 1'd1;
		if (boot == 15'd24000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 15'd24010 || boot == 15'd24020) cmd <= REF;
		if (boot == 15'd24030) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 15'd24040) begin op <= IDLE; ready <= 1; end
	end
	IDLE: begin
		cnt <= 0; write <= 0;
		if (rfsh_need) begin
			op <= RFSH; cmd <= REF; rfsh_need <= 0;
		end else if (q_cpu) begin
			op <= ONE; cmd <= ACT; who <= CPU; write <= cpu_wr; {SDRAM_BA, SDRAM_A} <= {1'b0, cpu_addr[22:9]}; a <= cpu_addr; d <= cpu_d; w_cpu <= 3'd7;
		end else if (q_snd) begin
			op <= ONE; cmd <= ACT; who <= SND; odd <= snd_addr[0]; {SDRAM_BA, SDRAM_A} <= {1'b0, snd_addr[23:10]}; a <= snd_addr[23:1]; w_snd <= 3'd7;
		end else if (q_ld) begin
			op <= ONE; cmd <= ACT; who <= LOAD; write <= 1; {SDRAM_BA, SDRAM_A} <= {1'b0, ld_addr[22:9]}; a <= ld_addr; d <= ld_d; w_ld <= 3'd7;
		end else if (q_gfx) begin
			op <= GROUP; cmd <= ACT; {SDRAM_BA, SDRAM_A} <= {2'b00, gfx_addr[18:6]}; a <= {1'b0, gfx_addr, 3'd0};
			t_take <= ~t_take; w_gfx <= 3'd7;
		end
	end
	// row at 0, command three clocks later, six clocks (66 ns) from row to row
	ONE: begin
		if (cnt == 2) begin
			cmd <= write ? WRITE : READ; SDRAM_A <= {4'b0010, a[8:0]};
			dq_oe <= write; dq_out <= d;
			if (write) begin
				if (who == CPU) begin t_cpu <= ~t_cpu; w_cpu <= 3'd7; end
				else begin t_ld <= ~t_ld; w_ld <= 3'd7; end
			end
		end
		if (cnt == (write ? 4'd6 : 4'd4)) op <= IDLE;
	end
	GROUP: begin
		if (cnt >= 1 && cnt <= 8) begin cmd <= READ; SDRAM_A <= {2'b00, (cnt == 8), 1'b0, a[8:3], 3'(cnt - 4'd1)}; end
		if (cnt == 10) op <= IDLE;
	end
	RFSH: if (cnt == 6) op <= IDLE;
	default: op <= START;
	endcase

	if (init) begin op <= START; boot <= 0; ready <= 0; end
end

endmodule
