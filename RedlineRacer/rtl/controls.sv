//
// Player controls: each player has a wheel, a gas pedal and a start button.
// joy: 0 right, 1 left, 2 down, 3 up, 4 gas, 5 start, 6 coin, 7 service
// The wheel of the board turns without end and gives steps; 256 steps turn the car once round, and the game
// takes only a few of them for each picture. The pad and the analog stick give a speed, a mouse, a spinner or
// a paddle the steps themselves. The pedal has eight places.
//
module controls
(
	input             clk, reset,
	input             frame,        // once per picture of the board
	input       [7:0] joy0, joy1,
	input      [15:0] ana0, ana1,   // left stick:  [7:0] right positive
	input      [15:0] pedal0, pedal1, // right stick: [15:8] down positive
	input      [24:0] mouse,        // first player
	input       [8:0] spin0, spin1,
	input       [7:0] pad0, pad1,   // paddle
	input       [1:0] pad_speed,    // 0 normal, 1 slow, 2 fast
	input       [1:0] ball_speed,   // mouse, spinner, paddle: 0 = 1x, 1 = 1/2, 2 = 2x, 3 = 4x

	output      [2:0] gas1, gas2,
	output      [7:0] wheel1, wheel2,
	output reg        start1, start2, service,
	output            coin1, coin2
);
always @(posedge clk) begin
	start1 <= joy0[5]; start2 <= joy1[5]; service <= joy0[7] | joy1[7];
end
coin_pulse c1 (.clk(clk), .reset(reset), .frame(frame), .press(joy0[6]), .coin(coin1));
coin_pulse c2 (.clk(clk), .reset(reset), .frame(frame), .press(joy1[6]), .coin(coin2));

driver p1 (.clk(clk), .reset(reset), .frame(frame), .right(joy0[0]), .left(joy0[1]), .button(joy0[4] | mouse[0]), .ax(ana0[7:0]), .ay(pedal0[15:8]),
	.mt(mouse[24]), .mx({mouse[4], mouse[15:8]}), .spin(spin0), .paddle(pad0), .pad_speed(pad_speed), .ball_speed(ball_speed), .gas(gas1), .wheel(wheel1));
driver p2 (.clk(clk), .reset(reset), .frame(frame), .right(joy1[0]), .left(joy1[1]), .button(joy1[4]), .ax(ana1[7:0]), .ay(pedal1[15:8]),
	.mt(1'b0), .mx(9'd0), .spin(spin1), .paddle(pad1), .pad_speed(pad_speed), .ball_speed(ball_speed), .gas(gas2), .wheel(wheel2));
endmodule

module driver
(
	input             clk, reset, frame, right, left, button,
	input signed [7:0] ax, ay,
	input             mt,
	input signed [8:0] mx,
	input       [8:0] spin,
	input       [7:0] paddle,
	input       [1:0] pad_speed, ball_speed,
	output reg  [2:0] gas,
	output      [7:0] wheel
);
// pad and stick: speed in 1/16 steps a picture
reg         [6:0] top;
reg         [6:0] v;                    // the longer the pad is held the faster
reg  signed [7:0] sv;
wire        [7:0] am = ax[7] ? -ax : ax;
wire        [7:0] ad = am < 8'd12 ? 8'd0 : am - 8'd12;
wire       [14:0] ap = ad * top;        // about 116 x top at the end
wire signed [8:0] speed = (right & ~left) ? $signed({2'd0, v}) : (left & ~right) ? -$signed({2'd0, v}) : {sv[7], sv};
// mouse, spinner, paddle: steps still to go, in 1/2 steps, at most 12 whole ones a picture
reg  signed [11:0] todo;
wire signed [11:0] go = todo > 12'sd24 ? 12'sd24 : todo < -12'sd24 ? -12'sd24 : todo;
reg               mo = 0, so = 0;
reg         [7:0] po = 0;
reg               seen = 0;             // a paddle gives its place: the first value is no movement
reg  signed [8:0] in;
reg               inv = 0;
reg  signed [11:0] add;
always @* case (ball_speed) 0: add = in <<< 1; 1: add = in; 2: add = in <<< 2; 3: add = in <<< 3; endcase
wire signed [7:0] pd = paddle - po;

reg        [11:0] at;                   // place in 1/16 steps
assign wheel = at[11:4];
wire        [7:0] up = -ay;             // 1..128 when pushed up
always @(posedge clk) begin
	top <= pad_speed == 1 ? 7'd32 : pad_speed == 2 ? 7'd96 : 7'd56;
	sv  <= ax[7] ? -$signed({1'b0, ap[13:7]}) : $signed({1'b0, ap[13:7]});
	gas <= button ? 3'd7 : (ay[7] & up >= 8'd16) ? (up[7] ? 3'd7 : up[6:4]) : 3'd0;
	mo <= mt; so <= spin[8]; po <= paddle; inv <= 0;
	if (mt != mo) begin in <= mx; inv <= 1; end
	else if (spin[8] != so) begin in <= {spin[7], spin[7:0]}; inv <= 1; end
	else if (paddle != po) begin in <= {pd[7], pd}; inv <= seen; seen <= 1; end
	if (frame) begin
		at <= at + {{3{speed[8]}}, speed} + {go[8:0], 3'd0};
		todo <= todo - go + (inv ? add : 12'sd0);
		v <= ~(left ^ right) ? 7'd16 : v + 7'd4 > top ? top : v + 7'd4;
	end
	else if (inv) begin if (todo < 12'sd512 & todo > -12'sd512) todo <= todo + add; end
	if (reset) begin todo <= 0; v <= 16; at <= 0; seen <= 0; end
end
endmodule

// one press, one pulse of 4 pictures
module coin_pulse
(
	input      clk, reset, frame, press,
	output reg coin
);
reg       old = 1;
reg [2:0] n;
always @(posedge clk) begin
	old <= press;
	if (frame & n != 0) begin n <= n - 1'd1; if (n == 4) coin <= 0; end
	if (press & ~old & n == 0) begin coin <= 1; n <= 7; end
	if (reset) begin coin <= 0; n <= 0; old <= 1; end
end
endmodule
