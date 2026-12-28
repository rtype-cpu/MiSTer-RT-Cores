// The SDRAM controller against a small chip model: load, read back, refresh, timing rules
`timescale 1ns/1ps
module sdram_tb;
reg clk = 0; always #8.929 clk = ~clk;
reg init = 1, rd = 0, wr = 0; reg [19:0] ra = 0; reg [21:0] wa = 0; reg [7:0] wd = 0;
wire ready, rd_ok, wr_ok; wire [31:0] q; wire [15:0] DQ; wire [12:0] A; wire [1:0] BA; wire L, H, nCS, nRAS, nCAS, nWE, CKE;
sdram dut (.clk(clk), .init(init), .ready(ready), .rd(rd), .rd_addr(ra), .rd_q(q), .rd_ok(rd_ok), .wr(wr), .wr_addr(wa), .wr_data(wd), .wr_ok(wr_ok),
	.SDRAM_DQ(DQ), .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQML(L), .SDRAM_DQMH(H), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
wire ck = ~clk;                                     // the chip's clock
reg [15:0] mem[0:4194303]; reg [12:0] row; reg open = 0, ap = 0; reg [15:0] p1, p2; reg v1 = 0, v2 = 0, v3 = 0; reg [15:0] p3;
real t_act = -1000, t_pre = -1000, t_ref = -1000, t_last_ref = 0, t_wr = -1000, gap = 0; integer bad = 0;
assign #6 DQ = v2 ? p2 : 16'hZZZZ;                  // 6 ns after the second clock
task rule(input ok, input [8*12:1] what); if (!ok) begin bad = bad + 1; $display("%0t broken: %0s", $time, what); end endtask
always @(posedge ck) begin
	v2 <= v1; p2 <= p1; v1 <= 0;
	if (ap) begin ap = 0; open = 0; t_pre = $realtime; end
	case ({nRAS, nCAS, nWE})
	3'b011: begin rule(!open, "row open"); rule($realtime - t_pre > 18, "tRP"); rule($realtime - t_act > 60, "tRC"); rule($realtime - t_ref > 60, "tRFC"); row = A; open = 1; t_act = $realtime; end
	3'b101: begin rule(open, "closed"); rule($realtime - t_act > 18, "tRCD"); p1 <= mem[{row, A[8:0]}]; v1 <= 1; if (A[10]) begin ap = 1; rule($realtime - t_act > 24, "tRAS"); end end
	3'b100: begin rule(open, "closed"); rule($realtime - t_act > 18, "tRCD"); if (!L) mem[{row, A[8:0]}][7:0] = DQ[7:0]; if (!H) mem[{row, A[8:0]}][15:8] = DQ[15:8]; if (A[10]) ap = 1; end
	3'b010: begin open = 0; t_pre = $realtime; end
	3'b001: begin rule(!open, "ref open"); rule($realtime - t_pre > 18, "tRP ref"); if (t_ref > 0 && $realtime - t_ref > gap) gap = $realtime - t_ref; t_ref = $realtime; end
	default: ;
	endcase
end
function [7:0] val(input [21:0] a); val = a[7:0] * 8'd7 ^ a[15:8] ^ {a[21:16], 2'b01}; endfunction
integer i, e = 0; reg [21:0] base; time t0; integer worst = 0, n;
initial begin
	repeat (20) @(posedge clk); init <= 0; wait (ready);
	for (i = 0; i < 4096; i = i + 1) begin @(posedge clk); wr <= 1; wa <= {i[11:6], 10'd0, i[5:0]}; wd <= val({i[11:6], 10'd0, i[5:0]}); @(posedge clk); while (!wr_ok) @(posedge clk); wr <= 0; end
	gap = 0;
	for (i = 0; i < 20000; i = i + 1) begin
		base = ($random & 4095); base = {base[11:6], 10'd0, base[5:2], 2'b00};
		@(posedge clk); rd <= 1; ra <= base[21:2]; n = 0; @(posedge clk); while (!rd_ok) begin @(posedge clk); n = n + 1; end rd <= 0; if (n > worst) worst = n;
		if (q !== {val(base + 3), val(base + 2), val(base + 1), val(base)}) begin e = e + 1; if (e < 5) $display("read %h: %h", base, q); end
	end
	$display("sdram: 4096 bytes loaded, 20000 reads, %0d wrong, %0d timing rules broken, longest read %0d clocks, longest time between refreshes %0.0f ns (limit 7812)", e, bad, worst, gap); $finish;
end
endmodule
