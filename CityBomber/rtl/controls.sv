//============================================================================
//  Turns MiSTer controls into the input ports, the wheel and the pedal
//
//  The board has a stick with three buttons for each player and a wheel and a
//  pedal for both (switch 3-4 chooses). Coin and start of either controller
//  work. The board has no coin lockout.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             tick,        // once per picture
	input             hold,        // the game is paused
	input      [15:0] joy_0, joy_1,
	input      [15:0] stick_l,     // analog, y in the upper byte, signed, up is negative
	input      [15:0] stick_r,
	input       [7:0] paddle,
	input       [8:0] spin,        // [8] changes with each new value in [7:0]
	input       [1:0] speed,       // spinner: 2 / 4 / 8 / 1 steps a count
	input             reverse,     // wheel the other way round

	input       [2:0] sw3,         // switches 3-3, 3-2, 3-1 as read
	input             sw4,

	output      [7:0] in0, in1, in2,   // 0 = pressed
	output reg  [7:0] wheel = 8'h80,   // low = left
	output reg  [7:0] pedal = 0,
	output            pause
);

// 0-3 right left down up, 4-6 buttons, 7 start 1, 8 start 2, 9 coin 1, 10 coin 2, 11 service, 12 gas, 13 pause
wire [15:0] j = joy_0 | joy_1;
assign pause = j[13];

// However long a coin button is held, the game gets one pulse of 5 to 6 pictures. The
// pulse waits while the game is paused, so a coin before or in a pause is not lost.
reg  [2:0] c1 = 0, c2 = 0, c3 = 0;
reg  [2:0] was = 0;
always @(posedge clk) begin
	if (tick & ~hold) begin
		if (c1 != 0) c1 <= c1 - 1'd1;
		if (c2 != 0) c2 <= c2 - 1'd1;
		if (c3 != 0) c3 <= c3 - 1'd1;
	end
	was <= j[11:9];
	if (j[9] & ~was[0] & (c1 == 0)) c1 <= 3'd7;
	if (j[10] & ~was[1] & (c2 == 0)) c2 <= 3'd7;
	if (j[11] & ~was[2] & (c3 == 0)) c3 <= 3'd7;
end
assign in0 = {sw3, ~j[8], ~j[7], ~(c3 > 1), ~(c2 > 1), ~(c1 > 1)};
assign in1 = {sw4, ~joy_0[6:4], ~joy_0[2], ~joy_0[3], ~joy_0[0], ~joy_0[1]};
assign in2 = {1'b1, ~joy_1[6:4], ~joy_1[2], ~joy_1[3], ~joy_1[0], ~joy_1[1]};

////////////////////   WHEEL   ////////////////////

// The last device that moved counts. A pad turns the wheel by 6 a picture and
// lets it go back to the middle; a spinner leaves it where it is.
reg signed [9:0] pos = 0;                        // right is positive, -128 to 127
reg        t0 = 0, by_stick = 0, by_pad = 0;
reg  [7:0] pdl = 0;
wire signed [7:0] sx = stick_l[7:0];
wire signed [8:0] sd = $signed({spin[7], spin[7:0]});
reg signed [11:0] add;
always @* case (speed)
	2'd0: add = 12'(sd <<< 1);
	2'd1: add = 12'(sd <<< 2);
	2'd2: add = 12'(sd <<< 3);
	2'd3: add = 12'(sd);
endcase
function signed [9:0] lim(input signed [12:0] p);
	lim = (p > 127) ? 10'sd127 : (p < -128) ? -10'sd128 : p[9:0];
endfunction
wire right = j[0], left = j[1];
always @(posedge clk) begin
	if (spin[8] != t0) begin t0 <= spin[8]; pos <= lim(13'(pos) + 13'(add)); by_stick <= 0; by_pad <= 0; end
	else if (paddle != pdl) begin pdl <= paddle; pos <= $signed({2'b00, paddle}) - 10'sd128; by_stick <= 0; by_pad <= 0; end
	else if (tick) begin
		if (sx > 8'sd6 || sx < -8'sd6) begin pos <= 10'(sx); by_stick <= 1; by_pad <= 0; end
		else if (by_stick) begin pos <= 0; by_stick <= 0; end
		else if (right ^ left) begin pos <= lim(13'(pos) + (right ? 13'sd6 : -13'sd6)); by_pad <= 1; end
		else if (by_pad) begin
			if (pos > 12) pos <= pos - 10'sd12; else if (pos < -12) pos <= pos + 10'sd12;
			else begin pos <= 0; by_pad <= 0; end
		end
	end
	wheel <= reverse ? 8'(10'sd127 - pos) : 8'(pos + 10'sd128);
end

////////////////////   PEDAL   ////////////////////

// Gas button or up: 8 a picture. Either analog stick pushed up works directly.
wire signed [7:0] ly = stick_l[15:8], ry = stick_r[15:8];
function [7:0] up(input signed [7:0] y);
	up = (y > -8'sd10) ? 8'd0 : (y < -8'sd126) ? 8'd255 : {7'(-y), 1'b1};
endfunction
wire [7:0] ul = up(ly), ur = up(ry), ua = (ul > ur) ? ul : ur;
reg  [7:0] ramp = 0;
always @(posedge clk) begin
	if (tick) ramp <= (j[12] | j[3]) ? ((ramp > 8'd247) ? 8'd255 : ramp + 8'd8) : ((ramp < 8'd16) ? 8'd0 : ramp - 8'd16);
	pedal <= (ua > ramp) ? ua : ramp;
end

endmodule
