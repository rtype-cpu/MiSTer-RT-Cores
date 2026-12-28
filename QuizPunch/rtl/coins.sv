//============================================================================
//  Quiz Punch: coin input
//
//  The program looks at the coin in its interrupt. It needs to see it twice
//  one after the other, and then to see it gone. It looks only once in a
//  picture, not at all while it starts, draws a screen (Quiz Punch 2 leaves
//  out many interrupts then) or stands in a pause, and a short press would be
//  lost. So every press is kept here and given to the board until the program
//  has looked three times, the next one after it has looked twice more.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coins
(
	input      clk,
	input      reset,
	input      looked,              // one clock each time the program has looked
	input      button,              // 1 = pressed
	output reg coin = 0             // 1 = coin
);

reg       old = 1;
reg [4:0] kept = 0;                 // presses not given yet
reg [1:0] left = 0;                 // looks that the present state lasts at least
wire      press = button & ~old;
wire      next  = ~coin & left == 0 & kept != 0;
always @(posedge clk) begin
	old  <= button;
	kept <= kept + {4'd0, press & ~&kept} - {4'd0, next};
	if (left != 0) left <= left - {1'd0, looked};
	else if (next) begin coin <= 1; left <= 2'd3; end
	else if (coin & (~button | kept != 0)) begin coin <= 0; left <= 2'd2; end
	if (reset) begin coin <= 0; kept <= 0; left <= 0; old <= 1; end
end
endmodule
