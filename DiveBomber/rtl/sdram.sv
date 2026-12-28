//============================================================================
//  SDRAM with a fixed timetable
//
//  One round takes one pixel: 8 clocks at 48 MHz. Each bank has its own slot in
//  the round, so no reader ever waits for another one.
//
//    phase        0     1     2     3     4     5     6     7
//    activate           cpu         psac1       psac2       sprites
//    read        psac2        spr         cpu         psac1
//    data        psac1 .      psac2 .     spr   .     cpu   .
//
//  Bank 0 rotating layer 1, bank 1 rotating layer 2, bank 2 sprites,
//  bank 3 data of the third CPU. All reads are two words long.
//
//  Refresh uses the CPU's slot while "quiet" keeps the other three idle, in
//  rounds in which the CPU needs nothing new.
//
//  The memory clock runs 5/16 of a period behind clk. Data is taken with clk.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sdram
(
	input             clk,
	input             ready_clk,    // PLL is locked
	input       [2:0] ph,

	input             loading,      // only writes, all readers idle
	input             quiet,        // no layer or sprite reads: time for refresh

	input             wr_req,       // held until wr_ack
	input      [20:0] wr_addr,      // bytes, [20:19] bank
	input       [7:0] wr_data,
	output reg        wr_ack,

	input             cpu_req,
	input      [17:0] cpu_addr,     // bytes
	output reg  [7:0] cpu_q,        // valid in phase 7 of the same round

	input      [17:0] psac1_addr,   // bytes, taken in phase 2
	output reg  [7:0] psac1_q,      // valid from phase 1 of the next round
	input      [17:0] psac2_addr,   // bytes, taken in phase 4
	output reg  [7:0] psac2_q,      // valid from phase 3 of the next round

	input             spr_req,      // taken in phase 6
	input      [16:0] spr_addr,     // 32 bit words
	output     [15:0] dq_r,         // sprites: phases 4 and 5 of the next round

	output reg        init_done,

	output     [12:0] sd_a,
	output reg  [1:0] sd_ba,
	output reg        sd_ras_n,
	output reg        sd_cas_n,
	output reg        sd_we_n,
	output            sd_dqml,
	output            sd_dqmh,
	output reg [15:0] sd_dout,
	output     [15:0] sd_oe,        // one register per data pin
	input      [15:0] sd_din
);

localparam [2:0] NOP = 3'b111, ACT = 3'b011, READ = 3'b101, WRITE = 3'b100, PRE = 3'b010, REF = 3'b001, MRS = 3'b000;

(* preserve, dont_replicate, useioff = 1 *) reg [15:0] oe = 0;

reg  [2:0] cmd = NOP;
reg [12:0] a;
reg [15:0] din;
assign {sd_ras_n, sd_cas_n, sd_we_n} = cmd;
assign sd_a  = a;
assign sd_oe = oe;
assign dq_r  = din;
// some modules have their byte masks wired to A12 and A11
assign {sd_dqmh, sd_dqml} = a[12:11];

always @(posedge clk) din <= sd_din;

// ------------------------------------------------------------------ start-up
reg [14:0] wait_cnt = 0;
reg  [3:0] step = 0;

// ------------------------------------------------------------------ requests
reg        c_go, c_wr;
reg [17:0] c_addr;
reg  [7:0] c_data;
reg  [1:0] c_ba;
reg        p1_go, p2_go, s_go;
reg  [8:0] p1_col, p2_col;
reg        p1_b, p2_b;
reg  [7:0] s_col;
reg [17:0] have_addr;               // the CPU's last read, still in cpu_q
reg        have;
reg        quiet_d;                 // the round before was quiet as well
reg  [5:0] age;                     // rounds since the last refresh

// changes only between rounds
reg  load_r = 1;
always @(posedge clk) if (&ph) load_r <= loading;
wire still   = quiet | load_r;
wire cpu_new = cpu_req && !(have && have_addr == cpu_addr);

