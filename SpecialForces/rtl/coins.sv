//============================================================================
//  Coin switches: one credit for each press, however short
//
//  Added, not on the board. The program looks at the coin switch once for each
//  round of its main loop. Now and then a round takes two or three pictures,
//  and when the demo changes the program does not look for more than half a
//  second. A press that falls in between is lost on the board. A real coin
//  switch has the same trouble, but nobody wants to press Coin twice.
//
//  Each press is counted here. The line to the program is closed until it has
//  been read twice and then open until it has been read twice again, for each
//  press in turn. A switch counts again after it was open for 10 ms, so that a
//  bouncing contact is one press. Presses during a pause wait for its end.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coins
(
	input            clk,       // 49.152 MHz
	input            reset,
	input      [2:0] sw,        // coin 1, coin 2, service
	input            seen,      // the program has just read the line
	output reg       line = 0
);

reg [18:0] open[3];             // how long the switch has been open, all ones: 10.7 ms
reg  [2:0] press;
reg  [3:0] waiting = 0;
reg        reads = 0;
wire       take = seen & reads & ~line & |waiting;

integer i;
initial for (i = 0; i < 3; i = i + 1) open[i] = 0;

always @(posedge clk) begin
	for (i = 0; i < 3; i = i + 1) begin
		press[i] <= sw[i] & (&open[i]);
		if (sw[i]) open[i] <= 0; else if (~&open[i]) open[i] <= open[i] + 1'd1;
	end
end

wire [4:0] total = {1'b0, waiting} + press[0] + press[1] + press[2] - {4'd0, take};

always @(posedge clk) begin
	waiting <= total[4] ? 4'd15 : total[3:0];
	if (seen) begin
		// open and read twice: "reads" stays 1 until the next press
		if (line) begin reads <= ~reads; if (reads) line <= 0; end
		else if (take) begin line <= 1; reads <= 0; end
		else reads <= 1;
	end
	if (reset) begin waiting <= 0; reads <= 0; line <= 0; end
end

endmodule
