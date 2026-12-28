//============================================================================
//  Jantotsu: joysticks and keyboard to the two mahjong panels
//
//  A panel has a button for each of the tiles A to N, and Pon, Chi, Kan, Reach,
//  Ron, Nagare, Yes and No. With a stick, left and right choose the letter,
//  which the picture then marks, and one button presses it. After that the choice
//  goes back to N: this is the button that draws a tile.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
#(parameter MS = 49152)            // clocks of a millisecond
(
	input             clk,
	input      [17:0] joy1, joy2,   // right, left, down, up, tile, pon, chi, kan, reach, ron,
	                                // start 1, coin 1, start 2, coin 2, nagare, yes, no, pause
	input      [10:0] ps2_key,
	input             playing,
	input             halt,         // pause: the choice stands still too
	input             turn,         // picture turned: left and right change places for the choice

	input       [7:0] key_row,      // active low
	output reg  [5:0] in_key,       // active low
	output reg  [1:0] in_coin,      // coin 2, coin 1, active low
	output      [3:0] mark1, mark2, // letter to mark, 15 none
	output reg        pause
);

// a panel: row 0 ron, nagare, yes, no, start 1, start 2 / 1 m, n, pon, kan, chi, reach / 2 g-l / 3 a-f
reg [23:0] kbd = 0;
reg  [2:0] kcoin = 0;
reg        kold = 0, letter = 0;
always @(posedge clk) begin
	kold   <= ps2_key[10];
	letter <= 0;
	if (kold != ps2_key[10]) begin
		case (ps2_key[7:0])
			8'h1A: kbd[0]  <= ps2_key[9];   // Z       ron
			8'h1B: kbd[1]  <= ps2_key[9];   // S       nagare
			8'h35: kbd[2]  <= ps2_key[9];   // Y       yes
			8'h44: kbd[3]  <= ps2_key[9];   // O       no
			8'h16: kbd[4]  <= ps2_key[9];   // 1
			8'h1E: kbd[5]  <= ps2_key[9];   // 2
			8'h3A: kbd[6]  <= ps2_key[9];   // M
			8'h31: kbd[7]  <= ps2_key[9];   // N
			8'h11: kbd[8]  <= ps2_key[9];   // Alt     pon
			8'h14: kbd[9]  <= ps2_key[9];   // Ctrl    kan
			8'h29: kbd[10] <= ps2_key[9];   // Space   chi
			8'h12: kbd[11] <= ps2_key[9];   // Shift   reach
			8'h34: kbd[12] <= ps2_key[9];   // G
			8'h33: kbd[13] <= ps2_key[9];   // H
			8'h43: kbd[14] <= ps2_key[9];   // I
			8'h3B: kbd[15] <= ps2_key[9];   // J
			8'h42: kbd[16] <= ps2_key[9];   // K
			8'h4B: kbd[17] <= ps2_key[9];   // L
			8'h1C: kbd[18] <= ps2_key[9];   // A
			8'h32: kbd[19] <= ps2_key[9];   // B
			8'h21: kbd[20] <= ps2_key[9];   // C
			8'h23: kbd[21] <= ps2_key[9];   // D
			8'h24: kbd[22] <= ps2_key[9];   // E
			8'h2B: kbd[23] <= ps2_key[9];   // F
			8'h2E: kcoin[0] <= ps2_key[9];  // 5
			8'h36: kcoin[1] <= ps2_key[9];  // 6
			8'h4D: kcoin[2] <= ps2_key[9];  // P       pause
			default: ;
		endcase
		letter <= 1;
	end
end

reg [15:0] msc = 0;
reg        ms = 0;
always @(posedge clk) begin
	ms  <= (msc == MS - 1) & ~halt;
	if (!halt) msc <= (msc == MS - 1) ? 16'd0 : msc + 1'd1;
end

wire [23:0] pad1, pad2;
wire        kletter = letter & |{kbd[23:12], kbd[7:6]};
// The letters of player 2 are at the top and run from right to left
stick stick1 (.clk(clk), .ms(ms), .playing(playing), .forget(kletter), .back(turn),  .joy(joy1), .pad(pad1), .mark(mark1));
stick stick2 (.clk(clk), .ms(ms), .playing(playing), .forget(1'b0),    .back(~turn), .joy(joy2), .pad(pad2), .mark(mark2));

wire [23:0] all1 = kbd | pad1 | {18'd0, joy1[12] | joy2[12], joy1[10] | joy2[10], 4'd0};
wire [23:0] all2 = pad2;

integer i;
reg [5:0] row;
always @(*) begin
	row = 0;
	for (i = 0; i < 4; i = i + 1) begin
		if (!key_row[i])     row = row | all1[i*6 +: 6];
		if (!key_row[i + 4]) row = row | all2[i*6 +: 6];
	end
end

always @(posedge clk) begin
	in_key  <= ~row;
	in_coin <= ~({joy1[13], joy1[11]} | {joy2[13], joy2[11]} | kcoin[1:0]);
	pause   <= joy1[17] | joy2[17] | kcoin[2];
end

endmodule

module stick
(
	input             clk,
	input             ms,
	input             playing,
	input             forget,       // somebody uses the keyboard: no marker
	input             back,
	input      [17:0] joy,
	output     [23:0] pad,
	output      [3:0] mark
);

reg [17:0] j = 0;
reg  [3:0] pos = 4'd13;            // A 0 to N 13
reg  [3:0] held = 4'd13;           // letter that was marked when the button went down
reg        used = 0, tile = 0;
reg  [1:0] dirold = 0;
reg  [8:0] wait_ms = 0;
wire       move = j[0] ^ j[1];
wire       alone = ~|{j[1:0], j[9:4]};   // up is Yes and down is No, but not while the stick or a button does something else
wire       up   = j[0] ^ back;     // to the next letter

always @(posedge clk) begin
	if (ms) begin                   // once a millisecond is slow enough for bouncing contacts of a stick
		j    <= joy;
		tile <= j[4];
		if (!j[4]) held <= pos;
		if (|j[1:0] | j[4]) used <= 1;
		dirold <= move ? j[1:0] : 2'd0;
		if (!move) wait_ms <= 9'd350;
		else begin
			if (wait_ms) wait_ms <= wait_ms - 1'd1;
			if (dirold != j[1:0] || !wait_ms) begin
				wait_ms <= (dirold != j[1:0]) ? 9'd350 : 9'd110;
				if (up) pos <= (pos == 13) ? 4'd0 : pos + 1'd1;
				else    pos <= (pos == 0) ? 4'd13 : pos - 1'd1;
			end
		end
		if (tile && !j[4]) pos <= 4'd13;    // back to N, which also draws the next tile
	end
	if (forget) used <= 0;
	if (!playing) begin used <= 0; pos <= 4'd13; end
end

assign mark = (used & playing) ? pos : 4'd15;

wire [13:0] tiles = tile ? 14'd1 << held : 14'd0;
assign pad = {tiles[5:0], tiles[11:6], j[8], j[6], j[7], j[5], tiles[13:12], 2'd0, j[16] | (j[2] & alone), j[15] | (j[3] & alone), j[14], j[9]};

endmodule
