//============================================================================
//  Coco Loco: controls of the cabinet and the board
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cocoloco_game #(parameter MS = 40000, parameter [2:0] DOT_LAST = 3'd7)
(
	input             clk,
	input             reset,
	input             pause,
	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input             two_sticks,    // Coco Doble: two players at once
	input       [8:0] joy1,          // 0 right, 1 left, 2 down, 3 up, 4 speed, 5 start 1, 6 start 2, 7 coin 50, 8 coin 25
	input       [8:0] joy2,
	input       [7:0] dsw1,
	input       [7:0] dsw2,

	input       [1:0] rate,
	input             flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input             shorter,

	output            ce_pix,
	output      [3:0] color,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,
	output signed [15:0] audio
);

wire [8:0] joy = joy1 | joy2;

// Up, down, right, left
wire [3:0] s1 = {joy1[3], joy1[2], joy1[0], joy1[1]};
wire [3:0] s2 = {joy2[3], joy2[2], joy2[0], joy2[1]};

// The coin of 25 pesetas closes the coin line and the start line, that of 50
// only the coin line: that is how all three programs tell them apart.
wire [1:0] coin;
wire       halted;
coin_pulse #(MS) coin_pulse (.clk(clk), .reset(reset), .pause(halted), .press(joy[8:7]), .coin(coin));

// Coco Doble has no start button of its own: the speed button of player 1
// starts one player, that of player 2 starts two.
wire start = two_sticks ? (joy2[4] | joy[6]) : (joy[5] | joy[6]);
wire speed = two_sticks ? (joy1[4] | joy[5]) : joy[4];

cocoloco_board #(.DOT_LAST(DOT_LAST)) board
(
	.clk(clk), .reset(reset), .pause(pause),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.two_sticks(two_sticks), .stick1(two_sticks ? s1 : (s1 | s2)), .stick2(s2),
	.buttons({speed, start | coin[1], |coin}), .dsw1(dsw1), .dsw2(dsw2),
	.rate(rate), .flip(flip), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter),
	.ce_pix(ce_pix), .color(color), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .halted(halted), .audio(audio)
);

endmodule
