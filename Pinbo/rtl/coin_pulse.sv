//============================================================================
//  Coin switches
//
//  A coin makes an NMI, and the program stands still in it until the switch
//  opens again. A switch closed for less than about 35 ms does not count. So
//  every press gives one pulse of 50 ms, however long the button is held.
//  Up to 7 more presses of each slot wait for their turn.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coin_pulse #(parameter MS = 48000, PULSE = 50, GAP = 80)
(
	input            clk,
	input            reset,
	input            pause,
	input      [1:0] press,
	output reg [1:0] coin
);

reg [15:0] div = 0;
reg  [7:0] ms = 0;
reg  [1:0] old = 0;
reg  [2:0] want[0:1];
wire       tick = div == MS - 1;
wire       go = ms == 0 && !pause;
wire [1:0] take = !go ? 2'b00 : want[0] != 0 ? 2'b01 : want[1] != 0 ? 2'b10 : 2'b00;

integer i;
always @(posedge clk) begin
	old <= press;
	for (i = 0; i < 2; i = i + 1)
		case ({press[i] & ~old[i], take[i]})
			2'b10:   if (want[i] != 7) want[i] <= want[i] + 1'd1;
			2'b01:   want[i] <= want[i] - 1'd1;
			default: ;
		endcase
	if (!pause) begin
		div <= tick ? 16'd0 : div + 1'd1;
		if (tick && ms != 0) begin
			ms <= ms - 1'd1;
			if (ms == GAP + 1) coin <= 0;
		end
	end
	if (take != 0) begin coin <= take; ms <= PULSE + GAP; div <= 0; end
	if (reset) begin want[0] <= 0; want[1] <= 0; coin <= 0; ms <= 0; old <= press; end
end

endmodule
