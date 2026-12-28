//============================================================================
//  Quantum vector generator, after sheets 6B to 9B of the schematics
//
//  Every clock with ce is one period of the board's 12.096 MHz clock. The
//  board lets the generator run through its list again and again. Here one
//  pass of the list is made for each picture, faster than on the board, and
//  a pass ends where the list jumps back to address 0.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module avg
(
	input             clk,
	input             hold,             // the game stands: the list is drawn again, but doesn't end for the program
	input             ce,
	input             vgrst, vggo,      // from the processor
	input             start,            // begin a pass
	input             stop,             // give up the pass
	output reg        halt,             // seen by the processor
	output            busy,

	output     [11:0] vaddr,            // vector memory
	input      [15:0] vdata,
	output      [7:0] paddr,            // state PROM
	input       [3:0] pdata,

	output reg        beam,             // the beam moves; position and colour are valid
	output reg signed [31:0] x, y,      // 2^20 is one MAME unit, 0 the centre
	output reg  [3:0] color, z,
	output reg        done_vec, done_center   // for the simulation
);

reg         run;
reg   [2:0] c;                          // phase: the board's 6M, 3M and 1.5M
reg   [3:0] st, nx;                     // state latch 5H, PROM output held during the strobe
reg         halted;                     // fifth bit of 5H
reg   [2:0] op;
reg         dvy12;
reg  [11:0] dvx, dvy;
reg   [3:0] zi, zstat;
reg  [12:0] pc;                         // counts bytes
reg   [1:0] sp;
reg  [12:0] stack[4];
reg  [15:0] timer;
reg   [2:0] bscale, sc;
reg   [7:0] scale;
reg         norm, vctr, cntr;

wire go = vctr | cntr;
assign busy  = run;
assign paddr = {~(go | halted), op, st};
assign vaddr = pc[12:1];

wire strobe  = ce & run & (c == 0) & nx[3];     // end of the strobe
wire shift   = sc != 0;                         // SCALE
wire normok  = ~shift & (dvy[11] == dvy[10]) & (dvx[11] == dvx[10]) & ~go;
wire donorm  = norm & normok;
wire last    = &timer;                          // STOP

wire signed [9:0] dacx = dvx[11:2];
wire signed [9:0] dacy = dvy[11:2];
wire        [7:0] gain = ~scale;

// steps are the same during a whole vector: one register after the multiplier
reg signed [18:0] stepx, stepy;
always @(posedge clk) begin
	stepx <= dacx * $signed({1'b0, gain});
	stepy <= dacy * $signed({1'b0, gain});
end

always @(posedge clk) begin
	done_vec <= 0; done_center <= 0;
	if (ce) begin
		beam <= 0;
		c <= c + 1'd1;
		if (c == 4) nx <= pdata;
		if (c == 0) begin st <= nx; halted <= halt; end

		// normalization and scaling: the timer gets shorter by half each time
		if (donorm) begin dvx <= {dvx[10:0], 1'b0}; dvy <= {dvy[10:0], 1'b0}; end
		if (!normok) norm <= 0;
		if (donorm | shift) timer <= {3'b111, timer[13:1]};
		if (shift) sc <= sc - 1'd1;

		if (go) begin
			timer <= timer + 1'd1;
			if (vctr) begin x <= x + stepx; y <= y + stepy; beam <= 1; end
			else begin x <= 0; y <= 0; end
			if (last) begin vctr <= 0; cntr <= 0; done_vec <= vctr; done_center <= cntr; end
		end

		if (strobe) case (nx[2:0])
			0, 2: pc <= pc + 1'd1;
			1: begin
				{op, dvy12, dvy} <= vdata; dvx <= 0; zi <= 0;
				pc <= pc + 1'd1;
			end
			3: begin {zi, dvx} <= vdata; pc <= pc + 1'd1; end
			4: if (op[0]) stack[sp] <= pc; else norm <= 1;
			5: if (op[2]) sp <= op[1] ? sp - 1'd1 : sp + 1'd1; else sc <= bscale;
			6: if (op[2]) begin
					pc <= op[0] ? {dvy, 1'b0} : stack[sp];
					if (op[0] && dvy == 0) run <= 0;
				end
				else if (dvy12) {bscale, scale} <= dvy[10:0];
				else if (dvy[11]) {zstat, color} <= dvy[7:0];
			7: begin
				if (!hold) halt <= op[0];
				if (op[0]) run <= 0;
				else if (op[2]) cntr <= 1;
				else begin vctr <= 1; z <= (zi == 2) ? zstat : zi; end
			end
		endcase
	end
	if (stop) run <= 0;
	if (vggo) begin halt <= 0; end
	if (vgrst) begin
		run <= 0; halt <= 1; bscale <= 0; scale <= 0; zstat <= 0; color <= 0;
	end
	if (start & ~halt & ~vgrst) begin
		run <= 1; c <= 1; st <= 0; nx <= 0; halted <= 0; pc <= 0; sp <= 0;
		vctr <= 0; cntr <= 0; norm <= 0; sc <= 0; timer <= 0; op <= 0; beam <= 0;
		x <= 0; y <= 0;
	end
	if (~run) begin vctr <= 0; cntr <= 0; beam <= 0; end
end

initial begin run = 0; halt = 1; beam = 0; vctr = 0; cntr = 0; color = 0; zstat = 0; scale = 0; bscale = 0; end

endmodule
