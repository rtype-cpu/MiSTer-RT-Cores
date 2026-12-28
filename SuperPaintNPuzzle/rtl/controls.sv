//
// Player controls. The cabinet has a touch screen, ten colour buttons, two coin slots and a service switch. Here a
// pointer takes the place of the finger: stick, analog stick, mouse and trackball move it, a button presses.
// joy: 0 right, 1 left, 2 down, 3 up (as the player sees them), 4 touch, 5 previous colour, 6 next colour, 7 coin 1, 8 coin 2,
//      9 service switch (each press turns it over), 10 pause (handled outside), 11 to 20 white, yellow, green, blue, red, pink, light blue, light green, brown, tan
//
module controls
(
	input             clk,
	input             reset,
	input             run,          // the game runs, no pause
	input             frame,        // once per picture

	input      [31:0] joy0, joy1,
	input      [15:0] ana0, ana1,   // [15:8] down positive, [7:0] right positive
	input      [24:0] mouse,
	input       [1:0] stick_speed,  // 0 normal, 1 slow, 2 fast, 3 fastest
	input       [1:0] ball_speed,   // 0 = 1/2 dot for each count, 1 = 1/4, 2 = 1, 3 = 2
	input             service_menu, // the same from the menu
	input             cur_set,      // the program has set its colour in use to
	input       [3:0] cur,          // this one, 0 white to 9 tan

	output      [7:0] in0, in1,
	output            coin2,
	output reg        press,
	output      [7:0] px,           // 0 to 199
	output      [8:0] py,           // 0 to 319
	output reg  [9:0] touch_x, touch_y,
	output reg        moved         // the pointer or a button was used
);

////////////////////   BUTTONS   ////////////////////

wire [31:0] j = joy0 | joy1;
wire        c1, c2;
coin_pulse coin_1 (.clk(clk), .reset(reset), .frame(frame & run), .press(j[7]), .coin(c1));
coin_pulse coin_2 (.clk(clk), .reset(reset), .frame(frame & run), .press(j[8]), .coin(c2));
assign coin2 = c2;

// The service switch stays where it is put: the program shows its service menu as long as it is closed, and saves the settings
// with their check sum when it opens. So one press closes it, the next one opens it.
reg        service = 0, sw_old = 1;
wire       sw = j[9] | service_menu;
always @(posedge clk) begin
	sw_old <= sw;
	if (sw & ~sw_old) service <= ~service;
	if (reset) begin service <= 0; sw_old <= 1; end
end

// Colours. "Next" and "previous" work the button of the neighbour for 5 pictures, then 2 without.
reg  [3:0] sel = 4, act = 4;        // the colour in use, 0 white to 9 tan; the button that is worked
reg        want = 0;
reg  [2:0] n = 0;
reg        prev_old = 1, next_old = 1;
wire       b_prev = j[5] | mouse[2], b_next = j[6] | mouse[1];
wire [9:0] col = j[20:11] | (n > 2 ? 10'd1 << act : 10'd0);
integer i;
always @(posedge clk) begin
	prev_old <= b_prev; next_old <= b_next;
	if (frame & run) begin
		if (n != 0) n <= n - 1'd1;
		else if (want) begin n <= 7; act <= sel; want <= 0; end
	end
	if (cur_set & ~want) sel <= cur;    // the program begins each picture with red, or with a button that it had not looked at yet
	for (i = 0; i < 10; i = i + 1) if (j[11 + i]) begin sel <= i[3:0]; want <= 0; end
	// quick steps: only the last colour is sent, when the button before is open again
	if (b_next & ~next_old) begin sel <= sel == 9 ? 4'd0 : sel + 1'd1; want <= 1; end
	else if (b_prev & ~prev_old) begin sel <= sel == 0 ? 4'd9 : sel - 1'd1; want <= 1; end
	if (reset) begin n <= 0; want <= 0; sel <= 4; prev_old <= 1; next_old <= 1; end
