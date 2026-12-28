//============================================================================
//  Control sticks, switches of the front panel and coin switches
//
//  Joystick: 0 right, 1 left, 2 down, 3 up, 4 torpedo, 5 thrust, 6 hyperspace,
//  7 one player, 8 two players, 9 coin 10c, 10 coin 25c, 11 pause,
//  12 gravity, 13 sun, 14 speed
//============================================================================
module controls #(parameter MS = 39583)        // clocks per millisecond
(
	input             clk,
	input             reset,
	input      [14:0] joy1, joy2,
	input       [4:0] dip,         // gravity, sun, speed, one player, free play
	input             updown,      // added: stick up is thrust, down is hyperspace
	input             both,        // added: a coin counts for both players
	output reg [15:0] sr, coin
);

// Short presses are held for 100 ms. The program looks at the coin switches at
// least that often and counts a press once, however long it lasts.
reg  [15:0] div;
wire        ms = div == MS - 1;
reg   [6:0] t[0:5];
wire  [5:0] press = {joy1[8] | joy2[8], joy1[7] | joy2[7], joy2[10:9], joy1[10:9]};
reg   [5:0] held;
integer i;
always @(posedge clk) begin
	div <= ms ? 16'd0 : div + 1'd1;
	for (i = 0; i < 6; i = i + 1) begin
		if (press[i]) t[i] <= 7'd100;
		else if (ms && t[i] != 0) t[i] <= t[i] - 1'd1;
		held[i] <= press[i] || t[i] != 0;
		if (reset) t[i] <= 0;
	end
end

// The four switches: set in the menu, turned by a button
reg   [3:0] sw;
reg   [4:0] dip_old;
reg   [2:0] b_old;
wire  [2:0] b = joy1[14:12] | joy2[14:12];
always @(posedge clk) begin
	dip_old <= dip; b_old <= b;
	if (b[0] & ~b_old[0]) sw[0] <= ~sw[0];
	if (b[1] & ~b_old[1]) sw[1] <= ~sw[1];
	if (b[2] & ~b_old[2]) sw[2] <= ~sw[2];
	if (press[4]) sw[3] <= 1;
	if (press[5]) sw[3] <= 0;
	if (dip != dip_old || reset) sw <= dip[3:0];
end

function [5:0] stick(input [14:0] j, input ud);
	stick = {j[4], j[6] | (ud & j[2]), j[5] | (ud & j[3]), 1'b0, j[1] & ~j[0], j[0] & ~j[1]};
endfunction

wire [1:0] c1 = both ? held[1:0] | held[3:2] : held[1:0];
wire [1:0] c2 = both ? held[1:0] | held[3:2] : held[3:2];
always @(posedge clk) begin
	// Bit 2 is in the program's "a stick has moved" mask and has no other use,
	// so the player buttons start the game with it
	sr   <= {sw[0], sw[1], stick(joy1, updown), sw[2], sw[3], stick(joy2, updown)} | {13'd0, |held[5:4], 2'b00};
	coin <= {6'd0, c2[0], c2[1], 5'd0, dip[4], c1[0], c1[1]};
end

endmodule
