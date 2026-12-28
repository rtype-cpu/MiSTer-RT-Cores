//============================================================================
//  Turns MiSTer controls into the input ports of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input            clk,           // 48 MHz
	input            reset,
	// 0 right, 1 left, 2 down, 3 up, 4 drop left, 5 drop right, 6 start 1, 7 start 2, 8 coin 1, 9 pause, 10 coin 2, 11 service
	input     [11:0] joy_0, joy_1,

	output     [7:0] p1, p2,        // 0 when pressed
	output     [2:0] coins,         // coin 2, coin 1, service
	output           pause
);

assign p1 = ~{joy_0[6], 1'b0, joy_0[5], joy_0[4], joy_0[0], joy_0[1], joy_0[2], joy_0[3]};
assign p2 = ~{joy_0[7] | joy_1[6] | joy_1[7], 1'b0, joy_1[5], joy_1[4], joy_1[0], joy_1[1], joy_1[2], joy_1[3]};
assign pause = joy_0[9] | joy_1[9];

// The board takes a coin for a jam when its switch stays closed for more than
// about nine pictures, so one press is a coin of 87 ms, however long it is.
// Each of the three has its own time.
wire [2:0] coin = {joy_0[10] | joy_1[10], joy_0[8] | joy_1[8], joy_0[11] | joy_1[11]};
generate
	genvar i;
	for (i = 0; i < 3; i = i + 1) begin : slot
		reg [22:0] time_left = 0;   // the coin, and then as long without one
		reg        old = 0;
		always @(posedge clk) begin
			old <= coin[i];
			if (|time_left) time_left <= time_left - 1'd1;
			else if (coin[i] & ~old) time_left <= '1;
			if (reset) time_left <= 0;
		end
		assign coins[i] = ~time_left[22];
	end
endgenerate

endmodule
