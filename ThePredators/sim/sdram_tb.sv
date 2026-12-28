// chip model: four banks, checks tRCD, tRP and tRC in clocks of 20.8 ns
module sdram_tb(input clk, init, output ready, input rom_req, input [15:0] rom_addr, output [15:0] rom_q, output rom_ok,
	input vec_req, input [15:0] vec_addr, output [31:0] vec_q, output vec_ok, input wr_req, input [18:0] wr_addr, input [7:0] wr_data, output wr_ack, output reg [31:0] errors);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire ql, qh, cs, ras, cas, we, cke;
sdram s(.clk(clk), .init(init), .ready(ready), .rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok), .vec_req(vec_req), .vec_addr(vec_addr), .vec_q(vec_q), .vec_ok(vec_ok),
	.wr_req(wr_req), .wr_addr(wr_addr), .wr_data(wr_data), .wr_ack(wr_ack), .SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(ql), .SDRAM_DQMH(qh), .SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE(cke));
reg [15:0] m0[0:131071], m1[0:131071];
reg [12:0] row[0:3]; reg [3:0] open; integer t, tact[0:3], tpre[0:3], tref;
reg [15:0] p1, p2; reg o1, o2; initial begin open = 0; errors = 0; t = 0; tref = -20; for (int i = 0; i < 4; i++) begin tact[i] = -20; tpre[i] = -20; end end
wire [16:0] ad = {row[ba][7:0], a[8:0]};
assign dq = o2 ? p2 : 16'hZZZZ;
always @(negedge clk) begin                 // the chip has the inverted clock
	t <= t + 1; o1 <= 0; o2 <= o1; p2 <= p1;
	if ({a[12], a[11]} != {qh, ql} && {ras, cas, we} == 3'b100) errors <= errors + 1;
	case ({ras, cas, we})
		3'b011: begin if (open[ba] || t - tpre[ba] < 1 || t - tact[ba] < 3 || t - tref < 3) begin errors <= errors + 1; end open[ba] <= 1; row[ba] <= a; tact[ba] <= t; end
		3'b101: begin if (!open[ba] || t - tact[ba] < 1) errors <= errors + 1; o1 <= 1; p1 <= ba[0] ? m1[ad] : m0[ad]; if (a[10]) begin open[ba] <= 0; tpre[ba] <= t + 1; end end
		3'b100: begin if (!open[ba] || t - tact[ba] < 1) errors <= errors + 1;
			if (ba[0]) begin if (!ql) m1[ad][7:0] <= dq[7:0]; if (!qh) m1[ad][15:8] <= dq[15:8]; end else begin if (!ql) m0[ad][7:0] <= dq[7:0]; if (!qh) m0[ad][15:8] <= dq[15:8]; end
			if (a[10]) begin open[ba] <= 0; tpre[ba] <= t + 2; end end
		3'b010: open <= 0;
		3'b001: begin if (open != 0 || t - tref < 3) errors <= errors + 1; for (int i = 0; i < 4; i++) if (t - tpre[i] < 1) errors <= errors + 1; tref <= t; end
		default: ;
	endcase
end
endmodule
