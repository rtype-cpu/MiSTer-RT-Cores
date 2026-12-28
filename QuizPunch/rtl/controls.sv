//============================================================================
//  Quiz Punch: joysticks and keyboard
//
//  Each player has four buttons, one for each answer. Answer 1 is the highest
//  of the four bits: the program compares them with 8, 4, 2, 1.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input      [31:0] joy1, joy2,   // 4-7 answers 1-4, 8 start 1P, 9 coin, 10 start 2P, 11 pause
	input      [10:0] ps2_key,
	output reg  [7:0] in_p,         // port 90, active low
	output reg  [7:0] in_sys,       // port A0, active low
	output reg        pause
);

reg [3:0] k1 = 0, k2 = 0;           // answers 1-4
reg [1:0] kstart = 0;
reg       kcoin = 0, kpause = 0, kold = 0;
always @(posedge clk) begin
	kold <= ps2_key[10];
	if (kold != ps2_key[10]) case (ps2_key[7:0])
		8'h14: k1[0] <= ps2_key[9];      // Ctrl
		8'h11: k1[1] <= ps2_key[9];      // Alt
		8'h29: k1[2] <= ps2_key[9];      // Space
		8'h12: k1[3] <= ps2_key[9];      // Shift
		8'h1C: k2[0] <= ps2_key[9];      // A
		8'h1B: k2[1] <= ps2_key[9];      // S
		8'h15: k2[2] <= ps2_key[9];      // Q
		8'h1D: k2[3] <= ps2_key[9];      // W
		8'h16: kstart[0] <= ps2_key[9];  // 1
		8'h1E: kstart[1] <= ps2_key[9];  // 2
		8'h2E: kcoin <= ps2_key[9];      // 5
		8'h4D: kpause <= ps2_key[9];     // P
		default: ;
	endcase
end

wire [31:0] both = joy1 | joy2;
wire  [3:0] a1 = joy1[7:4] | k1, a2 = joy2[7:4] | k2;
always @(posedge clk) begin
	in_p   <= ~{a1[0], a1[1], a1[2], a1[3], a2[0], a2[1], a2[2], a2[3]};
	in_sys <= ~{4'd0, both[8] | kstart[0], both[10] | kstart[1], both[9] | kcoin, 1'b0};
	pause  <= both[11] | kpause;
end
endmodule
