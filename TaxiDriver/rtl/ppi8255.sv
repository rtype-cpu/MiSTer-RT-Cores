//============================================================================
//  8255 parallel interface, mode 0 only (the game uses no other)
//
//  Ports set as inputs float high. Writing the mode clears the outputs.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ppi8255
(
	input            clk,
	input            rst_n,
	input            wr,           // one clock long
	input      [1:0] a,
	input      [7:0] din,
	output reg [7:0] dout,

	input      [7:0] pa_in,
	input      [7:0] pb_in,
	input      [7:0] pc_in,
	output     [7:0] pa_out,
	output     [7:0] pb_out,
	output     [7:0] pc_out
);

reg [7:0] ra = 0, rb = 0, rc = 0;
reg       a_in = 1, b_in = 1, ch_in = 1, cl_in = 1;

assign pa_out = ra | {8{a_in}};
assign pb_out = rb | {8{b_in}};
assign pc_out = rc | {{4{ch_in}}, {4{cl_in}}};

always @(*) case (a)
	2'd0: dout = a_in ? pa_in : ra;
	2'd1: dout = b_in ? pb_in : rb;
	2'd2: dout = {ch_in ? pc_in[7:4] : rc[7:4], cl_in ? pc_in[3:0] : rc[3:0]};
	2'd3: dout = {1'b1, 2'b00, a_in, ch_in, 1'b0, b_in, cl_in};
endcase

always @(posedge clk) begin
	if (wr) case (a)
		2'd0: ra <= din;
		2'd1: rb <= din;
		2'd2: rc <= din;
		2'd3:
			if (din[7]) begin
				{a_in, ch_in, b_in, cl_in} <= {din[4], din[3], din[1], din[0]};
				ra <= 0; rb <= 0; rc <= 0;
			end
			else rc[din[3:1]] <= din[0];
	endcase
	if (!rst_n) begin
		{a_in, ch_in, b_in, cl_in} <= 4'b1111;
		ra <= 0; rb <= 0; rc <= 0;
	end
end

endmodule
