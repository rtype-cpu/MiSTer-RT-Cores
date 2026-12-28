//============================================================================
//  A coin button turned into what a coin does to the switch of the board. The
//  program looks at the switches thirty times a second and wants to see the
//  same state twice, so a short press could be missed, and nobody looks while
//  the game is paused. Every press gives one pulse of 0.1 s or longer with a
//  rest of 0.1 s or longer after it, both in the time of the running board;
//  presses that come too early wait (up to 15).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coin_pulse #(parameter LINES = 1600)
(
	input      clk,
	input      reset,
	input      line,        // one clock for each line, only while the board runs
	input      btn,
	output reg out
);

reg        old;
reg  [3:0] wait_n;
reg [10:0] cnt;
wire       idle  = cnt == 0;
wire       start = line & idle & ~out & wait_n != 0;
wire       press = btn & ~old;
always @(posedge clk) begin
	old <= btn;
	if (press & ~start) begin if (~&wait_n) wait_n <= wait_n + 1'd1; end
	else if (start & ~press) wait_n <= wait_n - 1'd1;
	if (line) begin
		if (~idle) cnt <= cnt - 1'd1;
		else if (start) begin out <= 1; cnt <= LINES[10:0]; end
		else if (out & (~btn | wait_n != 0)) begin out <= 0; cnt <= LINES[10:0]; end
	end
	if (reset) begin out <= 0; cnt <= 0; wait_n <= 0; old <= btn; end
end

endmodule
