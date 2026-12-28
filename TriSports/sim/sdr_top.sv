// the memory controller alone with the strict chip
module sdr_top(input clk, init, output ready, input rom_req, input [16:0] rom_addr, output [15:0] rom_q, output rom_ok, input snd_req, input [17:0] snd_addr, output [7:0] snd_q,
	input spr_req, input [14:0] spr_addr, output spr_ack, output [15:0] spr_q, output spr_we, output [2:0] spr_n, input wr_req, input [19:0] wr_addr, input [7:0] wr_data, output wr_ack, output [1:0] tag);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire ql, qh, cs, ras, cas, we, cke;
sdram s(.*, .SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(ql), .SDRAM_DQMH(qh), .SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE(cke));
sdram_strict #(.CLK_PS(25000)) chip(.clk(~clk), .A(a), .BA(ba), .DQ(dq), .DQML(ql), .DQMH(qh), .nCS(cs), .nRAS(ras), .nCAS(cas), .nWE(we), .CKE(cke));
assign tag = s.tag2;
endmodule
