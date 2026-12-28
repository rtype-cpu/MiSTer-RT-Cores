//============================================================================
//  3-D Bowling: controls, coin, pause and sound around the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module bowl3d_game
#(
	parameter DOT = 8
)
(
	input             clk,
	input             reset,
	input             pause,

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	// 0 right, 1 left, 4 fast, 5 slow, 6 hook left, 7 hook right, 8 start (of this pad's player), 9 start 2 players, 10 coin
	input      [10:0] joy0,
	input      [10:0] joy1,
	input             one_pad,       // both pads play for both players, who take turns
	input       [7:0] dsw,

	input             flip,
	input             cocktail,
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input             sound_on,

	output            ce_pix,
	output      [1:0] level,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,
	output            player2,
	output signed [15:0] audio
);

wire [10:0] a = one_pad ? (joy0 | joy1) : joy0;
wire [10:0] b = one_pad ? (joy0 | joy1) : joy1;
wire start1 = joy0[8];
wire start2 = joy1[8] | joy0[9] | joy1[9];

// A joystick cannot point to both sides, a pad can
wire [1:0] da = (&a[1:0]) ? 2'b00 : a[1:0];
wire [1:0] db = (&b[1:0]) ? 2'b00 : b[1:0];

wire       frozen;
wire [7:0] bits;

bowl3d_board #(.DOT(DOT)) board
(
	.clk(clk), .reset(reset), .pause(pause),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in0(~{1'b0, start1, da[1], da[0], a[4], a[5], a[6], a[7]}),
	.in1(~{1'b0, start2, db[1], db[0], b[4], b[5], b[6], b[7]}),
	.dsw(dsw), .coin(joy0[10] | joy1[10]),
	.flip(flip), .cocktail(cocktail), .h_adj(h_adj), .v_adj(v_adj),
	.as_mame(1'b0), .x_on(1'b0), .x_sense(1'b0), .x_dots(8'd0),
	.ce_pix(ce_pix), .level(level), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.sound(bits), .flag(player2), .frozen(frozen)
);

bowl3d_sound sound
(
	.clk(clk), .ce(ce_pix), .reset(reset), .pause(frozen), .on(sound_on), .bits_in(bits), .audio(audio)
);

endmodule
