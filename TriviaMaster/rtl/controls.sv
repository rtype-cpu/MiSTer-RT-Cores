//============================================================================
//  Trivia Master: pads to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,         // 48 MHz
	input             reset,
	input             hold,        // game stands still

	input             table_top,   // table where players 2 and 4 sit on the other side: they use the second pad
	input             turned,      // table: the picture stands on its head, so the sides change

	// right, left, down, up, buttons 1-4, coin 1, coin 2, service, pause
	input      [11:0] joy1, joy2,
	input             service_on,  // service switch in the menu

	output reg  [7:0] in0,         // buttons and service switch, active low
	output reg  [7:0] in1,         // buttons of the other side of a table
	output reg        restart = 0, // the program looks at the service switch only when it starts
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

// Up to four players take turns with the same four buttons, so at an upright
// cabinet every pad works.
wire        serv = service ^ service_on;
wire  [3:0] b1 = {joy1[4], joy1[5], joy1[6], joy1[7]}, b2 = {joy2[4], joy2[5], joy2[6], joy2[7]};
reg         serv_d = 0;
reg  [15:0] rt = 0;
always @(posedge clk) begin
	in0 <= {~(!table_top ? b1 | b2 : turned ? b2 : b1), {4{~serv}}};
	in1 <= {~(turned ? b1 : b2), 4'b1111};
	serv_d <= serv;
	if (serv != serv_d) rt <= '1; else if (rt != 0) rt <= rt - 1'd1;
	restart <= rt != 0;
end
assign pause = any[11];

endmodule

// One coin for each press, however long. The board looks at the
// switch once a picture; coins come 0.17 s apart.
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
