//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The game was built for a steering wheel and a gas pedal, both on uPD4701
//  counters, and can also be set to a joystick with two switches. With the
//  wheel set, a spinner, a mouse or the analog stick turns it, and left and
//  right do as well. With the pedal set, the analog stick (up) is the pedal,
//  and up and down move it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             tick,        // once per picture
	input             wheel,       // the switches: wheel and pedal in use
	input             pedal,

	input      [15:0] joy_0, joy_1,
	input      [15:0] ana_0,       // analog stick, Y and X
	input       [8:0] spin_0,      // spinner: turn, and a bit that changes with each
	input      [24:0] mouse,

	input       [1:0] coin_block,
	input       [3:0] clr,         // counters to 0: Y1 X1 Y0 X0

	output     [15:0] in_p,        // 30C000, 0 = pressed
	output      [6:0] in_sys,      // 30C002, 0 = pressed
	output     [11:0] tx0, ty0, tx1, ty1,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 fire, 5 bomb, 6 start 1, 7 start 2, 8 coin 1,
// 9 coin 2, 10 service, 11 pause. The start button of the second controller is start 2.
wire [15:0] j = joy_0 | joy_1;
assign in_p  = ~{2'b00, joy_1[5], joy_1[4], joy_1[0], joy_1[1], joy_1[2], joy_1[3],
                 2'b00, joy_0[5], joy_0[4], joy_0[0], joy_0[1], joy_0[2], joy_0[3]};
assign pause = j[11];

// However long a coin button is held, the game gets 5 pictures.
reg [2:0] c1 = 0, c2 = 0;
reg       d1 = 0, d2 = 0;
always @(posedge clk) begin
	if (tick) begin
		if (c1 != 0) c1 <= c1 - 1'd1;
		if (c2 != 0) c2 <= c2 - 1'd1;
	end
	d1 <= j[8]; d2 <= j[9];
	if (j[8] & ~d1 & (c1 == 0) & ~coin_block[0]) c1 <= 3'd7;
	if (j[9] & ~d2 & (c2 == 0) & ~coin_block[1]) c2 <= 3'd7;
end
assign in_sys = {~j[10], ~(c2 > 1), ~(c1 > 1), ~(joy_0[7] | joy_1[7] | joy_1[6]), ~joy_0[6], 2'b11};

////////////////////   WHEEL AND PEDAL   ////////////////////

// The game takes 1/16 of the wheel's count, 44 to each side from the middle, and
// 1/32 of the pedal's, 0 to 10.
reg         [11:0] w = 0, g = 0;
reg signed   [7:0] sx_old = 0;
reg                spin_old = 0, mouse_old = 0;
wire signed  [7:0] stick_x = (&ana_0[7:4] | ~|ana_0[7:4]) ? 8'sd0 : ana_0[7:0];
wire signed  [8:0] turn    = 9'(stick_x) - 9'(sx_old);
wire         [7:0] up      = ana_0[15] ? ~ana_0[15:8] : 8'd0;           // 0-127
wire         [9:0] gas     = ({2'd0, up} * 10'd3);
reg                was_gas = 0;
// Stops just past the most the game uses. Else the counter would turn over to the other side.
reg signed  [12:0] step, w_new;
always @* begin
	if (spin_old != spin_0[8])       step = {{2{spin_0[7]}}, spin_0[7:0], 3'd0};
	else if (mouse_old != mouse[24]) step = 13'($signed({mouse[4], mouse[15:8]}) * 13'sd3);
	else                             step = 13'(turn * 13'sd6) + (j[0] ? 13'sd32 : 13'sd0) - (j[1] ? 13'sd32 : 13'sd0);
	w_new = $signed({w[11], w}) + step;
end
always @(posedge clk) begin
	spin_old <= spin_0[8]; mouse_old <= mouse[24];
	if (wheel) begin
		if (spin_old != spin_0[8] || mouse_old != mouse[24] || tick) w <= (w_new > 13'sd768) ? 12'd768 : (w_new < -13'sd768) ? -12'd768 : w_new[11:0];
		if (tick && spin_old == spin_0[8] && mouse_old == mouse[24]) sx_old <= stick_x;
	end
	if (pedal & tick) begin
		was_gas <= (up > 8'd15);
		if (up > 8'd15)             g <= {2'd0, gas};
		else if (was_gas)           g <= 0;
		else if (j[3] & (g < 340))  g <= g + 12'd8;
		else if (j[2])              g <= (g < 12) ? 12'd0 : g - 12'd12;
	end
	if (clr[1]) w <= 0;
	if (clr[2]) g <= 0;
end
assign tx0 = 0;
assign ty0 = w;
assign tx1 = g;
assign ty1 = 0;

endmodule
