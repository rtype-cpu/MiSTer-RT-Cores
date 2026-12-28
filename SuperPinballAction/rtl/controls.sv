//============================================================================
//  Turns MiSTer controls into the input ports
//
//  One set of buttons for all four players, who take turns: left and right
//  flippers, left and right "shot & shake" (it launches the ball and later
//  shakes the table) and a start button that is pressed once per player. Every
//  controller works. The board has two coin switches and a service switch, no
//  tilt switch. The coin lockout wires are never used by the program.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             tick,        // once per picture
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in0,         // 90001, 0 = pressed
	output      [7:0] in1,         // 90011, 0 = pressed
	output      [7:0] in_sys,      // 90021, coins 1 = pressed, others 0
	output            pause
);

// 4 left flippers, 5 right flippers, 6 shot & shake left, 7 shot & shake right,
// 8 start, 9 coin 1, 10 coin 2, 11 service, 12 pause
wire [15:0] j = joy_0 | joy_1;

assign in0 = ~{2'b00, j[6], j[4], 4'b0000};
assign in1 = ~{2'b00, j[5], j[7], 4'b0000};
assign pause = j[12];

// The game takes a coin when the switch opens again after 2 to 31 pictures and
// drops longer ones. However long a coin button is held, it gets 5 pictures.
reg [2:0] c1 = 0, c2 = 0;
reg       d1 = 0, d2 = 0;
always @(posedge clk) begin
	if (tick) begin
		if (c1 != 0) c1 <= c1 - 1'd1;
		if (c2 != 0) c2 <= c2 - 1'd1;
	end
	d1 <= j[9]; d2 <= j[10];
	if (j[9]  & ~d1 & (c1 == 0)) c1 <= 3'd7;
	if (j[10] & ~d2 & (c2 == 0)) c2 <= 3'd7;
end
assign in_sys = {4'b1111, ~j[11], ~j[8], c2 > 1, c1 > 1};

endmodule
