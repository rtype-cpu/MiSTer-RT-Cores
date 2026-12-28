//============================================================================
//  Dai-Fugo: joysticks and keyboard to the two card panels
//
//  A panel has eight keys for the cards, A to H, and Yes, No / Pass, and the
//  first one also the two start keys. With a stick, left and right choose one
//  of the letters that are in the picture, which is then shown inverted, and
//  one button plays that card.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
#(parameter MS = 48000)            // clocks of a millisecond
(
	input             clk,
	input             stop,         // the game stands still: time stops for the coins and keys too
	input      [11:0] joy1, joy2,   // right, left, down, up, 4 play card, 5 yes, 6 no / pass, 7 start 1, 8 start 2, 9 coin 1, 10 coin 2, 11 pause
	input      [10:0] ps2_key,
	input       [7:0] cards1, cards2, // letters in the picture

	output     [15:1] keys1, keys2, // panels by number
	output      [2:1] coin,
	output      [3:0] mark1, mark2, // letter to mark, 0 none
	output reg        pause
);

reg [7:0] kcard = 0;
reg       kyes = 0, kno = 0, kpause = 0, kold = 0, typed = 0;
reg [1:0] kstart = 0, kcoin = 0;
always @(posedge clk) begin
	kold  <= ps2_key[10];
	typed <= 0;
	if (kold != ps2_key[10]) begin
		case (ps2_key[7:0])
			8'h1C: {typed, kcard[0]} <= {1'b1, ps2_key[9]};   // A to H, M and N as in MAME
			8'h32: {typed, kcard[1]} <= {1'b1, ps2_key[9]};
			8'h21: {typed, kcard[2]} <= {1'b1, ps2_key[9]};
			8'h23: {typed, kcard[3]} <= {1'b1, ps2_key[9]};
			8'h24: {typed, kcard[4]} <= {1'b1, ps2_key[9]};
			8'h2B: {typed, kcard[5]} <= {1'b1, ps2_key[9]};
			8'h34: {typed, kcard[6]} <= {1'b1, ps2_key[9]};
			8'h33: {typed, kcard[7]} <= {1'b1, ps2_key[9]};
			8'h3A: kyes      <= ps2_key[9];  // M
			8'h31: kno       <= ps2_key[9];  // N
			8'h16: kstart[0] <= ps2_key[9];  // 1
			8'h1E: kstart[1] <= ps2_key[9];  // 2
			8'h2E: kcoin[0]  <= ps2_key[9];  // 5
			8'h36: kcoin[1]  <= ps2_key[9];  // 6
			8'h4D: kpause    <= ps2_key[9];  // P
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

wire [7:0] card1, card2;
stick stick1 (.clk(clk), .ms(ms), .forget(typed), .back(1'b0), .joy(joy1[4:0]), .cards(cards1), .card(card1), .mark(mark1));
stick stick2 (.clk(clk), .ms(ms), .forget(1'b0),  .back(1'b1), .joy(joy2[4:0]), .cards(cards2), .card(card2), .mark(mark2));

wire [11:0] any = joy1 | joy2;
panel panel1 (.clk(clk), .ms(ms & ~stop), .card(card1 | kcard), .yes(joy1[5] | kyes), .no(joy1[6] | kno), .start(any[8:7] | kstart), .keys(keys1));
panel panel2 (.clk(clk), .ms(ms & ~stop), .card(card2),         .yes(joy2[5]),        .no(joy2[6]),       .start(2'b00),            .keys(keys2));
slot slot1 (.clk(clk), .ms(ms), .stop(stop), .in(any[9]  | kcoin[0]), .coin(coin[1]));
slot slot2 (.clk(clk), .ms(ms), .stop(stop), .in(any[10] | kcoin[1]), .coin(coin[2]));
always @(posedge clk) pause <= any[11] | kpause;

endmodule

// The game looks at a panel once in a picture: every touch is held for at least 40 ms
module panel
(
	input             clk, ms,
	input       [7:0] card,
	input             yes, no,
	input       [1:0] start,
	output reg [15:1] keys
);
wire [15:1] now = {no, yes, start[1], start[0], 1'b0, card[6], card[5], card[7], card[4], 2'b00, card[3:0]};
reg  [15:1] seen = 0, last = 0;
reg   [5:0] t = 0;
always @(posedge clk) begin
	seen <= seen | now;
	if (ms) begin
		t <= (t == 39) ? 6'd0 : t + 1'd1;
		if (t == 39) begin last <= seen; seen <= now; end
	end
	keys <= now | seen | last;
end
endmodule

// The 8741 throws coins away that stay too long. A button gives one coin of 0.1 s, however long it is held
module slot
(
	input      clk, ms, stop, in,
	output reg coin
);
reg [4:0] still = 0;                // a coin counts after 5 ms, and the button must be free for 20 ms before the next
reg       old = 0;
reg [7:0] todo = 0;                // coins that wait, up to 255 in a long pause
reg [7:0] t = 0;
initial coin = 0;
wire      add = ms && in && !old && still == 4;
wire      go  = ms && !stop && t == 0 && todo != 0;
always @(posedge clk) begin
	if (ms) begin
		if (in == old) still <= 0;
		else if (still == (in ? 5'd4 : 5'd19)) begin old <= in; still <= 0; end
		else still <= still + 1'd1;
		if (!stop) t <= go ? 8'd200 : t - (t != 0);
	end
	todo <= todo + (add && todo != 255) - go;
	coin <= t > 100;
end
endmodule

module stick
(
	input             clk,
	input             ms,
	input             forget,       // somebody uses the keyboard: no marker
	input             back,         // the player's cards are at the far side: left and right change places
	input       [4:0] joy,
	input       [7:0] cards,
	output reg  [7:0] card,
	output      [3:0] mark
);

reg  [4:0] j = 0;
reg  [2:0] pos = 0;                // card A to H
reg  [8:0] wait_ms = 0;
reg [15:0] seen = 0;               // the marker goes away 60 s after the last use
reg  [1:0] dirold = 0;
reg        old = 0;
wire       move = j[0] ^ j[1];
wire       step = move && (dirold != j[1:0] || !wait_ms);
wire       next = j[0] ^ back;

// Next letter that is in the picture, in both directions and round
function [2:0] find(input [7:0] c, input [2:0] p, input up);
	integer i;
	reg [2:0] q;
	begin
		find = p;
		for (i = 7; i > 0; i = i - 1) begin
			q = up ? p + i[2:0] : p - i[2:0];
			if (c[q]) find = q;
		end
	end
endfunction

initial card = 0;
always @(posedge clk) begin
	if (ms) begin                   // once a millisecond is slow enough for bouncing contacts of a stick
		j   <= joy;
		old <= j[4];
		if (!j[4]) card <= 0;
		else if (!old && seen != 0 && cards[pos]) card <= 8'd1 << pos;
		seen   <= (move | j[4]) ? 16'd60000 : seen ? seen - 1'd1 : 16'd0;
		dirold <= move ? j[1:0] : 2'd0;
		if (!move) wait_ms <= 9'd350;
		else wait_ms <= (dirold != j[1:0]) ? 9'd350 : wait_ms ? wait_ms - 1'd1 : 9'd130;
		// the first touch only shows the marker
		if (step && seen != 0) pos <= find(cards, pos, next);
		else if (!cards[pos] && cards != 0 && !j[4]) pos <= find(cards, pos, 1'b0);
	end
	if (forget) seen <= 0;
end

assign mark = (seen != 0 && cards[pos]) ? pos + 4'd1 : 4'd0;

endmodule
