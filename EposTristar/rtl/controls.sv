//============================================================================
//  Turns MiSTer controls into the input ports of the two Tristar boards
//
//  On the Tristar 8000 and for the first player of the Tristar 9000 every
//  connected control works. Beastie Feastie and Revenger '84 read a second
//  set for a cocktail cabinet, that one is controller 2 alone.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input       [7:0] mod,          // see Arcade-EposTristar.sv
	input      [15:0] joy,          // all controllers together
	input       [9:0] joy_1,

	output reg  [7:0] in_system,
	output reg  [7:0] in_a,
	output reg  [7:0] in_b,
	output reg        pause
);

wire t9000 = mod[0], dealer = mod[1], two_way = mod[2];

// joy: 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2, 6 start 1,
//      7 start 2, 8 coin, 9 test, 10 pause
// The Dealer: 4-8 hold, 9 cancel, 10 draw, 11 stand, 12 play, 13 coin, 14 service, 15 pause;
//      the stick is free, so down is also cancel and up is also stand
always @(*) begin
	pause     = dealer ? joy[15] : joy[10];
	in_system = 8'hFF;
	in_b      = 8'hFF;
	if (dealer) begin
		in_a = ~{3'b000, joy[8:4]};
		in_b = ~{joy[14], joy[13], 1'b0, joy[12], 1'b0, joy[11] | joy[3], joy[10], joy[9] | joy[2]};
	end
	else if (t9000) begin
		in_a = ~{joy[7], joy[6], joy[4], joy[5], joy[3], joy[2], joy[0], joy[1]};
		in_b = ~{joy[9], joy[8], joy_1[4], joy_1[5], joy_1[3], joy_1[2], joy_1[0], joy_1[1]};
	end
	else begin
		in_a      = ~{2'b00, joy[2] & ~two_way, joy[3] & ~two_way, joy[5], joy[4], joy[1], joy[0]};
		in_system = {mod[7:6], 1'b1, ~joy[9], ~joy[7], ~joy[6], 1'b0, joy[8]};
	end
end

endmodule
