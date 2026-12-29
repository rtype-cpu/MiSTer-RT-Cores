//============================================================================
//  Commando (Sega): MiSTer controls to input ports, active low
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk, reset,
	input             tick,           // the program is about to read the controls
	input      [10:0] joy1, joy2,     // right, left, down, up, button 1, button 2, start 1, start 2, coin 1, coin 2, pause
	input       [7:0] dsw1, dsw2,     // switches as the program reads them

	output reg  [7:0] in_p1,          // A000: coin 1, coin 2, right, left, button 2, -, -, up of player 2
	output reg  [7:0] in_p2,          // A080: start 1, start 2, left, right, button 2, button 1, down of player 2, up
	output reg  [7:0] in_dsw1,        // A100: down, button 1, switches 6-1
	output reg  [7:0] in_dsw2,        // A180: switches of the processor board
	output reg        pause
);

// Upright: both players take turns at the controls of player 1
wire        cocktail = dsw2[7];
wire [10:0] any = joy1 | joy2;
wire  [5:0] p1  = cocktail ? joy1[5:0] : any[5:0];
wire  [5:0] p2  = cocktail ? joy2[5:0] : 6'd0;

// A coin stays for two readings at least, and away for two. So a short press or one while
// the game is paused counts, and it counts once.
wire [1:0] coin;
coin_hold coin1 (.clk(clk), .reset(reset), .tick(tick), .button(any[8]), .coin(coin[1]));
coin_hold coin2 (.clk(clk), .reset(reset), .tick(tick), .button(any[9]), .coin(coin[0]));

always @(posedge clk) begin
	in_p1   <= ~{coin, p1[0], p1[1], p1[5], 2'b00, p2[3]};
	in_p2   <= ~{any[6], any[7], p2[1], p2[0], p2[5], p2[4], p2[2], p1[3]};
	in_dsw1 <= {~p1[2], ~p1[4], dsw1[5:0]};
	in_dsw2 <= dsw2;
	pause   <= any[10];
end

endmodule

module coin_hold (input clk, reset, tick, button, output reg coin = 0);
reg       old = 0, want = 0;
reg [1:0] left = 0;
always @(posedge clk) begin
	old <= button;
	if (tick && left != 0) left <= left - 1'd1;
	if (left == 0) begin
		if (!coin && want)         begin coin <= 1; want <= 0; left <= 2'd2; end
		else if (coin && !button)  begin coin <= 0; left <= 2'd2; end
	end
	if (button & ~old) want <= 1;
	if (reset) begin coin <= 0; want <= 0; left <= 0; old <= 1; end
end
endmodule
