// test bench top: player controls, board, real memory controller, chip model
module tb_top
(
	input [3:0] h_adj, v_adj, input [1:0] shorter, input clk, input cpu_clk /* verilator public_flat_rd */, output cpu_en, input reset, pause, as_mame, output paused,
	input locked,
	input ioctl_wr, input [24:0] ioctl_addr, input [7:0] ioctl_dout, output ioctl_wait,
	input nv_wr, output [7:0] nv_q, output nv_changed,
	input [10:0] joy0, joy1, input [15:0] ana0, ana1, input [24:0] mouse, input [1:0] stick_speed, ball_speed,
	output [5:0] in1, in2, input [7:0] dsw, output [3:0] x1, y1, x2, y2, output ball_sel, ball_clr, output [7:0] misc,
	output ce_pix, output [14:0] rgb, output hblank, vblank, hsync, vsync, frame, line_start, over,
	output signed [15:0] left, right, output snd_tick, output [31:0] bad,
	output wr, output [15:0] wa, output [7:0] wd, output rd_snd
);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire dqml, dqmh, ncs, nras, ncas, nwe, cke;
`ifdef OLDLOCK
wire lk = 1;
`else
wire lk = locked;
`endif
champbwl_mem mem (.locked(lk), .SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(dqml), .SDRAM_DQMH(dqmh), .SDRAM_nCS(ncs),
	.SDRAM_nRAS(nras), .SDRAM_nCAS(ncas), .SDRAM_nWE(nwe), .SDRAM_CKE(cke), .*);

controls controls (.clk(clk), .reset(reset), .frame(frame & ~paused), .line(line_start & ~paused), .cocktail(~dsw[1]), .test(~dsw[0]), .accept({misc[3], misc[2]}), .*);
sdram_model chip (.clk(clk), .locked(locked), .dq(dq), .a(a), .ba(ba), .dqm({dqmh, dqml}), .ras_n(nras), .cas_n(ncas), .we_n(nwe));
assign bad = chip.bad;
assign cpu_en = mem.board.cpu_ce | reset;
assign wr = mem.board.wr, wa = mem.board.a, wd = mem.board.dout, rd_snd = mem.board.rd & mem.board.cs_snd;
endmodule
