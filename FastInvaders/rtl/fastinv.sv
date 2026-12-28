// Fast Invaders: the board, its sound board, and the picture output
module fastinv
(
	input  logic               clk,         // 48 MHz
	input  logic               reset,
	input  logic               pause,
	input  logic               v8275,

	input  logic               coin, start1, start2, fire, tilt, left, right,
	input  logic         [7:0] dip,

	input  logic               flip, smooth, rate50, narrow,
	input  logic         [3:0] hpos,
	input  logic         [4:0] vpos,
	input  logic         [1:0] shot_speed,

	output logic               ce_pix,
	output logic               hblank, vblank, hsync, vsync, pix,
	output logic signed [15:0] audio,

	input  logic               dl_wr,
	input  logic        [15:0] dl_addr,
	input  logic         [7:0] dl_data
);
logic       ce, held, px, de, frame_end, coin_counter, coin_ff, coin_in;
logic [9:0] h;
logic [8:0] v;
logic [4:0] snd;

fi_machine machine(.clk, .ce, .rst(reset), .v8275, .dl_wr, .dl_addr, .dl_data,
	.coin(coin_in), .start1, .start2, .fire, .tilt, .left, .right, .dip(dip[7:2]), .shot_speed,
	.h, .v, .px, .de, .frame_end, .snd, .coin_ff, .coin_counter);

// no coin is lost while the board is held or busy
fi_coin coins(.clk, .rst(reset), .ce, .coin, .busy(coin_ff), .out(coin_in));

fi_video video(.clk, .v8275, .rate50, .narrow, .smooth, .flip, .hpos, .vpos, .stop(pause), .ce, .held,
	.h, .v, .px, .frame_end, .ce_pix, .hblank, .vblank, .hsync, .vsync, .pix);

logic [8:0] sdiv = 0;                      // 48 MHz / 500 = 96 kHz
always_ff @(posedge clk) sdiv <= sdiv == 9'd499 ? 9'd0 : sdiv + 9'd1;
fi_sound sound(.clk, .rst(reset), .ce(sdiv == 0), .mute(held), .snd, .out(audio));
endmodule
