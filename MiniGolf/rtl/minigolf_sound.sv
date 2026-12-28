//============================================================================
//  Mini Golf: sound
//
//  From the program: the fanfare. It switches bit 4 of the latch at 0060 up and
//  down in a counted loop, so pitch and tempo are those of the board; loudness and
//  filter are not known.
//
//  GUESSED, off unless chosen: the short sounds. The program writes one byte to
//  0024 for each: 08 coin, 76 stroke, 7x bounce, 08 18 28 .. time is running out, FA
//  water. No circuit is known. Here the high digit is the pitch, the low digit the
//  loudness, which fades by one each picture.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module minigolf_sound
(
	input             clk,
	input             reset,
	input             ce,          // 6.048 MHz
	input             frame,
	input             mute,
	input             tune_on,
	input             guess_on,
	input             speaker,
	input             snd_wr,
	input       [7:0] snd_data,
	output reg signed [15:0] audio
);

reg  [3:0] pitch = 0, vol = 0;
reg [13:0] cnt = 0;
reg        sq = 0;
// half a period in dots: 280 Hz for digit 0, 60 Hz more for each step up
reg [13:0] half;
always_comb case (pitch)
	 0: half = 14'd10800;  1: half = 14'd8894;  2: half = 14'd7560;  3: half = 14'd6574;
	 4: half = 14'd5815;   5: half = 14'd5214;  6: half = 14'd4725;  7: half = 14'd4320;
	 8: half = 14'd3979;   9: half = 14'd3687; 10: half = 14'd3436; 11: half = 14'd3217;
	12: half = 14'd3024;  13: half = 14'd2853; 14: half = 14'd2700; 15: half = 14'd2563;
endcase

always @(posedge clk) begin
	if (ce) begin
		if (cnt == 0) begin cnt <= half; sq <= ~sq; end else cnt <= cnt - 1'd1;
	end
	if (frame && vol != 0) vol <= vol - 1'd1;
	if (snd_wr) begin {pitch, vol} <= snd_data; end
	if (reset) vol <= 0;
end

wire signed [15:0] s_tune  = (tune_on && speaker) ? 16'sd12000 : 16'sd0;
wire signed [15:0] s_guess = (guess_on && sq) ? $signed({3'd0, vol, 9'd0}) : 16'sd0;

// The capacitor to the amplifier: high-pass at about 15 Hz, so a resting level is silent
reg signed [31:0] dc = 0;
reg         [4:0] pre = 0;
wire signed [16:0] ac = $signed({s_tune[15], s_tune}) + $signed({s_guess[15], s_guess}) - $signed({dc[31], dc[31:16]});
always @(posedge clk) begin
	if (ce) begin pre <= pre + 1'd1; if (pre == 0) dc <= dc + (ac <<< 5); end
	audio <= mute ? 16'sd0 : ac[15:0];
	if (reset) dc <= 0;
end

endmodule
