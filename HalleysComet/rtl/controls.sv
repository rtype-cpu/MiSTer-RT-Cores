//============================================================================
//  Turns MiSTer controls into the input ports of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input            clk,           // 39.936 MHz
	// 0 right, 1 left, 2 down, 3 up, 4 fire, 5 hyperspace, 6 start 1, 7 start 2, 8 coin, 9 pause,
	// 10 coin 2, 11 service (a free credit), 12 tilt
	input     [12:0] joy_0, joy_1,
	input            cocktail,      // the second player has controls of their own

	output     [7:0] in0, in1, in2,
	output           pause
);

wire [12:0] joy = joy_0 | joy_1;
wire [12:0] p1  = cocktail ? joy_0 : joy;

// The program gives a free credit about every 12 pictures while the service switch is
// closed. One press closes it for 10 pictures, that is one credit.
reg [22:0] service_time = 0;
reg        service_was = 0;
wire       service = (service_time != 0);
always @(posedge clk) begin
	service_was <= joy[11];
	if (service) service_time <= service_time - 1'd1;
	else if (joy[11] && !service_was) service_time <= 23'd6_700_000;
end

// coins are 1 when a coin falls, everything else is 0 when pressed
assign in0 = {joy[8], joy[10], ~service, ~joy[12], ~joy[7], ~joy[6], 2'b00};
assign in1 = ~{p1[4],    p1[5],    2'b00, p1[3],    p1[2],    p1[0],    p1[1]};
assign in2 = ~{joy_1[4], joy_1[5], 2'b00, joy_1[3], joy_1[2], joy_1[0], joy_1[1]};
assign pause = joy[9];

endmodule
