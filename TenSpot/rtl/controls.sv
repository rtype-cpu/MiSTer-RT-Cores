//============================================================================
//  Turns MiSTer controls into the inputs of the two boards
//
//  Coins, start buttons and the next game button go to the menu board, the rest to the
//  game board. The players take turns; both controllers work for either player.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,
	input             halt,
	input       [3:0] game,
	input             fire_next,   // the fire button also counts as next game (the menu board only looks at it between two games)
	input      [15:0] joy_0,
	input      [15:0] joy_1,

	output      [7:0] in0,
	output      [7:0] in1,
	output reg  [1:0] coin = 0,
	output      [1:0] start,
	output            next,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 fire, 5 shield, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 next game, 11 pause
wire [15:0] j = joy_0 | joy_1;

// Batman part 2 has a second button where the other games may have the stick up
wire b7 = (game == 4'd5) ? j[5] : j[3];
wire b6 = (game == 4'd5) ? j[5] : j[3];
assign in0   = {b7, b6, j[2], j[4], j[0], j[1], 2'b00};
assign in1   = {2'b00, j[2], j[4], j[0], j[1], 2'b00};
assign start = {j[7], j[6]};
assign next  = j[10] | (fire_next & j[4]);
assign pause = j[11];

// A coin falls through in a tenth of a second, however long the button is held. The menu
// board ignores a coin switch that is closed for less than 3 or more than 63 pictures.
reg  [1:0] old = 0;
reg  [2:0] t0 = 0, t1 = 0;
reg  [1:0] want = 0;
always @(posedge clk) begin
	old <= j[9:8];
	if (j[8] & ~old[0]) want[0] <= 1;
	if (j[9] & ~old[1]) want[1] <= 1;
	if (frame & ~halt) begin
		coin <= {t1 > 3'd1, t0 > 3'd1};
		t0 <= (t0 != 0) ? t0 - 1'd1 : want[0] ? 3'd7 : 3'd0;
		t1 <= (t1 != 0) ? t1 - 1'd1 : want[1] ? 3'd7 : 3'd0;
		if (t0 == 0 && want[0]) want[0] <= 0;   // not an edge that arrives right now
		if (t1 == 0 && want[1]) want[1] <= 0;
	end
	if (reset) begin want <= 0; t0 <= 0; t1 <= 0; coin <= 0; end
end

endmodule