always @(posedge clk) begin
	cmd    <= NOP;
	oe     <= 0;
	wr_ack <= 0;
	a[12:11] <= 0;

	if (!ready_clk) begin
		wait_cnt  <= 0;
		step      <= 0;
		init_done <= 0;
		{c_go, c_wr, p1_go, p2_go, s_go, have, quiet_d} <= 0;
		age <= 0;
	end
	else if (!init_done) begin
		if (!(&wait_cnt)) wait_cnt <= wait_cnt + 1'd1;
		else if (ph == 0) begin
			step <= step + 1'd1;
			sd_ba <= 0;
			case (step)
				4'd0:    begin cmd <= PRE; a <= 13'h0400; end
				4'd10:   begin cmd <= MRS; a <= 13'h0221; end   // two words, CAS 2, single writes
				4'd12:   init_done <= 1;
				default: if (step < 4'd9) cmd <= REF;
			endcase
		end
	end
	else case (ph)
		3'd0: begin                                             // CPU, writes or refresh
			c_go    <= 0;
			quiet_d <= still;
			if (!(&age)) age <= age + 1'd1;
			if (load_r && wr_req && !wr_ack && age < 6'd32) begin
				cmd    <= ACT;
				sd_ba  <= wr_addr[20:19];
				a      <= {4'd0, wr_addr[18:10]};
				c_go   <= 1;
				c_wr   <= 1;
				c_ba   <= wr_addr[20:19];
				c_addr <= wr_addr[17:0];
				c_data <= wr_data;
				wr_ack <= 1;
				have   <= 0;
			end
			else if (!load_r && cpu_new) begin
				cmd    <= ACT;
				sd_ba  <= 2'd3;
				a      <= {5'd0, cpu_addr[17:10]};
				c_go   <= 1;
				c_wr   <= 0;
				c_ba   <= 2'd3;
				c_addr <= cpu_addr;
			end
			else if (still && quiet_d) begin
				cmd <= REF;
				age <= 0;
			end
		end

		3'd1: if (s_go) begin
			cmd   <= READ;
			sd_ba <= 2'd2;
			a     <= {4'b0010, s_col, 1'b0};
		end

		3'd2: begin
			p1_go <= !still;
			p1_col <= psac1_addr[9:1];
			p1_b   <= psac1_addr[0];
			if (!still) begin
				cmd   <= ACT;
				sd_ba <= 2'd0;
				a     <= {5'd0, psac1_addr[17:10]};
			end
		end

		3'd3: if (c_go) begin
			cmd     <= c_wr ? WRITE : READ;
			sd_ba   <= c_ba;
			a       <= {c_wr ? {~c_addr[0], c_addr[0]} : 2'b00, 2'b10, c_addr[9:1]};
			sd_dout <= {2{c_data}};
			oe      <= {16{c_wr}};
		end

		3'd4: begin
			p2_go <= !still;
			p2_col <= psac2_addr[9:1];
			p2_b   <= psac2_addr[0];
			if (!still) begin
				cmd   <= ACT;
				sd_ba <= 2'd1;
				a     <= {5'd0, psac2_addr[17:10]};
			end
		end

		3'd5: if (p1_go) begin
			cmd   <= READ;
			sd_ba <= 2'd0;
			a     <= {4'b0010, p1_col};
		end

		3'd6: begin
			s_go <= spr_req && !still;
			s_col <= spr_addr[7:0];
			if (spr_req && !still) begin
				cmd   <= ACT;
				sd_ba <= 2'd2;
				a     <= {4'd0, spr_addr[16:8]};
			end
			if (c_go && !c_wr) begin
				cpu_q     <= c_addr[0] ? din[15:8] : din[7:0];
				have      <= 1;
				have_addr <= c_addr;
			end
		end

		3'd7: if (p2_go) begin
			cmd   <= READ;
			sd_ba <= 2'd1;
			a     <= {4'b0010, p2_col};
		end
	endcase

	if (ph == 3'd0) psac1_q <= p1_b ? din[15:8] : din[7:0];
	if (ph == 3'd2) psac2_q <= p2_b ? din[15:8] : din[7:0];
end

endmodule
