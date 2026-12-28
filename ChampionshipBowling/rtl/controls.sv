//
// Player controls: buttons to the board's switches; stick, analog stick, mouse and trackball to the
// movement of the board's trackballs.
// joy: 0 right, 1 left, 2 down, 3 up, 4 hook left, 5 hook right, 6 player change, 7 start 1P, 8 start 2P, 9 coin 1, 10 coin 2
//
module controls
(
	input             clk,
	input             reset,
	input             frame,        // once per picture
	input             line,         // once per line

	input      [10:0] joy0, joy1,
	input      [15:0] ana0, ana1,   // [15:8] down positive, [7:0] right positive
	input      [24:0] mouse,
	input       [1:0] stick_speed,  // 0 normal, 1 slow, 2 fast, 3 fastest
	input       [1:0] ball_speed,   // 0 = 1x, 1 = 1/2, 2 = 2x, 3 = 4x
	input             cocktail,
	input             test,         // Test switch: the coin lockout does not count
	input       [1:0] accept,       // coin lockout outputs: 1 = coins are taken
	input             ball_sel, ball_clr,

	output      [5:0] in1, in2,     // 0 = closed: coin 2, coin 1, player change, start, hook left, hook right
	output      [3:0] x1, y1, x2, y2
);

////////////////////   BUTTONS   ////////////////////

// An upright cabinet has one set of controls for everybody, so the second pad works it too.
wire [10:0] j0 = joy0 | (cocktail ? 11'd0 : {1'b0, joy1[9], 2'b00, joy1[6:0]});
wire mb = cocktail & ball_sel;      // the mouse is the ball of the player whose turn it is
wire left1  = j0[4]   | (mouse[0] & ~mb), right1 = j0[5]   | (mouse[1] & ~mb), sel1 = j0[6]   | (mouse[2] & ~mb);
wire left2  = joy1[4] | (mouse[0] &  mb), right2 = joy1[5] | (mouse[1] &  mb), sel2 = joy1[6] | (mouse[2] &  mb);
wire start2 = joy0[8] | joy1[7] | joy1[8];
wire start1 = joy0[7] | (start2 & ~cocktail);     // one Start button on an upright cabinet; it also adds players

// The program counts a coin when the switch opens and stops with COIN ERROR when it stays closed for
// a second, so every press becomes one pulse of 4 pictures. The lockout stops the coin itself.
wire [1:0] press = {joy0[10] | joy1[9] | joy1[10], joy0[9]};
wire [1:0] coin;
coin_pulse c1 (.clk(clk), .reset(reset), .frame(frame), .press(press[0]), .take(accept[0] | test), .coin(coin[0]));
coin_pulse c2 (.clk(clk), .reset(reset), .frame(frame), .press(press[1]), .take(accept[1] | test), .coin(coin[1]));

assign in1 = ~{coin, sel1, start1, left1, right1};
assign in2 = ~{coin, sel2, start2, left2, right2};

////////////////////   BALLS   ////////////////////

// digital stick: starts slowly for aiming, then speeds up
function signed [9:0] dig(input pos, input neg, input [3:0] v);
	dig = (pos & ~neg) ? {6'd0, v} : (neg & ~pos) ? -{6'd0, v} : 10'd0;
endfunction
function [3:0] pace(input [4:0] held, input [1:0] s);
	reg [3:0] top;
	begin
		case (s) 0: top = 6; 1: top = 3; 2: top = 10; 3: top = 15; endcase
		pace = held < 5 ? 4'd1 : held < 10 ? {1'b0, top[3:1]} : top;
	end
endfunction
function signed [9:0] ana(input signed [7:0] a, input [1:0] s);
	reg [7:0] m;
	begin
		m = a[7] ? -a : a;
		m = m < 16 ? 8'd0 : m - 8'd14;
		case (s) 0: m = m >> 3; 1: m = m >> 4; 2: m = m >> 2; 3: m = m >> 1; endcase
		ana = a[7] ? -{2'd0, m} : {2'd0, m};
	end
endfunction
function signed [9:0] scale(input signed [9:0] a, input [1:0] s);
	case (s)
		0: scale = a;
		1: scale = (a == 10'sd1 || a == -10'sd1) ? a : a / 10'sd2;
		2: scale = a > 10'sd200 ? 10'sd400 : a < -10'sd200 ? -10'sd400 : a <<< 1;
		3: scale = a > 10'sd100 ? 10'sd400 : a < -10'sd100 ? -10'sd400 : a <<< 2;
	endcase
endfunction

// Forward is the throw. The program wants more than 9 counts a picture for a throw and about 27 for the fastest ball
// (Track Ball Speed 10), so this direction is quicker than the aiming.
function [5:0] push(input [4:0] held, input [1:0] s);
	reg [5:0] top;
	begin
		case (s) 0: top = 20; 1: top = 12; 2: top = 27; 3: top = 35; endcase
		push = held < 2 ? 6'd2 : held < 4 ? {1'b0, top[5:1]} : top;
	end
