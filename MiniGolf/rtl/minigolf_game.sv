//============================================================================
//  Mini Golf: controls of the cabinet, the board, its sound
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module minigolf_game #(parameter MS = 48384, parameter [2:0] DOT_LAST = 3'd7)
(
	input              clk,
	input              reset,
	input              pause,
	input              rom_wr,
	input       [14:0] rom_addr,
	input        [7:0] rom_data,

	// 0 right, 1 left, 2 down, 3 up, 4 plunger, 5 course, 6 start, 7 coin 1, 8 coin 2, 9 slam switch
	input        [9:0] joy,
	input signed [7:0] ana_x,
	input signed [7:0] ana_y,
	input              spin_strobe,
	input signed [7:0] spin,
	input        [1:0] spin_div,
	input              reverse,
	input              stick_pull,    // stick down pulls the plunger too
	input              service,
	input        [7:0] dsw,
	input              tune_on,
	input              guess_on,

	input              flip,
	input        [3:0] h_adj,
	input        [3:0] v_adj,

	output             ce_pix,
	output       [1:0] color,
	output             hblank,
	output             vblank,
	output             hsync,
	output             vsync,
	output       [7:0] lamps,
	output signed [15:0] audio
);

// The pause begins and ends below the last line of a picture, so whole pictures are
// left out and the program meets the beam where it left it. All timers stop with it.
wire frame;
reg  hold_all = 0;
always @(posedge clk) begin
	if (frame) hold_all <= pause;
	if (reset) hold_all <= 0;
end

wire [1:0] coin;
coin_pulse #(MS) coin1 (.clk(clk), .reset(reset), .pause(hold_all), .press(joy[7]), .coin(coin[0]));
coin_pulse #(MS) coin2 (.clk(clk), .reset(reset), .pause(hold_all), .press(joy[8]), .coin(coin[1]));

wire  [7:0] pos;
wire        fire, dial_rd;
wire [21:0] hold;
dial_control #(MS) dial
(
	.clk(clk), .reset(reset), .pause(hold_all),
	.left(joy[1]), .right(joy[0]), .ana_x(ana_x), .spin_strobe(spin_strobe), .spin(spin), .spin_div(spin_div), .reverse(reverse), .dial_rd(dial_rd), .pos(pos),
	.ana_on(stick_pull), .ana_y(ana_y), .fire(fire), .hold(hold)
);

wire       speaker, snd_wr;
wire [7:0] snd_data;
minigolf_board #(.DOT_LAST(DOT_LAST)) board
(
	.clk(clk), .reset(reset), .pause(hold_all),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.dsw(dsw), .coin(coin), .slam(joy[9]), .service(service), .start(joy[6]), .course(joy[5]),
	.dial(pos), .pull(joy[4] | (stick_pull & joy[2])), .fire(fire), .hold(hold),
	.flip(flip), .h_adj(h_adj), .v_adj(v_adj), .x_tick(1'b0), .x_irq(1'b0), .x_vblank(1'b0), .x_bar(2'd0),
	.ce_pix(ce_pix), .color(color), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.lamps(lamps), .speaker(speaker), .snd_wr(snd_wr), .snd_data(snd_data), .frame(frame), .dial_rd(dial_rd)
);

minigolf_sound sound
(
	.clk(clk), .reset(reset), .ce(ce_pix), .frame(frame && !hold_all), .mute(hold_all),
	.tune_on(tune_on), .guess_on(guess_on), .speaker(speaker), .snd_wr(snd_wr), .snd_data(snd_data), .audio(audio)
);

endmodule
