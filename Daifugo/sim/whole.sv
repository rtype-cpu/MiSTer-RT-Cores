// Board, stick and pause wired as in Arcade-Daifugo.sv, for tb_whole.cpp. BIG: with the clock of the FPGA, 48 MHz
module whole
(
	input clk, reset, rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
`ifndef BIG
	input cpu_clk, output cpu_step,
`endif
	input [11:0] joy1, joy2, input osd, turn, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync
);
wire [15:1] keys1, keys2; wire [2:1] coin; wire [7:0] cards1, cards2; wire [3:0] mark1, mark2; wire pause_btn, stopped;
controls
`ifndef BIG
#(.MS(12000))
`endif
controls (.clk(clk), .stop(stopped | reset), .joy1(joy1), .joy2(joy2), .ps2_key(11'd0), .cards1(cards1), .cards2(cards2),
	.keys1(keys1), .keys2(keys2), .coin(coin), .mark1(mark1), .mark2(mark2), .pause(pause_btn));
reg paused = 0, pause_old = 0;
always @(posedge clk) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | osd) & ~reset;
daifugo_board board
(
	.clk(clk), .reset(reset), .pause_in(pause), .stopped(stopped), .as_mame(1'b0),
`ifndef BIG
	.cpu_clk(cpu_clk), .cpu_step(cpu_step), .sim_irq(1'b0),
`endif
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in_dsw(8'hF8), .keys1(keys1), .keys2(keys2), .coin(coin), .counter(),
	.turn(turn), .h_adj(h_adj), .v_adj(v_adj), .mark1(mark1), .mark2(mark2), .cards1(cards1), .cards2(cards2),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio()
);
endmodule
