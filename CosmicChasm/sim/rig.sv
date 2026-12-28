// controls and board together, for tests with coin buttons, a pad and pauses
module rig
(
	input clk, reset, pause, as_mame, smooth, wide, flip, loud_sq, test,
	input rom_wr, input [16:0] rom_a, input [7:0] rom_d, dsw, btn,
	input [3:0] h_adj, v_adj,
	input [2:0] coin_in, input [1:0] right, left,
	output [15:0] audio, output [2:0] coin, output [7:0] dial
);
controls controls
(
	.clk(clk), .pause(pause), .right(right), .left(left), .stick_1(0), .stick_2(0), .paddle_1(0), .paddle_2(0),
	.spinner_1(0), .spinner_2(0), .mouse(0), .speed(0), .reverse(1'b0), .dial(dial), .coin_in(coin_in), .coin(coin)
);
board board
(
	.clk(clk), .reset(reset), .pause(pause), .as_mame(as_mame), .rom_wr(rom_wr), .rom_a(rom_a), .rom_d(rom_d), .dsw(dsw), .dial(dial), .btn(btn),
	.coin(coin), .loud_sq(loud_sq), .test(test), .slam(1'b0), .smooth(smooth), .wide(wide), .flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(), .rgb(), .hblank(), .vblank(), .hsync(), .vsync(), .audio(audio)
);
endmodule
