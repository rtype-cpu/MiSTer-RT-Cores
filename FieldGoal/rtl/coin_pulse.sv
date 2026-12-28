//============================================================================
//  Coin switch
//
//  A coin closes its switch for a moment, however long the button is held. Every
//  press gives one pulse of 100 ms, then 100 ms without. The program looks at the
//  switch for 14 to 21 ms, and a button can be shorter than that. A press during
//  a pulse or a pause comes after it. A pause stops the pulse, too.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coin_pulse #(parameter CLOCKS = 4026000)     // 100 ms
(
	input  clk,
	input  reset,
	input  pause,
	input  press,
	output coin
);
reg [22:0] cnt = 0;
reg        old = 0;
reg  [1:0] want = 0;                           // presses still to come
wire       go = cnt == 0 && want != 0 && !pause;
wire       hit = press & ~old;
assign coin = cnt > CLOCKS;

always @(posedge clk) begin
	old <= press;
	if (go) cnt <= 2 * CLOCKS;
	else if (cnt != 0 && !pause) cnt <= cnt - 1'd1;
	if (hit & ~go) begin if (want != 3) want <= want + 1'd1; end
	else if (go & ~hit) want <= want - 1'd1;
	if (reset) begin want <= 0; cnt <= 0; old <= press; end
end
endmodule