endfunction
function signed [9:0] fwd(input signed [9:0] back, input [5:0] p, input up, input down);     // stick or pad, back positive
	fwd = (up & ~down) ? -{4'd0, p} : back;
endfunction
function signed [9:0] twice(input signed [9:0] a);
	twice = a[9] ? a <<< 1 : a;
endfunction

reg [4:0] h0, h1;
reg       mt = 0, fpend, mpend, add_m, add_f;
reg signed [9:0] mx, my, sx0, sy0, sx1, sy1;
wire      up = ~cocktail;
wire signed [9:0] ax0 = ana(ana0[7:0], stick_speed), ay0 = twice(ana(ana0[15:8], stick_speed));
wire signed [9:0] ax1 = ana(ana1[7:0], stick_speed), ay1 = twice(ana(ana1[15:8], stick_speed));
always @(posedge clk) begin
	mt <= mouse[24];
	add_m <= mt != mouse[24];
	mx <= scale({{2{mouse[4]}}, mouse[15:8]}, ball_speed);
	my <= -scale({{2{mouse[5]}}, mouse[23:16]}, ball_speed);
	add_f <= frame;
	sx0 <= dig(j0[0], j0[1], pace(h0, stick_speed)) + ax0 + (up ? ax1 : 10'sd0);
	sy0 <= fwd(dig(j0[2], 1'b0, pace(h0, stick_speed)), push(h0, stick_speed), j0[3], j0[2]) + ay0 + (up ? ay1 : 10'sd0);
	sx1 <= dig(joy1[0], joy1[1], pace(h1, stick_speed)) + ax1;
	sy1 <= fwd(dig(joy1[2], 1'b0, pace(h1, stick_speed)), push(h1, stick_speed), joy1[3], joy1[2]) + ay1;
	if (frame) begin
		h0 <= |j0[3:0]   ? (&h0 ? h0 : h0 + 1'd1) : 5'd0;
		h1 <= |joy1[3:0] ? (&h1 ? h1 : h1 + 1'd1) : 5'd0;
	end
	if (reset) begin h0 <= 0; h1 <= 0; end
end

// X counts up when the ball rolls right, Y when it rolls away from the player.
ball_axis bx1 (.clk(clk), .reset(reset), .line(line), .clr(ball_clr & ~ball_sel), .add_a(add_m & ~mb), .a(mx), .add_b(add_f), .b(sx0), .pos(x1));
ball_axis by1 (.clk(clk), .reset(reset), .line(line), .clr(ball_clr & ~ball_sel), .add_a(add_m & ~mb), .a(-my), .add_b(add_f), .b(-sy0), .pos(y1));
ball_axis bx2 (.clk(clk), .reset(reset), .line(line), .clr(ball_clr &  ball_sel), .add_a(add_m &  mb), .a(mx), .add_b(add_f), .b(sx1), .pos(x2));
ball_axis by2 (.clk(clk), .reset(reset), .line(line), .clr(ball_clr &  ball_sel), .add_a(add_m &  mb), .a(-my), .add_b(add_f), .b(-sy1), .pos(y2));

endmodule

// One direction of a ball: hands movement out in single steps, spread over the picture. The board's
// counters have 4 bits, so no more than 7 steps go out before the program has read them; the rest follows.
module ball_axis
(
	input                   clk,
	input                   reset,
	input                   line,
	input                   clr,    // the program starts counting from here
	input                   add_a, add_b,
	input signed      [9:0] a, b,
	output reg        [3:0] pos
);
localparam signed [11:0] MAX = 12'sd60;     // more than this is forgotten: the ball must stop when the hand does
reg signed [11:0] rest;
reg signed  [3:0] since;
reg         [2:0] wait_n;
wire signed [11:0] sum = rest + (add_a ? a : 10'sd0) + (add_b ? b : 10'sd0);
wire step = line & wait_n == 0 & rest != 0 & (rest[11] ? since != -4'sd7 : since != 4'sd7) & ~add_a & ~add_b & ~clr;
always @(posedge clk) begin
	if (line & wait_n != 0) wait_n <= wait_n - 1'd1;
	rest <= sum > MAX ? MAX : sum < -MAX ? -MAX : sum;
	if (clr) since <= 0;
	if (step) begin
		wait_n <= 3'd3;
		rest <= rest[11] ? rest + 12'sd1 : rest - 12'sd1;
		pos  <= rest[11] ? pos - 1'd1 : pos + 1'd1;
		since <= rest[11] ? since - 4'sd1 : since + 4'sd1;
	end
	if (reset) begin rest <= 0; since <= 0; wait_n <= 0; pos <= 0; end
end
endmodule

module coin_pulse
(
	input      clk,
	input      reset,
	input      frame,
	input      press,
	input      take,                // the lockout lets coins in
	output reg coin
);
reg       old = 1;
reg [2:0] n;
reg [3:0] more = 0;
always @(posedge clk) begin
	old <= press;
	if (frame & n != 0) begin n <= n - 1'd1; if (n == 4) coin <= 0; end
	// closed for 4 pictures, then open for at least 3; presses that come faster, or during a pause, wait
	if (n == 0 & more != 0) begin coin <= take; n <= take ? 3'd7 : 3'd0; end
	more <= more + (press & ~old & take & ~&more) - (n == 0 & more != 0);
	if (reset) begin coin <= 0; n <= 0; old <= 1; more <= 0; end
end
endmodule
