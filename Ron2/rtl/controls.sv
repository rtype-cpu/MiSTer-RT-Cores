//============================================================================
//  Futari Mahjong Ron II: joysticks and keyboard to the two mahjong panels
//
//  A panel has a button for each of the tiles A to N, and Pon, Chi, Kan, Reach,
//  Ron, Open Reach and Nine Tiles. With a stick, left and right choose the
//  letter, which the picture then marks, and one button presses it. After that
//  the choice goes back to N: this is the button that draws a tile.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
#(parameter MS = 30937)            // clocks of a millisecond
(
	input             clk,
	input      [15:0] joy1, joy2,   // right, left, down, up, tile, pon, chi, kan, reach, ron,
	                                // start 1, coin, start 2, open reach, nine tiles, pause
	input      [10:0] ps2_key,
	input             playing,
	input             turn,         // picture turned: left and right change places for the choice

	output     [22:0] panel1, panel2, // 0-13 A to N, pon, chi, kan, reach, ron, open reach, nine tiles, start 1, start 2
	output reg        coin,
	output      [3:0] mark1, mark2, // letter to mark, 15 none
	output reg        pause
);

reg [15:0] msc = 0;
reg        ms = 0;
reg [22:0] kbd = 0;
reg        kcoin = 0, kpause = 0;
reg        kold = 0, letter = 0;
always @(posedge clk) begin
	kold   <= ps2_key[10];
	letter <= 0;
	if (kold != ps2_key[10]) begin
		case (ps2_key[7:0])
			8'h1C: kbd[0]  <= ps2_key[9];   // A
			8'h32: kbd[1]  <= ps2_key[9];   // B
			8'h21: kbd[2]  <= ps2_key[9];   // C
			8'h23: kbd[3]  <= ps2_key[9];   // D
			8'h24: kbd[4]  <= ps2_key[9];   // E
			8'h2B: kbd[5]  <= ps2_key[9];   // F
			8'h34: kbd[6]  <= ps2_key[9];   // G
			8'h33: kbd[7]  <= ps2_key[9];   // H
			8'h43: kbd[8]  <= ps2_key[9];   // I
			8'h3B: kbd[9]  <= ps2_key[9];   // J
			8'h42: kbd[10] <= ps2_key[9];   // K
			8'h4B: kbd[11] <= ps2_key[9];   // L
			8'h3A: kbd[12] <= ps2_key[9];   // M
			8'h31: kbd[13] <= ps2_key[9];   // N
			8'h11: kbd[14] <= ps2_key[9];   // Alt     pon
			8'h29: kbd[15] <= ps2_key[9];   // Space   chi
			8'h14: kbd[16] <= ps2_key[9];   // Ctrl    kan
			8'h12: kbd[17] <= ps2_key[9];   // Shift   reach
			8'h1A: kbd[18] <= ps2_key[9];   // Z       ron
			8'h44: kbd[19] <= ps2_key[9];   // O       open reach
			8'h46: kbd[20] <= ps2_key[9];   // 9       nine tiles
			8'h16: kbd[21] <= ps2_key[9];   // 1
			8'h1E: kbd[22] <= ps2_key[9];   // 2
			8'h2E: kcoin   <= ps2_key[9];   // 5
			8'h4D: kpause  <= ps2_key[9];   // P
			default: ;
		endcase
		letter <= 1;
	end
end

// The program looks at the panel only once in 16 pictures while it waits, so a short tap would often be lost
reg [22:0] raw1 = 0, raw2 = 0;
always @(posedge clk) begin
	raw1 <= kbd | {joy1[12] | joy2[12], joy1[10] | joy2[10], pad1};
	raw2 <= {2'b00, pad2};
end
tap tap1 (.clk(clk), .ms(ms), .raw(raw1), .out(panel1));
tap tap2 (.clk(clk), .ms(ms), .raw(raw2), .out(panel2));

always @(posedge clk) begin
	ms  <= (msc == MS - 1);
	msc <= (msc == MS - 1) ? 16'd0 : msc + 1'd1;
end

wire [20:0] pad1, pad2;
wire        kletter = letter & |kbd[13:0];
// The letters of player 2 are at the top and run from right to left
stick stick1 (.clk(clk), .ms(ms), .playing(playing), .forget(kletter), .back(turn),  .joy(joy1[14:0]), .pad(pad1), .mark(mark1));
stick stick2 (.clk(clk), .ms(ms), .playing(playing), .forget(1'b0),    .back(~turn), .joy(joy2[14:0]), .pad(pad2), .mark(mark2));

always @(posedge clk) begin
	coin   <= joy1[11] | joy2[11] | kcoin;
	pause  <= joy1[15] | joy2[15] | kpause;
end

endmodule

module stick
(
	input             clk,
	input             ms,
	input             playing,
	input             forget,       // somebody uses the keyboard: no marker
	input             back,
	input      [14:0] joy,
	output     [20:0] pad,
	output      [3:0] mark
);

reg [14:0] j = 0;
reg  [3:0] pos = 4'd13;            // A 0 to N 13
reg  [3:0] held = 4'd13;           // letter that was marked when the button went down
reg        used = 0, tile = 0;
reg  [1:0] dirold = 0;
reg  [8:0] wait_ms = 0;
wire       move = j[0] ^ j[1];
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
assign pad = {j[14], j[13], j[9], j[8], j[7], j[6], j[5], tiles};

endmodule

// Holds a button for at least 0.3 s, or until the next one goes down
module tap
(
	input             clk, ms,
	input      [22:0] raw,
	output reg [22:0] out = 0
);
reg [22:0] old = 0;
reg  [8:0] left = 0;
always @(posedge clk) begin
	old <= raw;
	if (|(raw & ~old)) begin out <= raw; left <= 9'd300; end
	else if (|raw || left == 0) out <= raw;
	if (ms && left != 0 && !(|(raw & ~old))) left <= left - 1'd1;
end
endmodule
