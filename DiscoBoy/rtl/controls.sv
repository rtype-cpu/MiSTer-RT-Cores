//============================================================================
//  Turns MiSTer controls into the input ports (0 = pressed)
//
//  Two players at the same time, each with a joystick and two buttons. Start
//  and coin work from both controllers. The board has no service coin, tilt or
//  coin lockout; its test is a DIP switch.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             tick,        // once per picture
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_p1,       // port 02
	output      [7:0] in_p2,       // port 03
	output      [7:0] in_sys,      // port 01
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2, 6 start 1, 7 start 2,
// 8 coin 1, 9 pause, 10 coin 2
wire [15:0] j = joy_0 | joy_1;

function [7:0] stick(input [15:0] k);
	stick = ~{k[3], k[2], k[1], k[0], k[4], k[5], 2'b00};
endfunction

assign in_p1 = stick(joy_0);
assign in_p2 = stick(joy_1);
assign pause = j[9];

// However long a coin button is held, the game sees a pulse of 2 pictures and
// then 2 without. The program looks once per picture. The first coin restarts it
// and it forgets that it has seen the coin: held 5 pictures, it counts twice.
reg [2:0] c1 = 0, c2 = 0;
reg       d1 = 0, d2 = 0, p1 = 0, p2 = 0;
always @(posedge clk) begin
	if (tick) begin
		c1 <= (c1 != 0) ? c1 - 1'd1 : {p1, 2'b00};
		c2 <= (c2 != 0) ? c2 - 1'd1 : {p2, 2'b00};
		if (c1 == 0) p1 <= 0;
		if (c2 == 0) p2 <= 0;
	end
	d1 <= j[8]; d2 <= j[10];
	if (j[8]  & ~d1) p1 <= 1;
	if (j[10] & ~d2) p2 <= 1;
end
assign in_sys = ~{c1 > 2, 1'b0, c2 > 2, 1'b0, j[6], 1'b0, j[7], 1'b0};

endmodule
