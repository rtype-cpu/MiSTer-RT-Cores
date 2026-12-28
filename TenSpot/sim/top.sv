// Board and controls together, as in the MiSTer core
module top
(
	input clk, reset, pause, waits, turn, names, rom_wr, solo, cmp, fire_next,
	input [17:0] rom_addr, input [7:0] rom_data, input [59:0] dsw,
	input [16:0] star_at, input [3:0] solo_game, input [23:0] solo_in,
	input [31:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	output ce_out, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio, output frame, halt, coin_count
);
wire [7:0] in0, in1; wire [1:0] coin, start; wire next; wire [3:0] game;
controls controls (.clk(clk), .reset(reset), .frame(frame), .halt(halt), .game(game), .fire_next(fire_next), .joy_0(joy_0[15:0]), .joy_1(joy_1[15:0]),
	.in0(in0), .in1(in1), .coin(coin), .start(start), .next(next), .pause());
tenspot_board board (.*);
endmodule
