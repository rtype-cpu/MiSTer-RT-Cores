//============================================================================
//  Coin switches
//
//  A coin closes its switch for a moment, however long a button is held. The
//  program takes pulses of 42 ms to 0.9 s and wants a pause between two; every
//  press gives one of 100 ms, then 100 ms nothing. Up to 15 presses wait.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coin_pulse #(parameter MS = 48384)   // clocks per millisecond
(
	input      clk,
	input      reset,
	input      pause,
	input      press,
	output reg coin
);
reg [15:0] div = 0;
reg  [6:0] ms = 0;
reg  [3:0] want = 0;
reg        old = 0;
wire       tick = (div == MS - 1) && !pause;
wire       add  = press & ~old & ~&want;
wire       take = tick && ms == 0 && !coin && want != 0;

always @(posedge clk) begin
	old  <= press;
	want <= want + {3'd0, add} - {3'd0, take};
	if (!pause) div <= tick ? 16'd0 : div + 1'd1;
	if (tick) begin
		if (ms != 0) ms <= ms - 1'd1;
		else if (coin) begin coin <= 0; ms <= 7'd99; end
		else if (take) begin coin <= 1; ms <= 7'd99; end
	end
	if (reset) begin want <= 0; coin <= 0; ms <= 0; old <= press; end
end
endmodule
