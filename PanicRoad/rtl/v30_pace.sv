//============================================================================
//  Gives the 8086 the speed of a V30. The processor runs faster than a V30 and
//  may start the next instruction only when the clocks that the V30 needs for
//  the ones before are over. The counts, and the time that the queue costs
//  after a jump, are those of the V30 in MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module v30_pace
(
	input            clk,
	input            ce,          // clock of the processor
	input            tick,        // 8 MHz
	input            reset,

	// from the processor
	input            start,       // takes the first byte of an instruction (or a prefix)
	input            start_int,   // starts an interrupt
	input      [7:0] op,
	input            pop,         // takes any byte
	input            mrm_v,       // takes the ModR/M byte
	input      [7:0] mrm,
	input            flush,       // jump
	input            ereq,        // asks for a bus cycle
	input            ereq_odd,    // a word at an odd address
	input      [7:0] cl,

	output           go           // the next one may start
);
`include "v30_table.svh"
`ifdef MAME_RULES
localparam V20 = 1;                   // MAME takes a V20, with bytes on its bus and a queue of 4
localparam [5:0] INT_CLKS = 6'd12;    // MAME counts only the flags for an interrupt
`else
localparam V20 = 0;
localparam [5:0] INT_CLKS = 6'd50;
`endif

reg signed [21:0] debt = 0;       // clocks still to wait
assign go = debt <= 0;

reg  [7:0] ir = 0;                // running instruction
reg        ext = 0, pre = 0;      // after 0F; after any prefix
reg        odd_done = 0;
reg  [5:0] acc = 0;               // its clocks so far, up to 63
reg  [3:0] n = 0;                 // its bytes
reg        jump = 0;              // empties the queue
reg  [2:0] q = 0;                 // bytes that MAME's queue holds

wire [15:0] tab  = v30_table(op);
wire [15:0] tabi = v30_table(ir);
wire is_pre = (op[7:5] == 3'b001 && op[2:0] == 3'd6) || op == 8'h0F || op[7:1] == 7'b1111_001 || op == 8'hF0;
wire str = (ir[7:4] == 4'hA) && (ir[3:0] != 0) && (ir[3:2] == 2'b01 || ir[3:1] == 3'b101 || ir[3:2] == 2'b11);
wire [2:0] f = mrm[5:3];
wire mem = mrm[7:6] != 2'b11;

// clocks of the queue for the instruction that ends
wire [3:0] have = {1'b0, q};
wire [3:0] miss = n > have ? n - have : 4'd0;
wire [5:0] cov  = acc == 0 ? 6'd0 : (acc - 6'd1) >> (1 + V20);
wire [5:0] k    = cov < {2'd0, miss} ? cov : {2'd0, miss};
wire [5:0] left = (acc - (k << (1 + V20))) >> (1 + V20);
wire [6:0] fill = {4'd0, n > have ? 3'd0 : q - n[2:0]} + {1'b0, left};
wire [5:0] late = {2'd0, miss - k[3:0]} << (1 + V20);
localparam [2:0] QMAX = V20 ? 3'd4 : 3'd6;

reg [8:0] add;
always @* begin
	add = 0;
	if (start_int) add = {3'd0, INT_CLKS} + late;
	else if (start) begin
		if (ext) case (op)
			8'h18: add = 9'd4;
			8'h1A: add = 9'd6;
			default: add = 9'd5;
		endcase
		else add = {3'd0, tab[15:10]};
		if (~pre) add = add + late;
	end else begin
		if (mrm_v & ~ext) begin
			if (mem) add = {3'd0, tabi[9:4]};
			casez (ir)
			8'b1000_00??: if (mem && f == 3'd7) add = V20 && ir[0] ? 9'd13 : 9'd9;                      // compare
			8'b1101_000?: add = add + (f[2] ? 9'd1 : 9'd0);
			8'b1101_001?: add = add + {1'b0, cl};
			8'b1111_011?: case (f)
				3'd0: add = mem ? 9'd9 : 9'd2;
				3'd2, 3'd3: add = mem ? 9'd14 : 9'd0;
				3'd4, 3'd5: add = mem ? 9'd34 : 9'd28;
				3'd6, 3'd7: add = mem ? 9'd51 : 9'd41;
				default: ;
				endcase
			8'hFF: case (f)
				3'd0, 3'd1: add = mem ? (V20 ? 9'd22 : 9'd14) : 9'd0;
				3'd2: add = mem ? 9'd18 : 9'd14;
				3'd3: add = mem ? 9'd24 : 9'd14;
				3'd4: add = 9'd11;
				3'd5: add = 9'd13;
				default: add = 9'd2;
				endcase
			default: ;
			endcase
		end
		if (flush) casez (ir)
			8'b0111_????: add = 9'd6;
			8'b1110_000?: add = 9'd9;
			8'b1110_001?: add = 9'd8;
			default: ;
		endcase
		if (ereq) begin
			if (str) case (ir[3:1])
				3'd2: add = ir[0] ? 9'd8 : 9'd4;                                   // movs, two for each
				3'd3: add = 9'd7;                                                  // cmps, two for each
				default: add = ereq_odd || V20 && ir[0] ? 9'd8 : 9'd4;
			endcase
			else if (ereq_odd & ~odd_done & ~ext) add = add + ((ir[7:2] == 6'b1000_00 && cmpi) ? 9'd4 : {5'd0, tabi[3:0]});
		end
	end
end
reg cmpi = 0;

always @(posedge clk) begin
	debt <= debt - ((tick && debt > -22'sd64) ? 22'sd1 : 22'sd0) + (ce ? $signed({13'd0, add}) : 22'sd0);
	if (ce) begin
		if (start | start_int) begin
			ir <= op; odd_done <= 0; cmpi <= 0;
			ext <= ~start_int && op == 8'h0F && ~ext; pre <= ~start_int & is_pre & ~ext;
			if (start_int | ~pre) begin
				q <= jump ? 3'd0 : fill > QMAX ? QMAX : fill[2:0];
				acc <= start_int ? (V20 ? 6'd0 : INT_CLKS) : ext ? 6'd4 : tab[15:10]; n <= {3'd0, pop & ~start_int}; jump <= start_int;
			end else begin
				acc <= acc + (ext ? 6'd5 : tab[15:10]); n <= n + 4'd1;
			end
			if (ext) begin ir <= 8'h90; ext <= 0; end
			if (~start_int && (op[7:4] == 4'h7 || op == 8'h9A || op[7:1] == 7'b1100_001 || op[7:1] == 7'b1100_101 || op == 8'hCF || op == 8'hE8 || op == 8'hE9 || op == 8'hEA)) jump <= 1;
		end else begin
			if (pop) n <= n + 4'd1;
			acc <= acc + add > 9'd63 ? 6'd63 : acc + add[5:0];
			if (ereq & ereq_odd) odd_done <= 1;
			if (mrm_v) begin
				cmpi <= f == 3'd7;
				if (ir == 8'hFF && (f >= 3'd2 && f <= 3'd5)) jump <= 1;
			end
		end
	end
	if (reset) begin debt <= 0; ext <= 0; pre <= 0; acc <= 0; n <= 0; jump <= 1; q <= 0; end
end
endmodule
