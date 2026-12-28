//============================================================================
//  Merlin's Money Maze: MiSTer controls to the inputs of the machine
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             tick,         // once for each picture in which the machine runs
	input      [15:0] joy_0, joy_1,
	input       [3:0] coin_open,    // the machine lets coins of 10p, 20p, 50p, 100p in
	output      [3:0] coin,         // 100p, 50p, 20p, 10p
	output      [3:0] stick,        // up, down, left, right
	output            start, service, pause
);

// 0 right, 1 left, 2 down, 3 up, 4 start, 5 10p, 6 20p, 7 50p, 8 100p, 9 service, 10 pause
reg [15:0] j = 0;
always @(posedge clk) j <= joy_0 | joy_1;

assign stick   = j[3:0];
assign start   = j[4];
assign service = j[9];
assign pause   = j[10];

// The program shuts the coin slots from 5 pounds of credit on. A coin that comes to a
// shut slot falls through to the tray and never reaches the switch; one that
// was already in passes it. The program counts a coin when its switch opens
// again, however long it was closed.
// It looks at the switches once for each picture: a very short press is made to
// last for three looks.
reg [3:0] old = 4'hF, in = 0;
reg [1:0] left[0:3];
integer i;
initial for (i = 0; i < 4; i = i + 1) left[i] = 0;
always @(posedge clk) begin
	old <= j[8:5];
	for (i = 0; i < 4; i = i + 1)
		if (j[5 + i] && !old[i] && coin_open[i]) begin in[i] <= 1; left[i] <= 2'd3; end
		else if (tick && left[i] != 0) left[i] <= left[i] - 1'd1;
		else if (!j[5 + i] && left[i] == 0) in[i] <= 0;
	if (reset) in <= 0;
end
assign coin = in;

endmodule
