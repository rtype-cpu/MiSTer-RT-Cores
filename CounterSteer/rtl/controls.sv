//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The handlebar has four contacts for each side and the throttle has four, one
//  after the other closes. A pad moves through the steps in a short time, an
//  analog stick or trigger picks them directly.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter TICK = 19)   // 2^TICK clocks for a step
(
	input             clk,           // 48 MHz
	input             reset,
	input             freeze,        // stands still in a pause
	input             direct,        // pad: the handlebar goes to the end at once
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	input       [7:0] stick_x,       // signed, right is positive
	input       [7:0] stick_y,       // signed, up is negative
	output      [7:0] in_steer,      // all active low
	output      [7:0] in_p1,
	output      [2:0] coins,         // service, coin 2, coin 1
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 full throttle, 5 half throttle, 6 jump, 7 start, 8 coin 1, 9 coin 2, 10 service, 11 pause
wire [15:0] j = joy_0 | joy_1;
assign pause = j[11];

reg [TICK-1:0] tick = 0;             // a step is 10.9 ms
always @(posedge clk) if (~freeze) tick <= tick + 1'd1;
wire step = &tick & ~freeze;

// 0 to 4 for the size of a deflection
function [2:0] steps(input [7:0] v); steps = (v >= 8'd112) ? 3'd4 : (v >= 8'd80) ? 3'd3 : (v >= 8'd48) ? 3'd2 : (v >= 8'd16) ? 3'd1 : 3'd0; endfunction
wire [2:0] an_x = steps(stick_x[7] ? -stick_x : stick_x);
wire [2:0] an_y = stick_y[7] ? steps(-stick_y) : 3'd0;

// -4 (left) to 4 (right). 33 ms for a step outwards, 11 ms back to the middle.
reg signed [3:0] bar = 0;
reg        [1:0] wait_n = 0;
wire signed [3:0] want = (j[0] & ~j[1]) ? 4'sd4 : (j[1] & ~j[0]) ? -4'sd4 : (an_x == 0) ? 4'sd0 : stick_x[7] ? -$signed({1'b0, an_x}) : $signed({1'b0, an_x});
wire at_once  = direct | (~j[0] & ~j[1] & (an_x != 0));
wire outwards = (want > 0 && bar >= 0) || (want < 0 && bar <= 0);
always @(posedge clk) begin
	if (at_once) bar <= want;
	else if (step) begin
		if (bar == want) wait_n <= 0;
		else if (outwards && wait_n != 0) wait_n <= wait_n - 1'd1;
		else begin bar <= (want > bar) ? bar + 4'sd1 : bar - 4'sd1; wait_n <= 2'd2; end
	end
	if (reset) begin bar <= 0; wait_n <= 0; end
end

function [3:0] contacts(input [2:0] n); contacts = (n == 0) ? 4'h0 : (n == 1) ? 4'h1 : (n == 2) ? 4'h3 : (n == 3) ? 4'h7 : 4'hF; endfunction
wire [2:0] size = bar[3] ? 3'(-bar) : bar[2:0];
assign in_steer = ~(bar[3] ? {contacts(size), 4'h0} : {4'h0, contacts(size)});

wire [2:0] gas = (j[4] | j[3]) ? 3'd4 : (j[5] && an_y < 2) ? 3'd2 : an_y;
// The game's own recorded rides press bits 4 and 5 together for a jump: one button for start and jump
wire start = j[7] | j[6];
assign in_p1 = ~{2'b00, start, start, contacts(gas)};

////////////////////   COINS   ////////////////////

// The three switches share one interrupt, a coin is lost when another switch is still
// closed. Every press is kept and closes its switch for 44 ms when its turn comes.
reg [2:0] old = 0, open = 0, out = 0;
reg [2:0] t = 0;
always @(posedge clk) begin
	old  <= j[10:8];
	if (step) begin
		if (t != 0) t <= t - 1'd1;
		else if (out != 0) begin out <= 0; t <= 3'd3; end
		else if (open != 0) begin
			out <= open & -open; open <= open & (open - 1'd1); t <= 3'd3;
		end
	end
	if (j[8]  & ~old[0]) open[0] <= 1;
	if (j[9]  & ~old[1]) open[1] <= 1;
	if (j[10] & ~old[2]) open[2] <= 1;
	if (reset) begin open <= 0; out <= 0; t <= 0; end
end
assign coins = ~out;

endmodule
