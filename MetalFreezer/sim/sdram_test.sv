`timescale 1ns/1ps
// A chip with CAS latency 2 and its clock turned round, as in the core
module sdram_model(input clk, input [12:0] a, input [3:0] command, input [15:0] d, output reg [15:0] q);
reg [15:0] mem[0:262143];
reg [8:0] row; reg open = 0; reg [15:0] p0; reg v0 = 0; integer t = 0, last_ref = 0, act = 0, refs = 0, pre = 0;
always @(negedge clk) begin
	t <= t + 1; v0 <= 0; q <= v0 ? p0 : 16'hDEAD;
	case (command)
		4'b0011: begin row <= a[8:0]; act <= t; if (open || t - pre < 2 || t - act < 4) $display("bad activate"); open <= 1; end
		4'b0101: begin p0 <= mem[{row, a[8:0]}]; v0 <= 1; if (a[10]) begin open <= 0; pre <= t; end if (!open || t - act < 2) $display("bad read"); end
		4'b0100: begin mem[{row, a[8:0]}] <= d; open <= 0; pre <= t + 2; if (!open || !a[10] || t - act < 2) $display("bad write"); end
		4'b0001: begin if (open || t - pre < 2) $display("bad refresh"); last_ref <= t; refs <= refs + 1; if (refs > 8 && t - last_ref > 370) $display("refresh late"); end
		default:;
	endcase
end
endmodule
module sdram_test;
reg clk = 0; always #10 clk = ~clk;
wire [12:0] a; wire [15:0] dqo, dqi; wire [3:0] c; wire ok, busy; wire [63:0] q;
reg wr = 0; reg [19:0] addr; reg [7:0] data; wire gw; wire [17:0] ga; wire [15:0] gd;
loader l(.clk(clk), .wr(wr), .addr(addr), .data(data), .rom_wr(), .gfx_wr(gw), .gfx_a(ga), .gfx_d(gd));
reg rd = 0; reg [17:0] ra;
sdram s(.clk(clk), .SDRAM_A(a), .dq_out(dqo), .dq_oe(), .dq_in(dqi), .SDRAM_DQML(), .SDRAM_DQMH(), .SDRAM_nWE(c[0]), .SDRAM_nCAS(c[1]), .SDRAM_nRAS(c[2]), .SDRAM_nCS(c[3]),
	.SDRAM_BA(), .SDRAM_CKE(), .rd(rd), .rd_addr(ra), .ok(ok), .dout(q), .wr(gw), .wr_addr(ga), .din(gd), .busy(busy));
sdram_model m(.clk(clk), .a(a), .command(c), .d(dqo), .q(dqi));
function [7:0] val(input [19:0] x); val = x[7:0] ^ (x[15:8] * 8'd37) ^ {x[19:16], 4'd3}; endfunction
function [15:0] word(input [17:0] w); word = {val(20'h40000 + {w, 1'b0}), val(20'h40000 + {w, 1'b1})}; endfunction
integer i, n, bad = 0, worst = 0;
initial begin
	for (i = 20'h40000; i < 20'hC0000; i = i + 1) begin
		@(posedge clk); while (busy) @(posedge clk);
		wr <= 1; addr <= i; data <= val(i); @(posedge clk); wr <= 0; @(posedge clk); @(posedge clk);
	end
	repeat (30) @(posedge clk);
	for (i = 0; i < 60000; i = i + 1) begin
		rd <= 1; ra <= $random & ~18'd33; @(posedge clk); rd <= 0; n = 0;
		while (!ok) begin @(posedge clk); n = n + 1; end
		if (n > worst) worst = n;
		if (q != {word(ra), word(ra | 1), word(ra | 32), word(ra | 33)}) bad = bad + 1;
		repeat ($urandom % 9) @(posedge clk);
	end
	$display("%0d wrong of 60000 reads, slowest %0d clocks", bad, worst);
	$finish;
end
endmodule
