//============================================================================
//  Coin switches
//
//  A coin closes its switch for a moment, however long a button is held. Every
//  press gives one pulse of about 60 ms. The program is busy with a coin for up
//  to half a second and takes no other one in that time, so a coin of the
//  other slot waits.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coin_pulse #(parameter MS = 40000)   // clocks per millisecond
(
	input        clk,
	input        reset,
	input        pause,
	input  [1:0] press,
	output [1:0] coin
);
reg [15:0] div = 0;
reg  [9:0] ms = 0;
reg  [1:0] old = 0, want = 0, now = 0;
wire       tick = (div == MS - 1);
assign coin = (ms >= 10'd640) ? now : 2'b00;

always @(posedge clk) begin
	old  <= press;
	want <= want | (press & ~old);
	if (!pause) begin
		div <= tick ? 16'd0 : div + 1'd1;
		if (tick && ms != 0) ms <= ms - 1'd1;
	end
	if (ms == 0 && !pause) begin
		if      (want[0]) begin now <= 2'b01; want[0] <= press[0] & ~old[0]; ms <= 10'd700; div <= 0; end
		else if (want[1]) begin now <= 2'b10; want[1] <= press[1] & ~old[1]; ms <= 10'd700; div <= 0; end
	end
	if (reset) begin want <= 0; now <= 0; ms <= 0; old <= press; end
end
endmodule
