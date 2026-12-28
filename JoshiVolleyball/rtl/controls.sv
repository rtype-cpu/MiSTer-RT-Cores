//============================================================================
//  Joshi Volleyball: joysticks and keyboard to the ports of the 8255
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
#(parameter MS = 36000)            // clocks of a millisecond
(
	input             clk,
	input             stop,        // the game stands still, so a coin does too
	input      [10:0] joy1, joy2,  // right, left, down, up, serve / receive, attack, start 1, start 2, coin 1, coin 2, pause
	input      [10:0] ps2_key,
	input             upright,     // Cabinet switch: the program reads the controls of player 1 for both

	output reg  [7:0] in_a,        // right, left, up, down, button 1, button 2, active low
	output reg  [7:0] in_b,        // right, left, button 1, button 2, down, up, active low
	output reg  [7:0] in_c,        // start 2, start 1, coin 2, coin 1, active low
	output reg        pause
);

// The keys of MAME
reg  [5:0] k1 = 0, k2 = 0;         // right, left, down, up, button 1, button 2
reg  [1:0] kstart = 0, kcoin = 0;
reg        kpause = 0, kold = 0;
always @(posedge clk) begin
	kold <= ps2_key[10];
	if (kold != ps2_key[10]) case (ps2_key[8:0])
		9'h174: k1[0] <= ps2_key[9];      // arrows
		9'h16B: k1[1] <= ps2_key[9];
		9'h172: k1[2] <= ps2_key[9];
		9'h175: k1[3] <= ps2_key[9];
		9'h014: k1[4] <= ps2_key[9];      // left Ctrl
		9'h011: k1[5] <= ps2_key[9];      // left Alt
		9'h034: k2[0] <= ps2_key[9];      // G
		9'h023: k2[1] <= ps2_key[9];      // D
		9'h02B: k2[2] <= ps2_key[9];      // F
		9'h02D: k2[3] <= ps2_key[9];      // R
		9'h01C: k2[4] <= ps2_key[9];      // A
		9'h01B: k2[5] <= ps2_key[9];      // S
		9'h016: kstart[0] <= ps2_key[9];  // 1
		9'h01E: kstart[1] <= ps2_key[9];  // 2
		9'h02E: kcoin[0] <= ps2_key[9];   // 5
		9'h036: kcoin[1] <= ps2_key[9];   // 6
		9'h04D: kpause <= ps2_key[9];     // P
		default: ;
	endcase
end

wire [10:0] any = joy1 | joy2;
wire  [5:0] a = joy1[5:0] | k1, b = joy2[5:0] | k2;
wire  [5:0] p1 = upright ? a | b : a;
wire  [5:0] p2 = upright ? 6'd0  : b;

// The program throws a coin out that takes longer than 40 of its interrupts, two thirds of a second. A coin in a slot is
// quick, a button is not. So each press makes one coin of 100 ms, however long it is held, and 100 ms of nothing after it.
reg [15:0] msc = 0;
reg        ms = 0;
always @(posedge clk) begin
	ms <= 0;
	if (!stop) begin ms <= (msc == MS - 1); msc <= (msc == MS - 1) ? 16'd0 : msc + 1'd1; end
end
wire [1:0] slot = any[9:8] | kcoin;
reg  [1:0] was = 0, coin = 0;
reg  [7:0] left[2];
initial begin left[0] = 0; left[1] = 0; end
integer i;
always @(posedge clk) for (i = 0; i < 2; i = i + 1) begin
	if (left[i] != 0) begin if (ms) left[i] <= left[i] - 1'd1; end
	else begin
		was[i] <= slot[i];
		if (slot[i] & ~was[i]) left[i] <= 8'd200;
	end
	coin[i] <= left[i] > 100;
end

always @(posedge clk) begin
	in_a  <= ~{2'b00, p1[5], p1[4], p1[2], p1[3], p1[1], p1[0]};
	in_b  <= ~{2'b00, p2[3], p2[2], p2[5], p2[4], p2[1], p2[0]};
	in_c  <= ~{4'h0, coin[0], coin[1], any[6] | kstart[0], any[7] | kstart[1]};
	pause <= any[10] | kpause;
end

endmodule
