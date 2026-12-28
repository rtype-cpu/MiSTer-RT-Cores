//============================================================================
//  Turns MiSTer controls into the input ports of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input            clk, vblank,
	// 0 right, 1 left, 2 down, 3 up, 4 and 5 buttons, 6 start 1, 7 start 2, 8 coin, 9 pause, 10 coin 2
	input     [10:0] joy_0, joy_1,
	input            table_cab,     // the second player has controls of their own

	output     [7:0] in_p1, in_p2, in_start,
	output reg [1:0] coin,
	output           pause
);

wire [10:0] joy = joy_0 | joy_1;
wire [10:0] p1  = table_cab ? joy_0 : joy;

assign in_p1    = ~{2'b00, p1[5:4],    p1[0],    p1[1],    p1[2],    p1[3]};
assign in_p2    = ~{2'b00, joy_1[5:4], joy_1[0], joy_1[1], joy_1[2], joy_1[3]};
assign in_start = {2'b11, joy[7], joy[6], 4'hF};      // the starts are 1 when pressed
assign pause    = joy[9];

// Each press is one coin of 2 to 3 pictures. The sound CPU takes a contact that stays
// closed for about a second for a jammed coin and doesn't count it.
wire [1:0] slot = {joy_1[8] | joy[10], joy_0[8]};       // each slot has its own price (Coin A, Coin B)
reg  [1:0] slot_old = 0, left_0 = 0, left_1 = 0;
reg        vb_old = 0;
always @(posedge clk) begin
	vb_old   <= vblank;
	slot_old <= slot;
	if (vblank & ~vb_old) begin
		if (left_0 != 0) left_0 <= left_0 - 1'd1;
		if (left_1 != 0) left_1 <= left_1 - 1'd1;
	end
	if (slot[0] & ~slot_old[0]) left_0 <= 2'd3;
	if (slot[1] & ~slot_old[1]) left_1 <= 2'd3;
	coin <= {left_1 != 0, left_0 != 0};
end

endmodule
