//============================================================================
//  Koi Koi: joysticks and keyboard to the two card panels
//
//  A panel is a matrix of 4 rows with 5 keys. The programs give each key a
//  number; both tables here are read from them. With a stick, left and right
//  choose one of the eight cards, whose number the picture then marks, and one
//  button plays it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
#(parameter MS = 46405)            // clocks of a millisecond
(
	input             clk,
	input             part2,        // 1 Koi Koi Part 2, 0 Koi Koi
	input      [21:0] joy1, joy2,   // right, left, down, up, 4 card, 5 draw, 6 yes / koi, 7 no / take score, 8 double up, 9 small, 10 big,
	                                // 11 start 1, 12 coin 1, 13 start 2 / bet, 14 coin 2, 15 coin 3, 16 change side,
	                                // 17 credit out, 18 books, 19 key test, 20 memory test, 21 pause
	input      [10:0] ps2_key,
	input             opposite,     // the player's cards are at the far side: left and right change places for the choice

	input       [7:0] key_row,      // active low
	output reg  [4:0] in_key,       // active low
	output reg  [7:0] in_sys,
	output      [3:0] mark1, mark2, // number to mark, 0 none
	output reg        pause
);

reg [7:0] kcard = 0;
reg [6:0] kact = 0;                 // draw, yes, no, double up, small, big, side
reg [1:0] kstart = 0;
reg [2:0] kcoin = 0;
reg       kpause = 0, ktest = 0, kold = 0, typed = 0;
always @(posedge clk) begin
	kold  <= ps2_key[10];
	typed <= 0;
	if (kold != ps2_key[10]) begin
		case (ps2_key[7:0])
			8'h1C: {typed, kcard[0]} <= {1'b1, ps2_key[9]};   // A to H, as in MAME
			8'h32: {typed, kcard[1]} <= {1'b1, ps2_key[9]};
			8'h21: {typed, kcard[2]} <= {1'b1, ps2_key[9]};
			8'h23: {typed, kcard[3]} <= {1'b1, ps2_key[9]};
			8'h24: {typed, kcard[4]} <= {1'b1, ps2_key[9]};
			8'h2B: {typed, kcard[5]} <= {1'b1, ps2_key[9]};
			8'h34: {typed, kcard[6]} <= {1'b1, ps2_key[9]};
			8'h33: {typed, kcard[7]} <= {1'b1, ps2_key[9]};
			8'h1A: kact[0] <= ps2_key[9];    // Z       draw, as in MAME
			8'h12: kact[1] <= ps2_key[9];    // Shift   yes / koi, as in MAME
			8'h22: kact[2] <= ps2_key[9];    // X       no / take score, as in MAME
			8'h4B: kact[3] <= ps2_key[9];    // L       double up
			8'h31: kact[4] <= ps2_key[9];    // N       small
			8'h3A: kact[5] <= ps2_key[9];    // M       big
			8'h35: kact[6] <= ps2_key[9];    // Y       change side
			8'h16: kstart[0] <= ps2_key[9];  // 1
			8'h1E: kstart[1] <= ps2_key[9];  // 2       start 2 / bet
			8'h2E: kcoin[0] <= ps2_key[9];   // 5
			8'h36: kcoin[1] <= ps2_key[9];   // 6
			8'h3D: kcoin[2] <= ps2_key[9];   // 7
			8'h46: ktest <= ps2_key[9];      // 9       memory test
			8'h4D: kpause <= ps2_key[9];     // P
			default: ;
		endcase
	end
end

reg [15:0] msc = 0;
reg        ms = 0;
always @(posedge clk) begin
	ms  <= (msc == MS - 1);
	msc <= (msc == MS - 1) ? 16'd0 : msc + 1'd1;
end

