// Board and controls together, as in the MiSTer core
module top
(
	input clk, reset, pause, no_wait, long_coin, osd_flip, rom_wr,
	input [1:0] game, input [7:0] dsw, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [13:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
wire [7:0] in0, in1, in0_c;
wire coin, cocktail, halted;
controls controls (.*, .in0(in0_c), .spaceint(game == 2), .pause());
// long_coin: the coin switch without the one-shot, as MAME has it
assign in0 = (long_coin && game != 2) ? {in0_c[7:1], joy_0[7]} : in0_c;
astinvad_board #(.PIX(2)) board (.*);
endmodule
