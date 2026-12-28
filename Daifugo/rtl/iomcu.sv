//============================================================================
//  Dai-Fugo: imitation of the 8741 that reads coins and keys
//
//  THE PROGRAM OF THIS CHIP WAS NEVER DUMPED. This is not that program and not
//  made from it. It answers as the main program needs it, seen from both ends:
//
//  Main program      8001 read bit 1: the chip has not taken the last byte yet.
//  (5F39-5F6D,       After the start it writes B0 to 8000, then 10, 41 or 42
//  6B40-6BDB)        (switch: credits for a coin) and 81 to 8001, then 02 to
//                    8000. From then on, once in each picture, it reads 8000
//                    and writes 02 or 04 there: the panel to read next.
//                    The answer: bit 7 one more credit, bits 6-0 number of
//                    the key that is down, 0 for none.
//  Sister chip       The 8741 of a later game of the same maker (Hanaawase) has
//                    the same commands: 0n the longest coin pulse in answers,
//                    4n credits for a coin in slot 1, 8n coins for a credit in
//                    slot 2. It answers with one credit at a time, keeps to a
//                    key until that is let go, and takes 10 to 13 ms to answer.
//
//  A panel is three columns of six keys: 1 to 6, 7 to 12, 12 to 17. Used are 1
//  to 4, 7 to 10 and 12 to 15.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module iomcu
(
	input             clk,
	input             reset,
	input             ce,           // 3 MHz, stands still in a pause
	input             wr,
	input             a0,
	input       [7:0] din,
	output      [7:0] dout,

	input      [15:1] keys1, keys2, // panels by number, active high
	input       [2:1] coin,         // active high
	output reg  [2:1] counter       // coin counters
);

reg [7:0] answer = 0;
reg       busy = 0, ask = 0;
reg [7:0] wait_busy = 0;
reg [15:0] wait_ask = 0;
reg [2:0] want = 0;                 // 2 or 4, which panel
assign dout = a0 ? {6'd0, busy, 1'b0} : answer;

reg [5:0] longest = 0, per_coin = 1, per_credit = 1;
reg [5:0] pulse[1:2];               // answers for which a coin has been there, 63: too long
reg [5:0] slot2 = 1;                // coins to go for the next credit
reg [7:0] credits = 0;
reg [4:0] held = 0;
reg [4:0] cnt1 = 0, cnt2 = 0;

localparam [15:0] ANSWER = 16'd33000;   // 11 ms

wire [15:1] keys = want[2] ? keys2 : keys1;
reg   [4:0] first;                  // lowest number that is down
integer i;
always @(*) begin
	first = 0;
	for (i = 15; i > 0; i = i - 1) if (keys[i]) first = i[4:0];
end
wire        still = held != 0 && keys[held[3:0]];

reg         add1, add2;
wire  [7:0] sum = credits + (add1 ? {2'd0, per_coin} : 8'd0) + ((add2 && slot2 == 1) ? 8'd1 : 8'd0);
always @(*) begin
	add1 = !coin[1] && pulse[1] != 0 && pulse[1] != 6'd63;
	add2 = !coin[2] && pulse[2] != 0 && pulse[2] != 6'd63;
end
function [5:0] longer(input down, input [5:0] n, input [5:0] top);
	longer = !down ? 6'd0 : (n == 6'd63 || (n != 0 && n == top)) ? 6'd63 : n + 1'd1;
endfunction

always @(posedge clk) begin
	if (wr) begin
		busy <= 1; wait_busy <= 0;
		if (a0) case (din[7:6])
			2'b00: longest    <= din[5:0];
			2'b01: per_coin   <= din[5:0];
			2'b10: begin per_credit <= din[5:0]; slot2 <= din[5:0]; end
			default: ;
		endcase
		else if (din[7:4] == 0) begin want <= din[2:0]; wait_ask <= 0; ask <= 1; end
	end
	else if (ce) begin
		if (busy) begin
			wait_busy <= wait_busy + 1'd1;
			if (wait_busy == ((slot2_cmd) ? 8'd145 : 8'd112)) busy <= 0;
		end
		if (ask) wait_ask <= wait_ask + 1'd1;
		if (ask && wait_ask == ANSWER) begin
			ask <= 0;
			answer <= {sum != 0, 2'd0, want[2:1] == 0 ? 5'd0 : still ? held : held == 0 ? first : 5'd0};
			held    <= still ? held : held == 0 ? first : 5'd0;
			credits <= sum - (sum != 0);
			pulse[1] <= longer(coin[1], pulse[1], longest);
			pulse[2] <= longer(coin[2], pulse[2], longest);
			if (add2) slot2 <= (slot2 == 1) ? per_credit : slot2 - 1'd1;
			cnt1 <= add1 ? 5'd16 : cnt1 - (cnt1 != 0);
			cnt2 <= add2 ? 5'd16 : cnt2 - (cnt2 != 0);
		end
	end
	counter <= {cnt2 != 0, cnt1 != 0};
	if (reset) begin
		busy <= 0; ask <= 0; answer <= 0; credits <= 0; held <= 0; pulse[1] <= 0; pulse[2] <= 0;
		longest <= 0; per_coin <= 1; per_credit <= 1; slot2 <= 1; cnt1 <= 0; cnt2 <= 0; want <= 0;
	end
end
reg slot2_cmd = 0;
always @(posedge clk) if (wr) slot2_cmd <= a0 & din[7];

endmodule
