//============================================================================
//  6821 parallel port as this sound board uses it: two ports, interrupts from
//  CA1 and CB1. CA2 and CB2 are not connected and only kept as register bits.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pia6821
(
	input            clk,
	input            reset,

	input            cs,           // one clk long, at the end of the bus cycle
	input            rw,           // 1 read
	input      [1:0] rs,
	input      [7:0] din,
	output reg [7:0] dout,

	input      [7:0] pa_i,
	output     [7:0] pa_o,         // inputs are pulled up
	input      [7:0] pb_i,
	output     [7:0] pb_o,
	input            ca1, cb1,
	output           irqa, irqb
);

reg [7:0] ora, orb, dda, ddb;
reg [5:0] cra, crb;
reg       fa, fb, ca1_q, cb1_q;

assign pa_o = ora | ~dda;
assign pb_o = orb & ddb;
assign irqa = fa & cra[0];
assign irqb = fb & crb[0];

always @(*) case (rs)
	2'd0: dout = cra[2] ? (pa_i & pa_o) : dda;
	2'd1: dout = {fa, 1'b0, cra};
	2'd2: dout = crb[2] ? (orb & ddb) | (pb_i & ~ddb) : ddb;
	2'd3: dout = {fb, 1'b0, crb};
endcase

always @(posedge clk) begin
	ca1_q <= ca1; cb1_q <= cb1;
	if (cs && rw && rs == 2'd0 && cra[2]) fa <= 0;
	if (cs && rw && rs == 2'd2 && crb[2]) fb <= 0;
	if (ca1 != ca1_q && ca1 == cra[1]) fa <= 1;
	if (cb1 != cb1_q && cb1 == crb[1]) fb <= 1;
	if (cs && !rw) case (rs)
		2'd0: if (cra[2]) ora <= din; else dda <= din;
		2'd1: cra <= din[5:0];
		2'd2: if (crb[2]) orb <= din; else ddb <= din;
		2'd3: crb <= din[5:0];
	endcase
	if (reset) begin ora <= 0; orb <= 0; dda <= 0; ddb <= 0; cra <= 0; crb <= 0; fa <= 0; fb <= 0; end
end

endmodule
