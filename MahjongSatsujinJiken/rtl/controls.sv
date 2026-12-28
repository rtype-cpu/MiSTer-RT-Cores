//============================================================================
//  Turns MiSTer controls and the keyboard into the panels of the board
//
//  A panel has the tiles A to N, Kan, Pon, Chi, Reach, Ron, a start button and
//  the keys of the betting games. The keyboard is laid out as in MAME. With a
//  stick, left and right choose a tile, which the picture then marks, and
//  button 1 presses it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter MS = 40000)            // clocks of a millisecond
(
	input             clk,
	input      [31:0] joy_0, joy_1,
	input      [10:0] ps2_key,
	input             paused,       // the game stands still: a coin waits
	input             choose,       // the game reads the panel, not the stick
	input             test, credit_clear, memory_reset, analyzer,   // menu

	output     [29:0] panel1, panel2,
	output      [5:0] stick,
	output            stick_start,
	output      [7:2] in_sys,
	output      [3:0] mark1, mark2, // tile to mark, 15 none
	input             reset, osd_stop,  // osd_stop: the menu is open and stops the game
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2, 6 pon, 7 chi, 8 kan, 9 reach, 10 ron,
// 11 start, 12 coin, 13 start 2P, 14 pause, 15 service, 16 test, 17 credit clear, 18 memory reset, 19 analyzer

// Order of a panel, 5 groups of 6: start kan m i e a / bet reach n j f b / - ron chi k g c /
// - - pon l h d / small big flip-flop double-up score last-chance
reg [29:0] kbd = 0;
reg  [7:0] sys = 0;                 // coin, service, credit clear, start 2, test, memory reset, analyzer, pause
reg        old = 0, letter = 0;
wire       down = ps2_key[9];
always @(posedge clk) begin
	old <= ps2_key[10];
	letter <= 0;
	if (old != ps2_key[10]) begin
		casez (ps2_key[8:0])
			9'h016: kbd[0]  <= down;  // 1        start
			9'h014: kbd[1]  <= down;  // L Ctrl   kan
			9'h03A: kbd[2]  <= down;  // M
			9'h043: kbd[3]  <= down;  // I
			9'h024: kbd[4]  <= down;  // E
			9'h01C: kbd[5]  <= down;  // A
			9'h026: kbd[6]  <= down;  // 3        bet
			9'h012: kbd[7]  <= down;  // L Shift  reach
			9'h031: kbd[8]  <= down;  // N
			9'h03B: kbd[9]  <= down;  // J
			9'h02B: kbd[10] <= down;  // F
			9'h032: kbd[11] <= down;  // B
			9'h01A: kbd[13] <= down;  // Z        ron
			9'h029: kbd[14] <= down;  // Space    chi
			9'h042: kbd[15] <= down;  // K
			9'h034: kbd[16] <= down;  // G
			9'h021: kbd[17] <= down;  // C
			9'h011: kbd[20] <= down;  // L Alt    pon
			9'h04B: kbd[21] <= down;  // L
			9'h033: kbd[22] <= down;  // H
			9'h023: kbd[23] <= down;  // D
			9'h066: kbd[24] <= down;  // Backspace small
			9'h05A: kbd[25] <= down;  // Enter    big
			9'h035: kbd[26] <= down;  // Y        flip flop
			9'h059: kbd[27] <= down;  // R Shift  double up
			9'h114: kbd[28] <= down;  // R Ctrl   score
			9'h111: kbd[29] <= down;  // R Alt    last chance
			9'h02E: sys[0]  <= down;  // 5        coin
			9'h046: sys[1]  <= down;  // 9        service
			9'h025: sys[2]  <= down;  // 4        credit clear
			9'h01E: sys[3]  <= down;  // 2        start 2
			9'h006: sys[4]  <= down;  // F2       test
			9'h005: sys[5]  <= down;  // F1       memory reset
			9'h045: sys[6]  <= down;  // 0        analyzer
			9'h04D: sys[7]  <= down;  // P        pause
			default: ;
		endcase
		letter <= ps2_key[8:0] != 9'h04D;
	end
end

reg [15:0] msc = 0;
reg        ms = 0;
always @(posedge clk) begin
	ms  <= msc == MS - 1;
	msc <= msc == MS - 1 ? 16'd0 : msc + 1'd1;
end

wire [31:0] j = joy_0 | joy_1;
wire [29:0] pad1, pad2;
// While the game stands still the box stays as it is
chooser choose1 (.clk(clk), .ms(ms & ~paused), .on(choose), .forget(letter), .joy(joy_0[10:0]), .pad(pad1), .mark(mark1));
chooser choose2 (.clk(clk), .ms(ms & ~paused), .on(choose), .forget(1'b0),   .joy(joy_1[10:0]), .pad(pad2), .mark(mark2));

wire start1 = joy_0[11], start2 = joy_1[11] | j[13] | sys[3];
assign panel1 = ~(kbd | pad1 | {29'd0, start1});
assign panel2 = ~(pad2 | {29'd0, start2});

// The stick of the game itself, one for both players
assign stick       = ~{j[3], j[2], j[1], j[0], j[4], j[5]};
assign stick_start = ~(j[11] | kbd[0]);

wire coin;
one_pulse one_pulse (.clk(clk), .ms(ms), .hold(paused), .in(j[12] | sys[0]), .out(coin));
assign in_sys = ~{j[15] | sys[1], coin, j[17] | sys[2] | credit_clear, j[16] | sys[4] | test,
                  j[19] | sys[6] | analyzer, j[18] | sys[5] | memory_reset};

// Each press of Pause stops the game or lets it go on. It counts only when the button was up for 40 ms before, so that a
// bouncing contact is one press.
wire pause_btn = j[14] | sys[7];
reg  stopped = 0;
reg [5:0] up = 0;
always @(posedge clk) begin
	if (pause_btn) up <= 0; else if (ms && up != 6'd40) up <= up + 1'd1;
	if (pause_btn && up == 6'd40) stopped <= ~stopped;
	if (reset) stopped <= 0;
end
assign pause = (stopped | osd_stop) & ~reset;

endmodule

// One pulse of 60 ms for each press, whatever its length
module one_pulse
(
	input      clk, ms, hold, in,
	output reg out = 0
);
reg       old = 0;
reg [5:0] left = 0;
always @(posedge clk) if (ms) begin
	old <= in;
	if (in & ~old) left <= 6'd60;
	else if (left != 0 && !hold) left <= left - 1'd1;
	out <= left != 0;
end
endmodule

// A stick chooses the tile
module chooser
(
	input             clk,
	input             ms,
	input             on,
	input             forget,       // somebody uses the keyboard: no marker
	input      [10:0] joy,
	output     [29:0] pad,
	output      [3:0] mark
);

reg [10:0] j = 0;
reg  [3:0] pos = 4'd13;             // A 0 to N 13
reg  [3:0] held = 4'd13;            // tile that was marked when the button went down
reg [12:0] used = 0;                // ms until the marker goes away
reg  [1:0] dir_old = 0;
reg  [8:0] wait_ms = 0;
wire       move = j[0] ^ j[1];

always @(posedge clk) begin
	if (ms) begin                   // once a millisecond is slow enough for bouncing contacts of a stick
		j <= joy;
		if (!j[4]) held <= pos;
		if (|j[1:0] | j[4]) used <= 13'd6000; else if (used != 0) used <= used - 1'd1;
		dir_old <= move ? j[1:0] : 2'd0;
		if (!move) wait_ms <= 9'd350;
		else begin
			if (wait_ms) wait_ms <= wait_ms - 1'd1;
			if (dir_old != j[1:0] || !wait_ms) begin
				wait_ms <= (dir_old != j[1:0]) ? 9'd350 : 9'd110;
				if (j[0]) pos <= (pos == 13) ? 4'd0 : pos + 1'd1;
				else    pos <= (pos == 0) ? 4'd13 : pos - 1'd1;
			end
		end
	end
	if (forget) used <= 0;
	if (!on) begin used <= 0; pos <= 4'd13; end
end

assign mark = (used != 0) ? pos : 4'd15;

wire [13:0] t = (j[4] & on) ? 14'd1 << held : 14'd0;    // n m l k j i h g f e d c b a
assign pad = {6'd0, t[3], t[7], t[11], j[6], 2'b00, t[2], t[6], t[10], j[7], j[10], 1'b0,
              t[1], t[5], t[9], t[13], j[9], 1'b0, t[0], t[4], t[8], t[12], j[8], 1'b0};

endmodule
