//============================================================================
//  Grand Champion: wheel, pedal and gear lever from MiSTer controls
//
//  The board counts the wheel in 8 bits, up and down without end, and has a pedal
//  that gives 0 to 255 and a gear lever that stays where it is.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             frame,        // one clock per picture
	input             run,          // 0 while the game stands still in a pause
	input             reset,
	input       [9:0] joy,          // right, left, down, up, gas, shift, coin, coin B, service, pause
	input signed [7:0] stick_x,     // left stick
	input signed [7:0] stick_y,     // right stick, up is negative
	input       [8:0] spinner,      // 8 changes with every step, 7:0 signed step
	input       [7:0] paddle,
	input             clear_scores,

	output reg  [7:0] wheel,
	output reg  [7:0] accel,
	output      [7:0] in6,
	output            pause
);

// In a pause wheel and pedal stay where they are: the game goes on as if there had been none.
wire step = frame & run;

// Wheel. Turning right counts down. The speeds are a choice.
reg        spin_old = 0;
reg  [7:0] pad_old = 0;
reg signed [15:0] place = 0;                                  // 8 bits after the point
wire signed [15:0] analog = (stick_x > 8'sd12 || stick_x < -8'sd12) ? stick_x * 8'sd10 : 16'sd0;
always @(posedge clk) begin
	spin_old <= spinner[8];
	pad_old  <= paddle;
	if (!run) ;
	else if (spin_old != spinner[8]) place <= place - {spinner[7:0], 8'd0};
	else if (pad_old != paddle)  place <= place - {paddle - pad_old, 8'd0};
	else if (step)               place <= place - (joy[0] ? 16'sd1024 : 16'sd0) + (joy[1] ? 16'sd1024 : 16'sd0) - analog;
	wheel <= place[15:8];
end

// Pedal: the button goes down in a fifth of a second and up in the same time.
reg  [7:0] foot = 0;
wire [7:0] push = (stick_y < -8'sd12) ? ((stick_y < -8'sd126) ? 8'hFF : {7'd0 - stick_y[6:0], 1'b0}) : 8'd0;
always @(posedge clk) begin
	if (step) begin
		if (joy[4]) foot <= (foot > 8'd235) ? 8'hFF : foot + 8'd20;
		else        foot <= (foot < 8'd20) ? 8'd0 : foot - 8'd20;
	end
	accel <= (push > foot) ? push : foot;
end

// Gear: the button changes it, up is high and down is low.
reg gear = 0, shift_old = 0;
always @(posedge clk) begin
	shift_old <= joy[5];
	if (joy[5] & ~shift_old) gear <= ~gear;
	if (joy[3]) gear <= 1;
	if (joy[2]) gear <= 0;
	if (reset)  gear <= 0;
end

reg [4:0] clear = 0;
always @(posedge clk) if (clear_scores) clear <= 5'd31; else if (step && clear != 0) clear <= clear - 1'd1;

// Coin, Coin B and Service (added, not on the board). The program looks at them once per picture, and not at all while
// the game stands still or while it builds up a new screen. So each press is kept and given to the game as one pulse of
// UP pictures, with DOWN pictures between two of them. A press counts once however short or long it is, and one that
// lies in a pause counts after it. At 9 credits the board refuses the pulse as it would the coin.
localparam UP = 3, DOWN = 2;
wire [2:0] coin;
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : slot
	reg       old = 0;
	reg [3:0] waiting = 0;                                    // presses the game hasn't got yet
	reg [2:0] left = 0;
	wire      press = joy[6 + i] & ~old;
	wire      take  = step && left == 0 && waiting != 0;
	always @(posedge clk) begin
		old <= joy[6 + i];
		if (press & ~take & ~&waiting) waiting <= waiting + 1'd1;
		if (take & ~press)             waiting <= waiting - 1'd1;
		if (take)                      left <= 3'(UP + DOWN);
		else if (step && left != 0)    left <= left - 1'd1;
		if (reset) begin waiting <= 0; left <= 0; end
	end
	assign coin[i] = (left > 3'(DOWN));
end endgenerate

assign pause = joy[9];
assign in6   = {coin[0], coin[1], ~coin[2], 1'b1, 1'b1, gear, ~(clear != 0), 1'b1};

endmodule