//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The cabinet has one set of controls and the players take turns, so every
//  connected control works for both.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             vblank,
	input             paused,
	input      [10:0] joy,          // right, left, down, up, button 1, button 2, start 1, start 2, coin 1, coin 2, pause

	output      [7:0] in2,          // active low
	output      [4:0] in3,          // active low, bit 2 is not a control
	output            pause
);

wire right, left, down, up, button1, button2, start1, start2, coin1, coin2;
assign {pause, coin2, coin1, start2, start1, button2, button1, up, down, left, right} = joy;

assign in2 = ~{right, down, up, left, 2'b00, button2, button1};

wire coin1_pulse, coin2_pulse;
assign in3 = ~{coin2_pulse, coin1_pulse, 1'b0, start2, start1};

coin_pulse pulse1(.clk(clk), .vblank(vblank), .pause(paused), .press(coin1), .coin(coin1_pulse));
coin_pulse pulse2(.clk(clk), .vblank(vblank), .pause(paused), .press(coin2), .coin(coin2_pulse));

endmodule

// Every press of a coin button, short or long, becomes a pulse of four pictures, about
// as long as a coin holds down its switch. The program looks at the switch about once
// per picture and can miss a very short tap, and it counts the first coin twice when
// the switch stays closed for eight pictures.
module coin_pulse
(
	input  clk,
	input  vblank,
	input  pause,
	input  press,
	output coin
);

reg       vblank_old = 0, press_old = 0;
reg [2:0] left = 0;             // the last two pictures keep two coins apart

always @(posedge clk) begin
	vblank_old <= vblank;
	press_old  <= press;
	if (!pause) begin
		if (press & ~press_old && left == 0) left <= 3'd6;
		else if (vblank & ~vblank_old && left != 0) left <= left - 1'd1;
	end
end

assign coin = left > 3'd2;

endmodule
