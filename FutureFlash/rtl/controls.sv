// Player controls: digital sticks, analog sticks and mouse/trackball turned into
// trackball movement, buttons turned into the board's active-low switches.
module controls
(
	input             clk,
	input             reset,
	input             halt,          // paused: movement is ignored
	input             frame,         // one pulse per picture

	input      [31:0] joy0, joy1,
	input      [15:0] ana0, ana1,    // [15:8] Y, [7:0] X, signed
	input      [24:0] mouse,
	input       [1:0] stick_speed,   // 0 normal, 1 slow, 2 fast, 3 fastest
	input       [1:0] ball_speed,    // 0 = 1x, 1 = 1/2, 2 = 2x, 3 = 4x
	input             cocktail,
	input             test,

	output            add0, add1,
	output reg signed [9:0] dx0, dy0, dx1, dy1,
	output      [7:0] sw
);

// Upright cabinets have one ball and one fire button for both players, so the
// second pad works them too. In a cocktail cabinet each player has a set.
wire up = ~cocktail;
wire [3:0] d0 = joy0[3:0] | (up ? joy1[3:0] : 4'd0);
wire [3:0] d1 = joy1[3:0];
wire fire0 = joy0[4] | (up & joy1[4]) | (|mouse[2:0]);
wire fire1 = joy1[4] | (|mouse[2:0]);
wire start1 = joy0[5];
wire start2 = joy0[6] | joy1[5] | joy1[6];
wire coin1  = joy0[7];
wire coin2  = joy0[8] | joy1[7] | joy1[8];
wire serv   = joy0[9] | joy1[9];
assign sw = ~{serv, coin1, test, coin2, start2, start1, fire1, fire0};

// digital stick: starts slowly for aiming, then speeds up
function [3:0] top(input [1:0] s);
	case (s) 0: top = 6; 1: top = 3; 2: top = 9; 3: top = 13; endcase
endfunction
reg [4:0] hold0, hold1;
wire [3:0] v0 = (hold0 < 6) ? 4'd2 : (hold0 < 12 && top(stick_speed) > 4) ? 4'd4 : top(stick_speed);
wire [3:0] v1 = (hold1 < 6) ? 4'd2 : (hold1 < 12 && top(stick_speed) > 4) ? 4'd4 : top(stick_speed);

function signed [9:0] dig(input pos, input neg, input [3:0] v);
	dig = (pos & ~neg) ? {6'd0, v} : (neg & ~pos) ? -{6'd0, v} : 10'd0;
endfunction
function signed [9:0] ana(input signed [7:0] a);
	reg [7:0] m;
	begin
		m = a[7] ? -a : a;
		m = (m < 16) ? 8'd0 : {4'd0, m[7:4]};
		ana = a[7] ? -{2'd0, m} : {2'd0, m};
	end
endfunction

wire signed [9:0] mxr = {mouse[4], mouse[4], mouse[15:8]};
wire signed [9:0] myr = {mouse[5], mouse[5], mouse[23:16]};
function signed [9:0] scale(input signed [9:0] a, input [1:0] s);
	case (s)
		0: scale = a;
		1: scale = (a == 10'sd1 || a == -10'sd1) ? a : a / 10'sd2;
		2: scale = a <<< 1;
		3: scale = (a > 10'sd120) ? 10'sd480 : (a < -10'sd120) ? -10'sd480 : a <<< 2;
	endcase
endfunction

reg [2:0] st;
reg       mt, fpend, mpend;
assign add0 = st[0];
assign add1 = st[0];
always @(posedge clk) begin
	st <= 0;
	mt <= mouse[24];
	if (frame & ~halt) fpend <= 1;
	if ((mt ^ mouse[24]) & ~halt) mpend <= 1;
	if (!st[0]) begin
		if (mpend) begin
			dx0 <= scale(mxr, ball_speed); dy0 <= -scale(myr, ball_speed);
			dx1 <= scale(mxr, ball_speed); dy1 <= -scale(myr, ball_speed);
			st[0] <= 1; mpend <= 0;
		end
		else if (fpend) begin
			dx0 <= dig(d0[0], d0[1], v0) + ana(ana0[7:0])  + (up ? ana(ana1[7:0])  : 10'sd0);
			dy0 <= dig(d0[2], d0[3], v0) + ana(ana0[15:8]) + (up ? ana(ana1[15:8]) : 10'sd0);
			dx1 <= dig(d1[0], d1[1], v1) + ana(ana1[7:0]);
			dy1 <= dig(d1[2], d1[3], v1) + ana(ana1[15:8]);
			hold0 <= |d0 ? (&hold0 ? hold0 : hold0 + 1'd1) : 5'd0;
			hold1 <= |d1 ? (&hold1 ? hold1 : hold1 + 1'd1) : 5'd0;
			st[0] <= 1; fpend <= 0;
		end
	end
	if (reset) begin st <= 0; fpend <= 0; mpend <= 0; hold0 <= 0; hold1 <= 0; end
end

endmodule
