//============================================================================
//  MC6821 peripheral interface adapter
//
//  Accesses take place at cen (end of the E cycle) while cs is high.
//  Strobe outputs restored by E stay low for one E cycle.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pia6821
(
	input            clk,
	input            cen,
	input            rst,
	input            cs,
	input            we,
	input      [1:0] rs,
	input      [7:0] din,
	output reg [7:0] dout,

	input      [7:0] pa_i,
	output     [7:0] pa_o,        // pins: inputs read as 1
	input            ca1,
	input            ca2_i,
	output           ca2_o,

	input      [7:0] pb_i,
	output     [7:0] pb_o,        // pins: inputs read as 0
	input            cb1,
	input            cb2_i,
	output           cb2_o,

	output           irqa,        // active high
	output           irqb
);

reg [7:0] ora, orb, ddra, ddrb;
reg [5:0] cra, crb;
reg       a1, a2, b1, b2;         // interrupt flags
reg       ca2_r, cb2_r;           // outputs
reg       ca1_l, ca2_l, cb1_l, cb2_l;

assign pa_o = ora | ~ddra;
assign pb_o = orb & ddrb;
assign ca2_o = cra[5] ? ca2_r : 1'b1;
assign cb2_o = crb[5] ? cb2_r : 1'b1;
assign irqa = (a1 & cra[0]) | (a2 & cra[3] & ~cra[5]);
assign irqb = (b1 & crb[0]) | (b2 & crb[3] & ~crb[5]);

always @* begin
	case (rs)
		0: dout = cra[2] ? (ora & ddra) | (pa_i & ~ddra) : ddra;
		1: dout = {a1, a2 & ~cra[5], cra};
		2: dout = crb[2] ? (orb & ddrb) | (pb_i & ~ddrb) : ddrb;
		3: dout = {b1, b2 & ~crb[5], crb};
	endcase
end

wire rd = cs & ~we;
wire wr = cs & we;

always @(posedge clk) begin
	ca1_l <= ca1; ca2_l <= ca2_i; cb1_l <= cb1; cb2_l <= cb2_i;

	if (cen) begin
		// strobes that last one cycle
		if (cra[5:3] == 3'b101) ca2_r <= 1;
		if (crb[5:3] == 3'b101) cb2_r <= 1;
		if (wr) case (rs)
			0: if (cra[2]) ora <= din; else ddra <= din;
			1: begin
				cra <= din[5:0];
				if (din[5:4] == 2'b11) ca2_r <= din[3]; else if (din[5]) ca2_r <= 1;
			end
			2: if (crb[2]) begin
					orb <= din;
					if (crb[5:4] == 2'b10) cb2_r <= 0;
				end
				else ddrb <= din;
			3: begin
				crb <= din[5:0];
				if (din[5:4] == 2'b11) cb2_r <= din[3]; else if (din[5]) cb2_r <= 1;
			end
		endcase
		if (rd && rs == 0 && cra[2]) begin
			a1 <= 0; a2 <= 0;
			if (cra[5:4] == 2'b10) ca2_r <= 0;
		end
		if (rd && rs == 2 && crb[2]) begin b1 <= 0; b2 <= 0; end
	end

	if (ca1 != ca1_l && ca1 == cra[1]) begin
		a1 <= 1;
		if (cra[5:3] == 3'b100) ca2_r <= 1;
	end
	if (cb1 != cb1_l && cb1 == crb[1]) begin
		b1 <= 1;
		if (crb[5:3] == 3'b100) cb2_r <= 1;
	end
	if (~cra[5] && ca2_i != ca2_l && ca2_i == cra[4]) a2 <= 1;
	if (~crb[5] && cb2_i != cb2_l && cb2_i == crb[4]) b2 <= 1;

	if (rst) begin
		ora <= 0; orb <= 0; ddra <= 0; ddrb <= 0; cra <= 0; crb <= 0;
		a1 <= 0; a2 <= 0; b1 <= 0; b2 <= 0; ca2_r <= 1; cb2_r <= 1;
	end
end

endmodule
