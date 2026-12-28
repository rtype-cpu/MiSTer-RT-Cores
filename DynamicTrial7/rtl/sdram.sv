//============================================================================
//  SDRAM at 81 MHz, CAS latency 2, one word for each read command. The chip
//  gets the inverted clock.
//
//  Bank 0 program of the main processor, bank 3 program of the second one and
//  sound samples, banks 1 and 2 the same pictures twice: one copy for the tile
//  layers, one for the sprites. So the four never wait for each other's rows,
//  only for a free command clock, and the processors are first in line there.
//
//  Every row stays open for two reads at least, which gives it its tRAS.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             init,          // starts the chip again
	output reg        ready,
	input             refresh,       // one clock, 9 in each line

	input             main_req,      // one clock; the data stays until the next request
	input      [17:0] main_a,        // word
	output     [15:0] main_q,
	output reg        main_ok,       // on from four clocks before the data
	input             sub_req,
	input      [17:0] sub_a,
	output     [15:0] sub_q,
	output reg        sub_ok,

	input             oki_req,       // stays until oki_ok
	input      [17:3] oki_a,         // 8 bytes
	output reg [63:0] oki_q,
	output reg        oki_ok,        // one clock

	// rows of 8 pixels: tiles, sprites
	input       [1:0] gfx_req,       // stays until gfx_ack
	input      [19:0] gfx_a0, gfx_a1,
	output reg  [1:0] gfx_ack,       // one clock
	output reg  [1:0] gfx_we,        // one clock, in the order of the requests
	output reg [31:0] gfx_q,

	input             wr_req,        // one clock
	input      [22:0] wr_a,          // byte in the ROM image
	input       [7:0] wr_d,
	output reg        wr_busy,

	inout      [15:0] SDRAM_DQ,
	output reg [12:0] SDRAM_A,
	output reg  [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

localparam [2:0] NOP = 3'b111, ACT = 3'b011, READ = 3'b101, WRITE = 3'b100, PRE = 3'b010, REF = 3'b001, MRS = 3'b000;

reg  [2:0] cmd = NOP;
reg  [1:0] dqm = 2'b11;
reg        dq_oe = 0;
reg [15:0] dq_out, dq_in;
assign {SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE} = cmd;
assign {SDRAM_DQMH, SDRAM_DQML} = dqm;
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;
assign SDRAM_DQ  = dq_oe ? dq_out : 16'hZZZZ;
always @(posedge clk) dq_in <= SDRAM_DQ;

reg [14:0] boot = 0;
reg        rf_need = 0;
reg  [3:0] want = 0;                 // program accesses waiting: 0 main, 3 sub
reg  [3:0] open = 0;                 // rows open
reg        rc[0:3];                  // one clock after the opening, tRCD
reg  [1:0] n[0:3];                   // word to read
reg  [2:0] t[0:3];                   // clocks until the bank may be opened
reg        oki_run, rrd;
reg [15:0] lo[0:1];
reg  [8:0] col[0:3];
reg  [4:0] tag0, tag1, tag2, tag3;   // reads under way: {on, bank, word}
reg        to0, to1, to2, to3;       // for the samples
reg [20:0] wa;
reg  [7:0] wd;
reg  [1:0] wbank;
reg  [4:0] wst = 0;
reg        wl, wtwice;
integer    i;

wire       pic_hi = wr_a[22:20] == 3 || wr_a[22:20] == 4;     // second half of the pictures, planes 2 and 3
wire [3:0] free;
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : fr assign free[g] = ~open[g] & t[g] == 0; end endgenerate
wire       idle = &free;
// a processor's word goes on at once. Its first read comes two clocks after the opening, whatever the others do: openings
// are two clocks apart, and its reads go first
reg [15:0] main_r, sub_r;
reg        mo, so;
assign     main_q = tag3 == 5'b10000 ? dq_in : main_r;
assign     sub_q  = tag3 == 5'b11100 && ~to3 ? dq_in : sub_r;
wire [3:0] rd_ok = {open[3] & rc[3], open[2] & rc[2], open[1] & rc[1], open[0] & rc[0]};
reg  [1:0] rb;                       // bank for the read command
always @* rb = rd_ok[0] ? 2'd0 : rd_ok[3] ? 2'd3 : rd_ok[2] ? 2'd2 : 2'd1;
wire       cpu_rd  = rd_ok[0] | (rd_ok[3] & ~oki_run);
wire       gfx_rd  = rd_ok[3] | rd_ok[2] | rd_ok[1];
wire       cpu_act = ~rrd & ((want[0] & free[0]) | (want[3] & free[3]));

wire       last = (rb == 3 && oki_run) ? n[rb] == 3 : n[rb] == 1;

always @(posedge clk) begin
	cmd <= NOP; dq_oe <= 0; dqm <= 2'b00;
	gfx_ack <= 0; gfx_we <= 0; oki_ok <= 0; mo <= 0; so <= 0;
	if (mo) main_ok <= 1;
	if (so) sub_ok <= 1;
	tag0 <= 0; tag1 <= tag0; tag2 <= tag1; tag3 <= tag2;
	to0 <= oki_run; to1 <= to0; to2 <= to1; to3 <= to2;
	for (i = 0; i < 4; i = i + 1) begin
		if (t[i] != 0) t[i] <= t[i] - 1'd1;
		rc[i] <= open[i];
	end
	if (refresh) rf_need <= 1;

	// tag0: the read command is on the pins, tag3: its data is in dq_in
	if (tag3[4]) case (tag3[3:2])
		0: if (~tag3[0]) main_r <= dq_in;
		3: if (to3) begin
				oki_q <= {dq_in, oki_q[63:16]};
				if (tag3[1:0] == 3) oki_ok <= 1;
			end
			else if (~tag3[0]) sub_r <= dq_in;
		default: if (~tag3[0]) lo[tag3[3]] <= dq_in; else begin gfx_q <= {dq_in, lo[tag3[3]]}; gfx_we[tag3[3]] <= 1; end
	endcase

	if (!ready) begin
		dqm <= 2'b11;
		boot <= boot + 1'd1;
		if (boot == 15'd20000) begin cmd <= PRE; SDRAM_A[10] <= 1; end
		if (boot == 15'd20010 || boot == 15'd20020) cmd <= REF;
		if (boot == 15'd20030) begin cmd <= MRS; SDRAM_BA <= 0; SDRAM_A <= 13'b000_1_00_010_0_000; end
		if (boot == 15'd20040) ready <= 1;
	end
	else if (wst > 1 || (wst == 1 && idle)) begin     // loading: starts when all rows are closed, then nothing else goes on
		wst <= wst + 1'd1;
		case (wst)
			8:  begin cmd <= ACT; SDRAM_BA <= wbank; SDRAM_A <= {1'b0, wa[20:9]}; end
			10: begin cmd <= WRITE; SDRAM_A <= {~wl, wl, 2'b10, wa[8:0]}; dqm <= {~wl, wl}; dq_oe <= 1; dq_out <= {wd, wd}; end
			15: if (rf_need) begin cmd <= REF; rf_need <= 0; end
			23: if (wtwice) begin wtwice <= 0; wbank <= 2; wst <= 8; end else begin wst <= 0; wr_busy <= 0; end
			default: ;
		endcase
	end
	else begin
		rrd <= 0;
		if (cpu_rd | (gfx_rd & ~cpu_act)) begin
			cmd <= READ; SDRAM_BA <= rb; SDRAM_A <= {2'b00, last, 1'b0, col[rb]};
			tag0 <= {1'b1, rb, n[rb]}; n[rb] <= n[rb] + 1'd1; col[rb][1:0] <= col[rb][1:0] + 1'd1;
			if (last) begin open[rb] <= 0; t[rb] <= 3'd2; if (rb == 3) oki_run <= 0; end
		end
		else if (rrd || wst != 0) ;                   // two clocks between openings; none while a byte waits to be written
		else if (want[0] & free[0]) begin
			cmd <= ACT; SDRAM_BA <= 0; SDRAM_A <= {4'd0, main_a[17:9]}; col[0] <= main_a[8:0]; n[0] <= 0; mo <= 1; open[0] <= 1; rc[0] <= 0; want[0] <= 0; rrd <= 1;
		end
		else if (want[3] & free[3]) begin
			cmd <= ACT; SDRAM_BA <= 3; SDRAM_A <= {4'd0, sub_a[17:9]}; col[3] <= sub_a[8:0]; n[3] <= 0; so <= 1; open[3] <= 1; rc[3] <= 0; want[3] <= 0; oki_run <= 0; rrd <= 1;
		end
		else if (rf_need) begin
			if (idle) begin
				cmd <= REF; rf_need <= 0;
				for (i = 0; i < 4; i = i + 1) t[i] <= 3'd5;
			end
		end
		else if (oki_req & ~oki_ok & ~oki_run & ~|{tag0[4] & to0, tag1[4] & to1, tag2[4] & to2, tag3[4] & to3} & free[3]) begin
			cmd <= ACT; SDRAM_BA <= 3; SDRAM_A <= {5'b00010, oki_a[17:10]}; col[3] <= {oki_a[9:3], 2'b00}; n[3] <= 0; open[3] <= 1; rc[3] <= 0; oki_run <= 1; rrd <= 1;
		end
		else if (gfx_req[1] & ~gfx_ack[1] & free[2]) begin
			cmd <= ACT; SDRAM_BA <= 2; SDRAM_A <= {1'b0, gfx_a1[19:8]}; col[2] <= {gfx_a1[7:0], 1'b0}; n[2] <= 0; open[2] <= 1; rc[2] <= 0; gfx_ack[1] <= 1; rrd <= 1;
		end
		else if (gfx_req[0] & ~gfx_ack[0] & free[1]) begin
			cmd <= ACT; SDRAM_BA <= 1; SDRAM_A <= {1'b0, gfx_a0[19:8]}; col[1] <= {gfx_a0[7:0], 1'b0}; n[1] <= 0; open[1] <= 1; rc[1] <= 0; gfx_ack[0] <= 1; rrd <= 1;
		end
	end

	if (main_req) begin want[0] <= 1; main_ok <= 0; end
	if (sub_req)  begin want[3] <= 1; sub_ok <= 0; end

	// ROM image: 000000 main, 080000 sub, 100000 pictures, 500000 samples
	if (wr_req) begin
		wr_busy <= 1; wst <= 5'd1; wd <= wr_d; wtwice <= 0; wl <= wr_a[0];
		if (wr_a[22:20] == 0)      begin wbank <= wr_a[19] ? 2'd3 : 2'd0; wa <= {3'd0, wr_a[18:1]}; end
		else if (wr_a[22:20] == 5) begin wbank <= 2'd3; wa <= {4'b0010, wr_a[17:1]}; end
		else                       begin wbank <= 2'd1; wtwice <= 1; wa <= {wr_a[20] ^ 1'b1, wr_a[19:1], pic_hi}; end
	end

	if (init) begin
		ready <= 0; boot <= 0; want <= 0; open <= 0; oki_run <= 0; rf_need <= 0; wst <= 0; wr_busy <= 0; rrd <= 0; main_ok <= 0; sub_ok <= 0;
		for (i = 0; i < 4; i = i + 1) begin t[i] <= 0; n[i] <= 0; end
	end
end
endmodule
