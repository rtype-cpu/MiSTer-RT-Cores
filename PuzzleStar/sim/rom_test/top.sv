// The program store with the model of the memory chip, without the board
module rt
(
	input clk, wr, rd, input [20:0] wa, a, input [7:0] wd,
	output ready, wr_wait, late, output [7:0] q
);
wire [15:0] dq; wire [12:0] A; wire ras, cas, we, dl, dh;
rom_store store (.clk(clk), .init(1'b0), .ready(ready), .wr(wr), .wr_addr(wa), .wr_data(wd), .wr_wait(wr_wait), .a(a), .rd(rd), .q(q), .late(late),
	.SDRAM_DQ(dq), .SDRAM_A(A), .SDRAM_BA(), .SDRAM_DQML(dl), .SDRAM_DQMH(dh), .SDRAM_nCS(), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE());
chip chip (.clk(~clk), .dq(dq), .A(A), .cmd({ras, cas, we}), .dqm({dh, dl}));
endmodule
