//============================================================================
//  A coin or service button as the program sees it: each press lasts at least
//  3 pictures, like a real coin, and one made during a pause waits for its end.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coins
(
	input            clk,
	input            reset,
	input            frame,        // once a picture while the program runs
	input            button,
	output reg       coin = 0
);

reg       old = 0;
reg [2:0] waiting = 0;
reg [1:0] count = 0;               // pictures left of this press or of the gap after it

wire press = button & ~old;
wire start = frame && !coin && count == 0 && waiting != 0;
always @(posedge clk) begin
	old     <= button;
	waiting <= waiting + (press && !(&waiting)) - start;
	if (frame) begin
		if (count != 0) count <= count - 1'd1;
		if (start) begin coin <= 1; count <= 2'd2; end
		else if (coin && count == 0 && (!button || waiting != 0)) begin coin <= 0; count <= 2'd2; end
	end
	if (reset) begin coin <= 0; waiting <= 0; count <= 0; end
end

endmodule
