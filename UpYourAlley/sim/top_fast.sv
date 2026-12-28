// Simulation at 14.318 MHz with plain memories
module top
(
	input clk, m_clk, m_pre, s_clk, s_pre, output m_tick, m_step, s_tick, s_step, input reset, pause, as_mame,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data,
	input nv_we, input [14:0] nv_a, input [7:0] nv_d, output [7:0] nv_q,
	input [3:0] button, input start1, start2, coin1, coin2, service, input [7:0] stick_y, stick_x,
	output px_we, output [8:0] px_x, output [7:0] px_y, px_c, output px_end,
	output [9:0] snd_ay, output [7:0] snd_dac0, snd_dac1
);
reg [7:0] rom [0:'h63FFF];
always @(posedge clk) if (rom_wr & rom_addr < 19'h64000) rom[rom_addr] <= rom_data;
reg pix_ce = 0; reg [7:0] ca = 0, aa = 0; reg cpu_ce = 0, cpu_ce2 = 0, ay_ce = 0; reg [1:0] ad = 0;
always @(posedge clk) begin
	pix_ce <= ~pix_ce; cpu_ce2 <= cpu_ce;
	if (ca >= 105 - 44) begin ca <= ca + 8'd44 - 8'd105; cpu_ce <= 1; end else begin ca <= ca + 8'd44; cpu_ce <= 0; end
	ay_ce <= 0;
	if (as_mame) begin if (aa >= 189 - 22) begin aa <= aa + 8'd22 - 8'd189; ay_ce <= 1; end else aa <= aa + 8'd22; end
	else if (pix_ce) begin ad <= ad + 1'd1; ay_ce <= ad == 0; end
end
wire [16:0] ma, sa, ta; wire mr, sr; reg [7:0] mq, sq, tq;
always @(posedge clk) begin mq <= rom[{2'd0, ma}]; sq <= rom[19'h1C000 + sa]; tq <= rom[19'h44000 + ta]; end
assign m_tick = cpu_ce, s_tick = cpu_ce2, m_step = board.m_step, s_step = board.s_step;
upyoural #(0) board
(
	.clk(clk), .reset(reset), .pause(pause), .pix_ce(pix_ce), .cpu_ce(cpu_ce), .cpu_ce2(cpu_ce2), .ay_ce(ay_ce), .ms_ce(pix_ce), .as_mame(as_mame),
	.m_rom_a(ma), .m_rom_rd(mr), .m_rom_q(mq), .m_rom_ok(1'b1), .s_rom_a(sa), .s_rom_rd(sr), .s_rom_q(sq), .s_rom_ok(1'b1),
	.map_a(ta), .map_req(), .map_q(tq),
	.gfx_we(rom_wr & rom_addr >= 19'h38000 & rom_addr < 19'h44000), .gfx_wa(rom_addr[15:0] - 16'h8000), .gfx_wd(rom_data),
	.nv_changed(), .*
);
endmodule
