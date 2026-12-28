// Joystick and keyboard to the board's PLAYERS and SYSTEM words.
// The two buttons are active high, everything else is active low.
//   joystick: 0 right 1 left 2 down 3 up 4 button 1 5 button 2 6 start
//             7 coin 8 service 9 test 10 pause 11 coin 2
//   keyboard: arrows, Ctrl, Alt, 1, 5, 9, F2, P, 6 (coin 2)
module controls (
	input  logic         clk,
	input  logic         reset,         // ends a pause
	input  logic [31:0]  joy,
	input  logic [10:0]  ps2_key,
	output logic [15:0]  players,
	output logic [15:0]  system,
	output logic         pause
);
	logic [11:0] k = 0;                  // same order as joy
	logic        tog = 0;
	always_ff @(posedge clk) begin
		tog <= ps2_key[10];
		if (tog != ps2_key[10]) case (ps2_key[8:0])
			9'h174: k[0]  <= ps2_key[9];
			9'h16b: k[1]  <= ps2_key[9];
			9'h172: k[2]  <= ps2_key[9];
			9'h175: k[3]  <= ps2_key[9];
			9'h014: k[4]  <= ps2_key[9];
			9'h011: k[5]  <= ps2_key[9];
			9'h016: k[6]  <= ps2_key[9];
			9'h02e: k[7]  <= ps2_key[9];
			9'h046: k[8]  <= ps2_key[9];
			9'h006: k[9]  <= ps2_key[9];
			9'h04d: k[10] <= ps2_key[9];
			9'h036: k[11] <= ps2_key[9];
			default: ;
		endcase
	end
	wire [11:0] b = joy[11:0] | k;
	assign players = {8'hff, ~b[3], ~b[0], b[5], b[4], ~b[2], ~b[1], 2'b11};
	assign system  = {8'hff, ~b[11], ~b[7], ~b[8], ~b[9], 1'b1, ~b[6], 2'b11};
	logic pd = 0, pq = 0;
	always_ff @(posedge clk) begin
		pd <= b[10];
		if (reset) pq <= 0; else if (b[10] && !pd) pq <= ~pq;
	end
	assign pause = pq;
endmodule
