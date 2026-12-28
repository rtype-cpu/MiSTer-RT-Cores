//============================================================================
//  8255 parallel port, mode 0 only (that is all the Free Kick board uses)
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module ppi8255
(
	input            clk,
	input            reset,

	input            we,            // one clock
	input      [1:0] addr,
	input      [7:0] din,
	output reg [7:0] dout,

	input      [7:0] pa_i, pb_i, pc_i,
	output reg [7:0] pa_o, pb_o, pc_o
);

reg a_in, b_in, ch_in, cl_in;

always @(posedge clk) begin
	if (we) case (addr)
		2'd0: pa_o <= din;
		2'd1: pb_o <= din;
		2'd2: pc_o <= din;
		2'd3:
			if (din[7]) begin
				{a_in, ch_in} <= din[4:3];
				{b_in, cl_in} <= din[1:0];
				{pa_o, pb_o, pc_o} <= 0;
			end
			else pc_o[din[3:1]] <= din[0];
	endcase
	if (reset) begin
		{a_in, b_in, ch_in, cl_in} <= '1;
		{pa_o, pb_o, pc_o} <= 0;
	end
end

always @(*) case (addr)
	2'd0: dout = a_in ? pa_i : pa_o;
	2'd1: dout = b_in ? pb_i : pb_o;
	2'd2: dout = {ch_in ? pc_i[7:4] : pc_o[7:4], cl_in ? pc_i[3:0] : pc_o[3:0]};
	2'd3: dout = 8'hFF;
endcase

endmodule
