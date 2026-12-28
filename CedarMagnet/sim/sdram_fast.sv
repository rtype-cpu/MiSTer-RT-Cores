// Simulation only: same ports and about the same delays as rtl/sdram.sv, without the chip
module sdram
(
	input clk, clk_sys, init, output ready,
	input [3:0] req, we, input [23:0] addr0, addr1, addr2, addr3, input [7:0] din0, din1, din2, din3,
	output reg [7:0] q0, q1, q2, output reg [3:0] busy, output reg [3:0] ok,
	input blt_req, input [17:0] blt_addr, output reg [63:0] blt_q, output reg blt_ok,
	inout [15:0] SDRAM_DQ, output [12:0] SDRAM_A, output [1:0] SDRAM_BA,
	output SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);
reg [7:0] mem [0:4194303];          // {bank, 20 bit}
reg [2:0] t [0:3];
reg [3:0] tb = 0;
wire [21:0] a0 = {addr0[23:22], addr0[19:0]}, a1 = {addr1[23:22], addr1[19:0]}, a2 = {addr2[23:22], addr2[19:0]}, a3 = {addr3[23:22], addr3[19:0]};
assign ready = 1;
initial begin busy = 0; ok = 0; blt_ok = 0; end
always @(posedge clk_sys) begin
	ok <= 0; blt_ok <= 0;
	for (int i = 0; i < 4; i++) if (busy[i]) begin t[i] <= t[i] - 1'd1; if (t[i] == 0) begin busy[i] <= 0; ok[i] <= 1; end end
	for (int i = 0; i < 4; i++) if (req[i]) begin busy[i] <= 1; t[i] <= 3'd3; end
	if (req[0]) begin if (we[0]) mem[a0] <= din0; else q0 <= mem[a0]; end
	if (req[1]) begin if (we[1]) mem[a1] <= din1; else q1 <= mem[a1]; end
	if (req[2]) begin if (we[2]) mem[a2] <= din2; else q2 <= mem[a2]; end
	if (req[3]) mem[a3] <= din3;
	if (tb != 0) begin tb <= tb - 1'd1; if (tb == 1) blt_ok <= 1; end
	if (blt_req) begin tb <= 4'd6; for (int k = 0; k < 8; k++) blt_q[k*8 +: 8] <= mem[{4'd4, blt_addr[17:3], 3'(k)}]; end
end
endmodule
