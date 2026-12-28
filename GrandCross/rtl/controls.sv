// Two joysticks and keyboard to the board's two input words, active low.
//   joystick: 0 right 1 left 2 down 3 up, 4/5 flipper 1 left/right,
//             6/7 flipper 2 left/right, 8/9 item left/right, 10/11 tilt
//             left/right, 12 start 1, 13 start 2, 14 coin 1, 15 service, 16 pause,
//             17 coin 2
//   Left and right on the stick work flipper 1 as well.
//   Both joysticks work the same controls, except that start 1 and coin 1 of
//   the second one are start 2 and coin 2.
//   Coins: the games reject a coin contact that stays closed for more than 10
//   frames, so each press gives one 84 ms pulse however long the button is held.
//   keyboard: as MAME (Ctrl Alt Space Shift Z X C V, 1 2 start, 5 6 coin,
//             9 service) and P pause
module controls #(parameter PULSE = 4_200_000, GAP = 2_500_000) (   // clocks of 50.11 MHz
	input  logic         clk,
	input  logic         reset,        // ends a pause
	input  logic         paused,       // from the board: coin pulses stand still with the game
	input  logic [31:0]  joy0,
	input  logic [31:0]  joy1,
	input  logic [10:0]  ps2_key,
	output logic [15:0]  in0,
	output logic [15:0]  in1,
	output logic         pause
);
	logic [17:0] k = 0;                  // same order as the joysticks
	logic        tog = 0;
	always_ff @(posedge clk) begin
		tog <= ps2_key[10];
		if (tog != ps2_key[10]) case (ps2_key[8:0])
			9'h174: k[0]  <= ps2_key[9];
			9'h16b: k[1]  <= ps2_key[9];
			9'h014: k[4]  <= ps2_key[9];
			9'h011: k[5]  <= ps2_key[9];
			9'h029: k[6]  <= ps2_key[9];
			9'h012: k[7]  <= ps2_key[9];
			9'h01a: k[8]  <= ps2_key[9];
			9'h022: k[9]  <= ps2_key[9];
			9'h021: k[10] <= ps2_key[9];
			9'h02a: k[11] <= ps2_key[9];
			9'h016: k[12] <= ps2_key[9];
			9'h01e: k[13] <= ps2_key[9];
			9'h02e: k[14] <= ps2_key[9];
			9'h046: k[15] <= ps2_key[9];
			9'h04d: k[16] <= ps2_key[9];
			9'h036: k[17] <= ps2_key[9];
			default: ;
		endcase
	end
	wire [17:0] j1 = {joy1[17] | joy1[14], joy1[16:15], 1'b0, joy1[13] | joy1[12], 1'b0, joy1[11:0]};
	wire [17:0] b = joy0[17:0] | j1 | k;
	assign in0 = ~{b[12], b[10], b[6], b[4] | b[1], b[8], 3'b000, b[13], b[11], b[7], b[5] | b[0], b[9], 3'b000};
	assign in1 = ~{4'b0000, b[15], 1'b0, coin2, coin1, 8'h00};
	wire coin1, coin2;
	coin_pulse #(PULSE, GAP) coin_a (.clk(clk), .hold(paused), .button(b[14]), .coin(coin1));
	coin_pulse #(PULSE, GAP) coin_b (.clk(clk), .hold(paused), .button(b[17]), .coin(coin2));
	logic pd = 0, pq = 0;
	always_ff @(posedge clk) begin pd <= b[16]; if (reset) pq <= 0; else if (b[16] && !pd) pq <= ~pq; end
	assign pause = pq;
endmodule

// One pulse per press, then a pause; a press during these is kept for after it.
// While the game is paused nothing moves; a press then counts when it goes on.
module coin_pulse #(parameter PULSE = 1, GAP = 1) (
	input  logic clk,
	input  logic hold,
	input  logic button,
	output logic coin
);
	logic [23:0] cnt = 0;
	logic        last = 0, waiting = 0;
	always_ff @(posedge clk) begin
		last <= button;
		if (!hold) begin
			if (cnt != 0) cnt <= cnt - 1'd1;
			else if (waiting) begin cnt <= 24'(PULSE + GAP); waiting <= 0; end
		end
		if (button && !last) waiting <= 1;
		coin <= cnt > 24'(GAP);
	end
endmodule