// Koi Koi has one player, who may sit at either side: both sticks play, the picture memory is always that of player 1
wire [21:0] one = part2 ? joy1 : joy1 | joy2;
wire  [7:0] card1, card2;
wire  [1:0] ud1, ud2;
wire  [3:0] m2;
stick stick1 (.clk(clk), .ms(ms), .forget(typed), .back(opposite),  .joy(one[10:0]),  .card(card1), .updown(ud1), .mark(mark1));
stick stick2 (.clk(clk), .ms(ms), .forget(1'b0),  .back(~opposite), .joy(joy2[10:0]), .card(card2), .updown(ud2), .mark(m2));
assign mark2 = part2 ? m2 : 4'd0;

wire [21:0] sys = joy1 | joy2;
wire  [1:0] start = kstart | {sys[13], sys[11]};
reg  [19:0] all1, all2;

// 20 keys as {row 3, row 2, row 1, row 0}, five each
function [19:0] panel(input p2, input [7:0] c, input [6:0] a, input [1:0] s);
	reg [4:0] r0, r1, r2, r3;                       // bit 4 is value 10, bit 0 value 01
	if (p2) begin
		//     10     08     04     02     01
		r0 = {c[3],  c[7],  1'b0,  1'b0,  s[0]};      // 4, 8, -, -, 9 start 1
		r1 = {c[4],  c[6],  c[1],  a[1],  s[1]};      // 5, 7, 2, 13 yes, 10 start 2
		r2 = {c[5],  c[2],  c[0],  1'b0,  1'b0};      // 6, 3, 1, -, -
		r3 = {1'b0,  1'b0,  1'b0,  a[0],  a[2]};      // -, -, -, 11 draw, 12 no
	end
	else begin
		r0 = {a[3],  a[0],  a[6],  c[4],  c[0]};      // 17 double up, 13 draw, 9 change side, 5, 1
		r1 = {a[5],  a[1],  s[1],  c[5],  c[1]};      // 18 big, 14 koi, 10 bet, 6, 2
		r2 = {a[4],  a[2],  s[0],  c[6],  c[2]};      // 19 small, 15 take score, 11 start, 7, 3
		r3 = {1'b0,  1'b0,  1'b0,  c[7],  c[3]};      // 20, 16, 12 are not used by the program; 8, 4
	end
	panel = {r3, r2, r1, r0};
endfunction

function [6:0] acts(input [21:0] j, input [1:0] ud);
	acts = {j[16], j[10] | ud[1], j[9] | ud[0], j[8], j[7], j[6], j[5]};
endfunction

always @(posedge clk) begin
	all1 <= panel(part2, card1 | kcard, acts(one, part2 ? 2'd0 : ud1) | kact, start);
	all2 <= part2 ? panel(1'b1, card2 | kcard, acts(joy2, 2'd0) | kact, start) : all1;
end

integer i;
reg [4:0] row;
always @(*) begin
	row = 0;
	for (i = 0; i < 4; i = i + 1) begin
		if (!key_row[i])     row = row | all1[i*5 +: 5];
		if (!key_row[i + 4]) row = row | all2[i*5 +: 5];
	end
end

// Port 9000. Part 2 reads bit 6 only, the others read as in MAME. Koi Koi: 7, 6 and 4 three coin slots, 5 books,
// 3 memory test, 2 credit out, 1 key and switch test
always @(posedge clk) begin
	in_key <= ~row;
	in_sys <= part2 ? {1'b1, sys[12] | kcoin[0], 6'h3F}
	                : {sys[14] | kcoin[1], sys[12] | kcoin[0], sys[18], sys[15] | kcoin[2], sys[20] | ktest, sys[17], sys[19], 1'b0};
	pause  <= sys[21] | kpause;
end

endmodule

module stick
(
	input             clk,
	input             ms,
	input             forget,       // somebody uses the keyboard: no marker
	input             back,
	input      [10:0] joy,
	output reg  [7:0] card,
	output reg  [1:0] updown,       // up, down
	output      [3:0] mark
);

reg [10:0] j = 0;
reg  [2:0] pos = 0;                // card 1 to 8
reg  [2:0] held = 0;               // the one that was marked when the button went down
reg  [1:0] dirold = 0;
reg  [8:0] wait_ms = 0;
reg [13:0] seen = 0;               // the marker goes away 15 s after the last use
wire       move = j[0] ^ j[1];
wire       next = j[0] ^ back;

always @(posedge clk) begin
	if (ms) begin                   // once a millisecond is slow enough for bouncing contacts of a stick
		j      <= joy;
		card   <= j[4] ? 8'd1 << held : 8'd0;
		updown <= (|j[1:0] || |j[10:4]) ? 2'd0 : (j[3] ^ j[2]) ? {j[3], j[2]} : 2'd0;
		if (!j[4]) held <= pos;
		seen <= (|j[1:0] | j[4]) ? 14'd15000 : seen ? seen - 1'd1 : 14'd0;
		dirold <= move ? j[1:0] : 2'd0;
		if (!move) wait_ms <= 9'd350;
		else begin
			if (wait_ms) wait_ms <= wait_ms - 1'd1;
			if (dirold != j[1:0] || !wait_ms) begin
				wait_ms <= (dirold != j[1:0]) ? 9'd350 : 9'd110;
				pos <= next ? pos + 1'd1 : pos - 1'd1;
			end
		end
	end
	if (forget) seen <= 0;
end

assign mark = seen ? pos + 4'd1 : 4'd0;

endmodule
