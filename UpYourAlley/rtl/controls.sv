//
// Player controls. The cabinet has one set for both players, who take turns, so both pads do the same.
// joy: 0 right, 1 left, 2 down, 3 up, 4 arrow left, 5 arrow right, 6 man left, 7 man right,
//      8 start 1P, 9 start 2P, 10 coin 1, 11 coin 2, 12 service
// The two sticks of the board are potentiometers. Speed: back = high, forward = low; the ball leaves the
// hand when the stick goes forward, the quicker the faster. Hook: left = low.
// Alley Master throws only when the stick comes forward by a quarter of its way from one look at it to the
// next, and how far back it was makes the speed. There the pad goes back slowly and forward at once.
//
module controls
(
	input             clk, reset,
	input             frame,        // once per picture of the board
	input      [12:0] joy0, joy1,
	input      [15:0] ana0, ana1,   // [15:8] down positive, [7:0] right positive
	input      [24:0] mouse,
	input       [1:0] pad_speed,    // how fast the stick follows the pad: 0 normal, 1 slow, 2 fast
	input       [1:0] ball_speed,   // mouse, trackball: 0 = 1x, 1 = 1/2, 2 = 2x, 3 = 4x
	input             swap_fwd,     // pull forward and push back the other way round
	input             alley,        // Alley Master: other centre and range

	output reg  [3:0] button,       // as the board has them: C0 D7, D0 D7, D0 D6, C0 D6
	output reg        start1, start2, service,
	output            coin1, coin2,
	output reg  [7:0] stick_y, stick_x
);
wire [12:0] j = joy0 | joy1;
always @(posedge clk) begin
	button  <= {j[7], j[6], j[5] | mouse[1], j[4] | mouse[0]};
	start1  <= j[8]; start2 <= j[9]; service <= j[12];
end
coin_pulse c1 (.clk(clk), .reset(reset), .frame(frame), .press(j[10]), .coin(coin1));
coin_pulse c2 (.clk(clk), .reset(reset), .frame(frame), .press(j[11]), .coin(coin2));

localparam signed [8:0] TOP = 9'sd104;
function signed [8:0] ana(input signed [7:0] a);       // 0..127 to 0..TOP, small ones are 0
	reg [7:0] m; reg [14:0] p;
	begin
		m = a[7] ? -a : a;
		p = (m < 8 ? 8'd0 : m - 8'd8) * 7'd112;
		m = p[14:7] > TOP[7:0] ? TOP[7:0] : p[14:7];
		ana = a[7] ? -{1'b0, m} : {1'b0, m};
	end
endfunction
function signed [8:0] lim(input signed [10:0] a);
	lim = a > TOP ? TOP : a < -TOP ? -TOP : a[8:0];
endfunction
function signed [8:0] to(input signed [8:0] at, input signed [8:0] want, input [6:0] v);   // go there with v a picture
	reg signed [9:0] d;
	begin d = want - at; to = d > $signed({3'd0, v}) ? at + $signed({2'd0, v}) : d < -$signed({3'd0, v}) ? at - $signed({2'd0, v}) : want; end
endfunction
wire signed [9:0] ax = ana(ana0[7:0]) + ana(ana1[7:0]), ay = ana(ana0[15:8]) + ana(ana1[15:8]);
wire signed [8:0] dx = (j[0] & ~j[1]) ? TOP : (j[1] & ~j[0]) ? -TOP : 9'sd0;
wire signed [8:0] dy = (j[2] & ~j[3]) ? TOP : (j[3] & ~j[2]) ? -TOP : 9'sd0;

reg  signed [8:0] px, py, bx, by;                       // pad, ball
reg         [6:0] vy;
reg         [3:0] idle;
reg               mt = 0;
wire signed [8:0] mx = {mouse[4], mouse[15:8]}, my = {mouse[5], mouse[23:16]};
function signed [10:0] scale(input signed [8:0] a, input [1:0] s);
	case (s) 0: scale = a; 1: scale = a >>> 1; 2: scale = a <<< 1; 3: scale = a <<< 2; endcase
endfunction
reg  signed [8:0] ox, oy;
reg  signed [10:0] sx, sy;
always @(posedge clk) begin
	mt <= mouse[24];
	vy <= alley ? (pad_speed == 1 ? 7'd2 : pad_speed == 2 ? 7'd8 : 7'd4) : pad_speed == 1 ? 7'd8 : pad_speed == 2 ? 7'd32 : 7'd16;
	if (frame) begin
		px <= to(px, dx, 7'd12);
		py <= (alley & (swap_fwd ? dy > py : dy < py)) ? dy : to(py, dy, vy);
		if (idle != 15) idle <= idle + 1'd1; else begin bx <= to(bx, 9'sd0, 7'd4); by <= to(by, 9'sd0, 7'd4); end
	end
	if (mt != mouse[24]) begin
		idle <= 0;
		bx <= lim(bx + scale(mx, ball_speed)); by <= lim(by - scale(my, ball_speed));
	end
	sx <= px + ax + bx; sy <= py + ay + by;
	ox <= lim(sx); oy <= swap_fwd ? -lim(sy) : lim(sy);
	stick_x <= alley ? 8'd91 + ox[7:0] - {{3{ox[8]}}, ox[7:3]} : 8'd114 + ox[7:0];
	stick_y <= alley ? 8'd91 + oy[7:0] - {{3{oy[8]}}, oy[7:3]} : 8'd114 + oy[7:0];
	if (reset) begin px <= 0; py <= 0; bx <= 0; by <= 0; idle <= 0; end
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
