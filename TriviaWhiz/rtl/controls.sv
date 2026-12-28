//============================================================================
//  Trivia ? Whiz: pads to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,         // 40 MHz
	input             reset,
	input             poll,        // the program has just read the players' port
	input             books_tap, service_tap,    // from the menu: pressed once

	// right, left, down, up, answers A B C D E, coin 1, coin 2, pause, books, test
	input      [13:0] joy1, joy2,
	input             upright,     // Cabinet switch: everybody uses the same five buttons
	input             lockout,     // coins are refused

	output reg  [7:0] in0,         // player 1, active low
	output reg  [7:0] in1,         // coin 1, coin 2, books, test
	output reg  [7:0] in2,         // player 2
	output reg        pause
);

wire [13:0] any = joy1 | joy2;
wire [13:0] p1  = upright ? any : joy1;
wire [13:0] p2  = joy2;

wire [1:0] coin;
coin_slot slot1(.clk(clk), .reset(reset), .poll(poll), .press(any[9]),  .lockout(lockout), .coin(coin[0]));
coin_slot slot2(.clk(clk), .reset(reset), .poll(poll), .press(any[10]), .lockout(lockout), .coin(coin[1]));

wire books, service;
coin_slot tap1(.clk(clk), .reset(reset), .poll(poll), .press(books_tap),   .lockout(1'b0), .coin(books));
coin_slot tap2(.clk(clk), .reset(reset), .poll(poll), .press(service_tap), .lockout(1'b0), .coin(service));

always @(posedge clk) begin
	in0   <= {3'b011, ~p1[8:4]};   // bit 7 is low in MAME; the program does not look at it
	in1   <= {4'b1111, ~any[13] & ~service, ~any[12] & ~books, ~coin};
	in2   <= {3'b111, ~p2[8:4]};
	pause <= any[11];
end

endmodule

// One coin for each press, however short or long. The program does not look at its inputs for up to 0.7 s while it
// changes a page (3.6 s in a game) and needs two equal samples out of three, so a coin stays closed until it has been
// read 4 times, then open for 4 more. On the board a coin that falls through in such a moment is lost.
// Up to 7 more presses wait for their turn. While the lockout coil refuses coins they are lost, as the coins would be.
module coin_slot
(
	input      clk, reset, poll,
	input      press, lockout,
	output     coin
);

reg [2:0] n = 0;           // 7-4 closed, 3-0 open
reg [2:0] more = 0;
reg       old = 0, busy = 0;
wire      new_press = press & ~old & ~lockout;
wire      go        = ~busy & (more != 0);
always @(posedge clk) begin
	old <= press;
	if (go) begin busy <= ~lockout; n <= 3'd7; end
	else if (busy & poll) begin n <= n - 1'd1; if (n == 0) busy <= 0; end
	if (go & lockout) more <= 0;
	else if (new_press & ~go) begin if (~&more) more <= more + 1'd1; end
	else if (go & ~new_press) more <= more - 1'd1;
	if (reset) begin n <= 0; more <= 0; busy <= 0; old <= 1; end
end
assign coin = busy & n[2];

endmodule
