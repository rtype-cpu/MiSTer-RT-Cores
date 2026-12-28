// The start of the memory chip. The chip comes from another core (mode: burst of 8, 3 clocks) and hears nothing until
// DEAF clocks after the first clock edge. The lock signal comes at LOCK, is lost at GLITCH for 500 clocks (0: never).
// OLDS: the source before the change (its start began 100 clocks after the first edge, whatever the lock did).
`timescale 1ns/1ps
module start_tb;
parameter DEAF = 0, LOCK = 0, GLITCH = 0, COLD = 0;
reg clk = 0; always #8.73 clk = ~clk;
int n = 0; always @(posedge clk) n <= n + 1;
wire lost   = GLITCH != 0 && n >= GLITCH && n < GLITCH + 500;
wire locked = n >= LOCK && !lost;
wire deaf   = n < DEAF || lost;
reg  load = 0, wr = 0, mr = 0, tr = 0; reg [18:0] wa = 0, ta = 0; reg [7:0] wd = 0; reg [18:1] ma = 0;
wire ready, wack, mok; wire [15:0] mq; wire [7:0] tq;
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire l, h, cs, ras, cas, we, cke;
`ifdef OLDS
wire init = n < 100;
`else
wire init, again;
mem_start start (.clk(clk), .locked(locked), .load(load), .init(init), .again(again));
`endif
sdram dut (.clk(clk), .init(init), .ready(ready), .map_req(tr), .map_a(ta), .map_q(tq), .m_req(mr), .m_a(ma), .m_q(mq), .m_ok(mok), .m_t(),
	.s_req(1'b0), .s_a(18'd0), .s_q(), .s_ok(), .s_t(), .wr_req(wr), .wr_a(wa), .wr_d(wd), .wr_ack(wack),
`ifdef RL
	.n_req(1'b0), .n_a(16'd0), .n_q(), .n_ok(), .n_t(),
`endif
`ifndef OLDS
	.again(again),
`endif
	.SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(l), .SDRAM_DQMH(h), .SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE(cke));
sdram_strict #(.CLK_PS(17460), .WORDS(262144), .SAY(1)) chip (.clk(~clk), .A(a), .BA(ba), .DQ(dq), .DQML(l), .DQMH(h), .nCS(cs | deaf), .nRAS(ras), .nCAS(cas), .nWE(we), .CKE(cke));
int bad = 0, modes = 0, told = 0; reg [15:0] w;
wire mrs = ~cs & ~ras & ~cas & ~we;
always @(negedge clk) if (mrs) begin told++; if (!deaf) modes++; end
function [7:0] v(input int i); v = 8'(i * 37 + (i >> 8) * 11 + 5); endfunction
initial begin
	#1; if (!COLD) begin chip.cl = 3; chip.bl = 8; chip.wsingle = 0; chip.mode = 1; chip.pall = 1; end
	// the menu sends the ROMs half a second later or more; here as soon as the core takes them
	wait (n > 200000 || ready); repeat (5) @(posedge clk); wait (n > GLITCH + 1000 && n > 60000);
	@(posedge clk) load <= 1; repeat (8) @(posedge clk); while (!ready) @(posedge clk);
	for (int i = 0; i < 4096; i++) begin wr <= 1; wa <= i; wd <= v(i); @(posedge clk); while (!wack) @(posedge clk); wr <= 0; @(posedge clk); end
	load <= 0; repeat (10) @(posedge clk);
	for (int i = 0; i < 2048; i++) begin mr <= 1; ma <= i; @(posedge clk); while (!mok) @(posedge clk); w = mq; mr <= 0; @(posedge clk); if (w !== {v(2*i+1), v(2*i)} && w !== {v(2*i), v(2*i+1)}) bad++; end
	$display("RESULT deaf %0d lock %0d glitch %0d cold %0d: %0d of 2048 words wrong, chip at %0d clocks and burst %0d, mode set %0d times, heard %0d, rules broken %0d (slow chips %0d)", DEAF, LOCK, GLITCH, COLD, bad, chip.cl, chip.bl, told, modes, chip.bad, chip.tight);
	$finish;
end
initial begin #40ms; $display("RESULT deaf %0d lock %0d glitch %0d cold %0d: NO END, ready %0d", DEAF, LOCK, GLITCH, COLD, ready); $finish; end
endmodule
