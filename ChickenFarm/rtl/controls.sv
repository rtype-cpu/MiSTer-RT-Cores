//============================================================================
//  Turns MiSTer controls and switches into the two input ports
//
//  The game is for one player with three buttons. All controllers do the same.
//  The coin input gives one pulse of 0.1 s for each press, however long.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,          // 45.1584 MHz
	input             reset,
	input             stopped,      // pause: a pulse waits for its end
	input      [31:0] joy,          // all controllers together
	input      [15:0] dsw,          // bits 4-7: switch U7, bits 8-15: switch SW3
	output     [15:0] in0, in1,
	output            notch,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 eat, 5 trash, 6 farm, 7 coin, 8 pause, 9 service, 10 test, 11 ticket notch
wire eat   = joy[4] | joy[1];
wire trash = joy[5] | joy[2] | joy[3];
wire farm  = joy[6] | joy[0];

wire coin, service, test;
pulse p_coin    (.clk(clk), .reset(reset), .stopped(stopped), .in(joy[7]), .out(coin));
pulse p_service (.clk(clk), .reset(reset), .stopped(stopped), .in(joy[9]), .out(service));
pulse p_test    (.clk(clk), .reset(reset), .stopped(stopped), .in(joy[10]), .out(test));

// low when pressed, except the test switch
assign in0   = {dsw[15:4], 1'b1, ~coin, test, ~service};
assign in1   = {10'h3FF, ~trash, ~eat, ~farm, 3'b111};
assign notch = joy[11];
assign pause = joy[8];

endmodule

module pulse
(
	input      clk, reset, stopped, in,
	output reg out
);
reg [22:0] cnt = 0;
reg        old = 0;
always @(posedge clk) begin
	old <= in;
	if (cnt != 0) cnt <= stopped ? cnt : cnt - 1'd1;
	else begin
		out <= 0;
		if (in & ~old) begin out <= 1; cnt <= 23'd4515840; end
	end
	if (reset) begin out <= 0; cnt <= 0; end
end
endmodule
