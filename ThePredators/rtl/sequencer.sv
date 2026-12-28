//============================================================================
//  The Predators: Am2910 sequencer, the four stations' registers and the
//  vector fetch
//
//  The four control PROMs hold a program that serves the stations in turn. The
//  instructions of the Am2910 it uses are JZ, JMAP, CJP and CONT. The meaning
//  of the control bits is that of MAME's predators.cpp (November 2026).
//
//  tick: one step, 4 MHz. Every vector of the picture ROMs costs its length + 1
//  ticks, a clear one tick for each byte.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pic_sequencer
(
	input             clk,
	input             rst,
	input             tick,
	input             swap_now,     // end of the vertical blanking

	// 68000
	input             wr,           // one clock
	input       [2:0] reg_a,        // 0 command, 1 X, 2 Y, 3 count, 4 source
	input       [1:0] scr_a,
	input      [15:0] din,
	input       [1:0] be,
	output reg  [3:0] busy,

	// control PROMs: {U283, U282, U281, U280}, data one clock after the address
	output reg  [8:0] pc,
	input      [31:0] ucode,

	// vectors: {length, y, angle, x} and the colour
	output reg        vec_req,      // stays until vec_ack
	output reg [15:0] vec_addr,
	input             vec_ack,      // with the data
	input      [35:0] vec_data,     // {colour, x, angle, y, length}

	// orders for the picture memory, one clock
	output reg        o_line,
	output reg        o_clear,
	output reg  [1:0] o_scr,
	output reg [16:0] o_x,
	output reg [16:0] o_y,
	output reg [19:0] o_vec,        // {colour, angle, length}
	output reg  [8:0] o_first,      // clear: first and last column
	output reg  [8:0] o_last,
	output     [63:0] clip,         // {min, max} for each station
	output reg  [3:0] page          // page being drawn: 0 or 1; the other one is shown
);

reg  [7:0] cmd[0:3], count[0:3], xmin[0:3], xmax[0:3];
reg [15:0] rx[0:3], ry[0:3], src[0:3];
reg [16:0] left[0:3];               // ticks until the station is ready
reg  [3:0] ready, swap;
reg [35:0] vec[0:3];
reg  [3:0] have;
reg  [1:0] fs;                      // station of the fetch under way
reg        stale;

genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : cl
	assign clip[g*16 +: 16] = {xmin[g], xmax[g]};
end endgenerate

wire [7:0] branch = ucode[7:0], ctl = ucode[15:8], sel = ucode[23:16], seq = ucode[31:24];
wire [1:0] s = sel[1:0];

wire cond = seq[2:1] == 2'd1 ? count[s] == 0 :
            seq[2:1] == 2'd2 ? (~busy[s] | ~ready[s] | swap[s]) : 1'b1;
wire do_vec   = ctl[6] & sel[2] & seq[0] & ctl[4];
wire do_clear = ctl[6] & sel[2] & seq[0] & ~ctl[4];
wire step     = tick & (~do_vec | have[s]);

wire [35:0] v = vec[s];
wire [16:0] first17 = rx[s] < 16'h0100 ? 17'd0 : {1'b0, rx[s]} - 17'h100;
wire [16:0] cfirst  = first17 > {8'd0, xmin[s], 1'b0} ? first17 : {8'd0, xmin[s], 1'b0};
wire [16:0] clast   = {8'd0, xmax[s], 1'b1};
wire        cany    = cfirst <= clast;
wire  [8:0] cbytes  = {1'b0, clast[8:1]} - {1'b0, cfirst[8:1]} + 9'd1;

integer i;
always @(posedge clk) begin
	o_line <= 0; o_clear <= 0;

	// vector of each station ahead of its use
	if (vec_req & vec_ack) begin
		vec_req <= 0;
		vec[fs] <= vec_data;
		have[fs] <= ~stale;
	end
	else if (!vec_req && !(&have) && !step) begin
		vec_req <= 1; stale <= 0;
		if      (!have[s]) begin fs <= s;    vec_addr <= src[s]; end
		else if (!have[0]) begin fs <= 2'd0; vec_addr <= src[0]; end
		else if (!have[1]) begin fs <= 2'd1; vec_addr <= src[1]; end
		else if (!have[2]) begin fs <= 2'd2; vec_addr <= src[2]; end
		else               begin fs <= 2'd3; vec_addr <= src[3]; end
	end

	if (tick) for (i = 0; i < 4; i = i + 1) if (!ready[i]) begin
		left[i] <= left[i] - 1'd1;
		if (left[i] <= 17'd1) ready[i] <= 1;
	end

	if (step) begin
		if (!ctl[0]) begin swap[s] <= 1; busy[s] <= 1; end
		if (!ctl[1] && seq[0]) begin xmax[s] <= rx[s][7:0]; xmin[s] <= ry[s][7:0]; end
		if (do_vec) begin
			o_line <= 1; o_scr <= s;
			o_x <= {1'b0, rx[s]} + {{9{v[31]}}, v[31:24]};
			o_y <= {1'b0, ry[s]} + {{9{v[15]}}, v[15:8]};
			o_vec <= {v[35:32], v[23:16], v[7:0]};
			src[s] <= src[s] + 1'd1; have[s] <= 0;
			ready[s] <= 0; left[s] <= {9'd0, v[7:0]} + 1'd1;
		end
		if (do_clear) begin
			o_clear <= cany; o_scr <= s;
			o_first <= cfirst[8:0]; o_last <= clast[8:0];
			ready[s] <= 0; left[s] <= cany ? {cbytes, 8'd0} : 17'd1;
		end
		if (ctl[7] && !sel[3]) busy[s] <= 0;
		if (sel[6] && sel[5] && count[s] != 0) count[s] <= count[s] - 1'd1;

		case (seq[7:4])
			4'h0: pc <= 0;
			4'h2: pc <= {1'b0, cmd[s]};
			4'h3: pc <= cond ? {1'b0, branch} : pc + 1'd1;
			default: pc <= pc + 1'd1;
		endcase
	end

	if (swap_now) for (i = 0; i < 4; i = i + 1) if (swap[i]) begin
		swap[i] <= 0; page[i] <= ~page[i];
	end

	if (wr) case (reg_a)
		0: if (be[0]) begin cmd[scr_a] <= din[7:0]; busy[scr_a] <= 1; end
		1: begin if (be[1]) rx[scr_a][15:8] <= din[15:8]; if (be[0]) rx[scr_a][7:0] <= din[7:0]; end
		2: begin if (be[1]) ry[scr_a][15:8] <= din[15:8]; if (be[0]) ry[scr_a][7:0] <= din[7:0]; end
		3: if (be[0]) count[scr_a] <= din[7:0];
		4: begin
			if (be[1]) src[scr_a][15:8] <= din[15:8];
			if (be[0]) src[scr_a][7:0] <= din[7:0];
			have[scr_a] <= 0;
			if (fs == scr_a) stale <= 1;
		end
		default: ;
	endcase

	if (rst) begin
		pc <= 0; busy <= 0; ready <= 4'hF; swap <= 0; page <= 4'h0; have <= 0; vec_req <= 0; stale <= 0; fs <= 0;
		for (i = 0; i < 4; i = i + 1) begin
			cmd[i] <= 0; count[i] <= 0; xmin[i] <= 0; xmax[i] <= 0; rx[i] <= 0; ry[i] <= 0; src[i] <= 0; left[i] <= 0;
		end
	end
end

endmodule
