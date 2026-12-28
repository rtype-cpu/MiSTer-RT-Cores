//============================================================================
//  Progressive Music Trivia: pads to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,         // 48 MHz
	input             reset,
	input             hold,        // game stands still

	// right, left, down, up, buttons 1-4, coin 1, coin 2, service, pause
	input      [11:0] joy1, joy2,
	input             service_on,  // service switch in the menu

	output reg  [7:0] in0,         // player 1 and service switch, active low
	output reg  [7:0] in1,         // player 2 at a table
	output            coin,
	output            pause
);

wire [11:0] any = joy1 | joy2;

// The service switch stays where it is put: every press of the button moves it
reg service = 0, serv_old = 0;
always @(posedge clk) begin
	serv_old <= any[10];
	if (any[10] & ~serv_old) service <= ~service;
	if (reset) begin service <= 0; serv_old <= 1; end
end

// The board has one coin input. Both slots go to it, one after the other.
coin_slots slots(.clk(clk), .reset(reset), .hold(hold), .press(any[9:8]), .coin(coin));

always @(posedge clk) begin
	in0 <= {~joy1[4], ~joy1[5], ~joy1[6], ~joy1[7], 3'b111, ~(service ^ service_on)};
	in1 <= {~joy2[4], ~joy2[5], ~joy2[6], ~joy2[7], 4'b1111};
end
assign pause = any[11];

endmodule

// One coin for each press, however long. The program ignores a second coin for
// five pictures, so coins come at least 0.16 s apart.
module coin_slots
(
	input       clk, reset, hold,
	input [1:0] press,
	output reg  coin = 0
);

`ifdef VERILATOR
localparam [22:0] CLOSED = 23'd600000, ALL = 23'd2000000;   // 12 MHz
`else
localparam [22:0] CLOSED = 23'd2400000, ALL = 23'd8000000;
`endif

reg [22:0] t = 0;
reg  [1:0] old = 0;
reg  [3:0] waiting = 0;
wire [1:0] new_press = press & ~old;
wire       take = !hold && t == 0 && waiting != 0;
always @(posedge clk) begin
	old <= press;
	if (waiting < 13) waiting <= waiting + new_press[0] + new_press[1] - take;
	else              waiting <= waiting - take;
	if (!hold) begin
		if (t != 0)    t <= (t == ALL) ? 23'd0 : t + 1'd1;
		else if (take) t <= 1;
		coin <= t != 0 && t <= CLOSED;
	end
	if (reset) begin t <= 0; waiting <= 0; coin <= 0; old <= 2'b11; end
end

endmodule
