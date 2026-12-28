//============================================================================
//  Tri-Sports: mouse or trackball, analog sticks and pads turned into the steps
//  of the one trackball, buttons into the switches of the board. The players
//  take turns at the same controls, so both pads do the same.
//
//  Movement is kept in quarters of a step, as in MAME: four mouse counts are
//  one step at 1x.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter GAP = 8)          // lines between two steps
(
	input             clk,
	input             reset,
	input             field,                    // one clock for each field
	input             line,                     // one clock for each line, only while the board runs
	input             run,                      // the board runs

	input      [31:0] joy0, joy1,               // 4 button 1, 5 button 2, 6 coin 1, 7 coin 2, 8 service coin, 9 tilt, 10 test switch, 11 pause
	input      [15:0] ana0, ana1,               // [15:8] Y, [7:0] X, signed
	input      [24:0] mouse,
	input       [1:0] stick_speed,              // 0 normal, 1 slow, 2 fast, 3 fastest
	input       [1:0] ball_speed,               // 0 1x, 1 1/2x, 2 2x, 3 4x
	input             test_menu,

	output     [15:0] in0,
	output reg        ball_x, ball_y,           // steps
	output reg        ball_l, ball_d,           // left, down
	output            pause_btn
);

wire [31:0] joy = joy0 | joy1;
reg         test_old, test_sw;
always @(posedge clk) begin
	test_old <= joy[10];
	if (joy[10] & ~test_old) test_sw <= ~test_sw;
	if (reset) test_sw <= 0;
end
wire        coin1, coin2, serv;
coin_pulse c1 (.clk(clk), .reset(reset), .line(line), .btn(joy[6]), .out(coin1));
coin_pulse c2 (.clk(clk), .reset(reset), .line(line), .btn(joy[7]), .out(coin2));
coin_pulse c3 (.clk(clk), .reset(reset), .line(line), .btn(joy[8]), .out(serv));
assign in0 = ~{2'b00, joy[5] | mouse[1], joy[4] | mouse[0], 5'd0, serv, test_sw ^ test_menu, joy[9], 2'b00, coin2, coin1};
assign pause_btn = joy[11];

// pads: slow at first for aiming, faster when held
function [6:0] top(input [1:0] s);
	case (s) 0: top = 20; 1: top = 10; 2: top = 40; 3: top = 64; endcase
endfunction
reg  [4:0] hold;
wire [6:0] sp = hold < 6 ? 7'd2 : hold < 12 ? top(stick_speed) >> 1 : top(stick_speed);
function signed [10:0] dig(input pos, input neg, input [6:0] v);
	dig = (pos & ~neg) ? {4'd0, v} : (neg & ~pos) ? -{4'd0, v} : 11'sd0;
endfunction
// sticks: 1/8 of the deflection beyond a dead zone, times the speed
function signed [10:0] ana(input signed [7:0] a, input [1:0] s);
	reg [7:0] m; reg [10:0] q;
	begin
		m = a[7] ? -a : a;
		m = m < 16 ? 8'd0 : m - 8'd15;
		case (s) 0: q = m >> 2; 1: q = m >> 3; 2: q = m >> 1; default: q = m; endcase
		ana = a[7] ? -$signed(q) : $signed(q);
	end
endfunction
function signed [10:0] scale(input signed [8:0] a, input [1:0] s, input odd);
	case (s)
		0: scale = a;
		1: scale = ($signed({{2{a[8]}}, a}) + $signed({10'd0, odd})) >>> 1;
		2: scale = {a[8], a, 1'b0};
		3: scale = {a, 2'b00};
	endcase
endfunction

reg                mt, fpend, mpend, odd;
reg signed  [12:0] px, py;
reg signed  [10:0] dx, dy;
reg                add;
reg          [5:0] gap;
function signed [12:0] sat(input signed [12:0] v);
	sat = v > 13'sd2000 ? 13'sd2000 : v < -13'sd2000 ? -13'sd2000 : v;
endfunction
wire signed [12:0] ax = px + (add ? dx : 11'sd0), ay = py + (add ? dy : 11'sd0);

always @(posedge clk) begin
	add <= 0; ball_x <= 0; ball_y <= 0;
	mt <= mouse[24];
	if (field) fpend <= 1;
	if (mt ^ mouse[24]) mpend <= 1;
	if (!add) begin
		if (mpend) begin
			dx <= scale({mouse[4], mouse[15:8]}, ball_speed, odd); dy <= scale({mouse[5], mouse[23:16]}, ball_speed, odd);
			odd <= ~odd; add <= run; mpend <= 0;          // what is moved during a pause is dropped
		end
		else if (fpend) begin
			dx <= dig(joy[0], joy[1], sp) + ana(ana0[7:0], stick_speed) + ana(ana1[7:0], stick_speed);
			dy <= dig(joy[3], joy[2], sp) - ana(ana0[15:8], stick_speed) - ana(ana1[15:8], stick_speed);
			hold <= |joy[3:0] ? (&hold ? hold : hold + 1'd1) : 5'd0;
			add <= run; fpend <= 0;
		end
	end
	px <= sat(ax); py <= sat(ay);
	if (line) begin
		gap <= gap == GAP - 1 ? 6'd0 : gap + 1'd1;
		if (gap == 0) begin
			if (ax >= 4 || ax <= -4) begin ball_x <= 1; ball_l <= ax[12]; px <= sat(ax[12] ? ax + 13'sd4 : ax - 13'sd4); end
			if (ay >= 4 || ay <= -4) begin ball_y <= 1; ball_d <= ay[12]; py <= sat(ay[12] ? ay + 13'sd4 : ay - 13'sd4); end
		end
	end
	if (reset) begin px <= 0; py <= 0; fpend <= 0; mpend <= 0; hold <= 0; gap <= 0; end
end

endmodule
