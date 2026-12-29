//============================================================================
//  Turns MiSTer controls into the input ports (0 = pressed)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             tick,        // once per picture
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_p1,       // f00010
	output      [7:0] in_p2,       // f00012
	output      [7:0] in_sys,      // f00014
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 start 1, 6 start 2, 7 coin 1,
// 8 pause, 9 coin 2, 10 service coin, 11 test, 12 tilt
wire [15:0] j = joy_0 | joy_1;

// The three unused lines of each stick are open
assign in_p1 = ~{3'b000, joy_0[4], joy_0[0], joy_0[1], joy_0[2], joy_0[3]};
assign in_p2 = ~{3'b000, joy_1[4], joy_1[0], joy_1[1], joy_1[2], joy_1[3]};
assign pause = j[8];

// However long a coin button is held, the game sees one pulse of 4 pictures
reg [2:0] c1 = 0, c2 = 0, c3 = 0;
reg       d1 = 0, d2 = 0, d3 = 0;
always @(posedge clk) begin
	if (tick) begin
		if (c1 != 0) c1 <= c1 - 1'd1;
		if (c2 != 0) c2 <= c2 - 1'd1;
		if (c3 != 0) c3 <= c3 - 1'd1;
	end
	d1 <= j[7]; d2 <= j[9]; d3 <= j[10];
	if (j[7]  & ~d1 & (c1 == 0)) c1 <= 3'd5;
	if (j[9]  & ~d2 & (c2 == 0)) c2 <= 3'd5;
	if (j[10] & ~d3 & (c3 == 0)) c3 <= 3'd5;
end
assign in_sys = ~{1'b0, c3 > 1, j[12], j[11], c2 > 1, c1 > 1, j[6], j[5]};

endmodule
