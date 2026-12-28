// Simulation only: the 6809 is clocked just on the two clock enables. Every input is
// sampled as at the real clock edge. With MAME's timing both
// come together, and an interrupt is taken as early as in MAME (see build.sh).
module mc6809is #(parameter ILLEGAL_INSTRUCTIONS = "GHOST") (input [7:0] D, output [7:0] DOut, output [15:0] ADDR, output RnW, input clk, cen_E, cen_Q,
	output BS, BA, input nIRQ, nFIRQ, nNMI, output AVMA, BUSY, LIC, input nHALT, nRESET, nDMABREQ, output [111:0] RegData);
reg en = 0, e, q, i, f, n, r; reg [7:0] d;
always @(negedge clk) begin en <= cen_E | cen_Q; if (cen_E | cen_Q) begin e <= cen_E; q <= cen_Q; i <= nIRQ; f <= nFIRQ; n <= nNMI; r <= nRESET; d <= D; end end
wire g = clk & en;
mc6809is_core u (.clk(g), .cen_E(e), .cen_Q(q), .D(d), .DOut(DOut), .ADDR(ADDR), .RnW(RnW), .BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(i), .nFIRQ(f), .nNMI(n), .nHALT(1'b1), .nRESET(r), .nDMABREQ(1'b1));
endmodule

// The sound chip: clocked on its clock enable, for two clocks after it and on writes.
module jt49_bus #(parameter [2:0] COMP = 0, parameter MUTE_NULL_PERIOD = 1) (input rst_n, clk, clk_en, bdir, bc1, input [7:0] din, input sel, output [7:0] dout, output [9:0] sound,
	output [7:0] A, B, C, output sample, input [7:0] IOA_in, output [7:0] IOA_out, output IOA_oe, input [7:0] IOB_in, output [7:0] IOB_out, output IOB_oe);
reg en = 0, r, ce, bd, bc; reg [7:0] d; reg [1:0] more = 0;
wire act = clk_en | ~rst_n | bdir;
always @(negedge clk) begin en <= act | (more != 0); more <= act ? 2'd2 : (more != 0) ? more - 1'd1 : 2'd0; r <= rst_n; ce <= clk_en; bd <= bdir; bc <= bc1; d <= din; end
wire g = clk & en;
jt49_bus_core #(.COMP(COMP), .MUTE_NULL_PERIOD(MUTE_NULL_PERIOD)) u (.rst_n(r), .clk(g), .clk_en(ce), .bdir(bd), .bc1(bc), .din(d), .sel(sel), .dout(), .sound(),
	.A(A), .B(B), .C(C), .sample(), .IOA_in(8'hff), .IOA_out(IOA_out), .IOA_oe(), .IOB_in(8'hff), .IOB_out(IOB_out), .IOB_oe());
endmodule