end
assign in0 = {col[5], col[6], col[7], col[8], col[9], 2'b00, service};
assign in1 = {col[0], col[1], col[2], col[3], col[4], 2'b00, c1};

////////////////////   POINTER   ////////////////////

// Places are kept in 1/8 dot. A direction moves the pointer 1 dot for each picture at first and up to 4 after half a second.
function signed [8:0] speed(input signed [8:0] v, input [1:0] s);
	case (s)
		0: speed = v;
		1: speed = v / 9'sd2;
		2: speed = v + v / 9'sd2;
		3: speed = v * 9'sd2;
	endcase
endfunction
reg  [4:0] held = 0;
wire [5:0] pace = held < 6 ? 6'd8 : held < 31 ? {1'b0, held} + 6'd2 : 6'd32;
function signed [8:0] dig(input pos, input neg, input [5:0] p);
	dig = pos == neg ? 9'sd0 : neg ? -{3'd0, p} : {3'd0, p};
endfunction
// analog stick: still near the middle, 3 dots for each picture at the edge
function signed [8:0] ana(input signed [7:0] a);
	reg [7:0] m; reg [15:0] q;
	begin
		m = a[7] ? -a : a;
		m = m < 14 ? 8'd0 : m - 8'd13;
		q = m * m;
		ana = a[7] ? -{3'd0, q[14:9]} - {8'd0, q[8:6] != 0} : {3'd0, q[14:9]} + {8'd0, q[8:6] != 0};
	end
endfunction
function signed [11:0] ball(input signed [8:0] a, input [1:0] s);
	case (s)
		0: ball = {{3{a[8]}}, a} <<< 2;
		1: ball = {{3{a[8]}}, a} <<< 1;
		2: ball = {{3{a[8]}}, a} <<< 3;
		3: ball = {{3{a[8]}}, a} <<< 4;
	endcase
endfunction
// a sum that stays inside the picture
function [11:0] clip(input signed [13:0] a, input [11:0] top);
	clip = a < 0 ? 12'd0 : a > $signed({2'b00, top}) ? top : a[11:0];
endfunction
localparam [11:0] TX = 199 * 8 + 7, TY = 319 * 8 + 7;

reg               mt = 0;
reg        [11:0] x = 100 * 8, y = 160 * 8;
reg signed  [8:0] sx, sy, ax, ay;
reg signed [11:0] mx, my;
reg         [1:0] step = 0;
assign px = x[10:3], py = y[11:3];
always @(posedge clk) begin
	sx <= speed(dig(j[0], j[1], pace), stick_speed);
	sy <= speed(dig(j[2], j[3], pace), stick_speed);
	ax <= speed(ana(ana0[7:0])  + ana(ana1[7:0]),  stick_speed);
	ay <= speed(ana(ana0[15:8]) + ana(ana1[15:8]), stick_speed);
	mx <= ball({mouse[4], mouse[15:8]}, ball_speed);
	my <= -ball({mouse[5], mouse[23:16]}, ball_speed);
	mt <= mouse[24];
	step <= {step[0], mt != mouse[24]};
	if (frame) begin
		held <= |j[3:0] ? (&held ? held : held + 1'd1) : 5'd0;
		x <= clip($signed({2'b00, x}) + sx + ax, TX);
		y <= clip($signed({2'b00, y}) + sy + ay, TY);
		// the finger is taken once a picture, so that the board sees one place for each press
		press <= j[4] | mouse[0];
	end
	else if (step[0]) begin
		x <= clip($signed({2'b00, x}) + mx, TX);
		y <= clip($signed({2'b00, y}) + my, TY);
	end
	moved <= j[31:0] != 0 | (ax != 0) | (ay != 0) | step[0] | (mouse[2:0] != 0);

	// Place in the numbers of the touch panel. The program turns them back with
	// x = (X - 20) * 16 / 49 and y = 200 - (Y - 38) * 10 / 47 in the picture on its side.
	touch_x <= ({6'd0, py} * 15'd49 + 15'd15) / 15'd16 + 15'd20;
	touch_y <= 10'd38 + t10[28:19];
	t47 <= ({7'd0, px} + 15'd1) * 15'd47 + 15'd9;
	if (reset) begin press <= 0; held <= 0; step <= 0; end
end
reg  [14:0] t47;
wire [30:0] t10 = t47 * 16'd52429;       // / 10
endmodule

// The program counts a coin when the switch closes, and again when it is still closed about 100 ms later. A real coin is
// quicker than that, so every press becomes one pulse of 2 pictures, 33 ms, however long the button is held. Presses are
// counted at any time, also in a pause, and handed to the game one after the other while it runs.
module coin_pulse
(
	input      clk,
	input      reset,
	input      frame,
	input      press,
	output reg coin
);
reg       old = 1;
reg [2:0] n = 0;
reg [4:0] due = 0;           // presses that the game has not seen yet, 31 at most
wire      add = press & ~old & ~&due;
wire      go  = frame & n == 0 & due != 0;
always @(posedge clk) begin
	old <= press;
	due <= due + add - go;
	if (frame) begin
		if (n != 0) begin n <= n - 1'd1; if (n == 5) coin <= 0; end
		else if (go) begin coin <= 1; n <= 6; end                  // closed for 2 pictures, then open for at least 5
	end
	if (reset) begin coin <= 0; n <= 0; old <= 1; due <= 0; end
end
endmodule
