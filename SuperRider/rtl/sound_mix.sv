//============================================================================
//  Super Rider, output of the two AY-3-8910
//
//  A tone with period 0 is a tone of 96 kHz, and the game leaves channels at
//  it. Nobody hears it, but it would fold back when the sound is sampled at
//  48 kHz. So the output is the average of the last 32 clocks of the chips, one
//  sample at 48 kHz: 48 kHz and its multiples are gone, 3 kHz loses 0.06 dB
//  and 10 kHz 0.6 dB.
//  The amplifier is coupled through capacitors: a 7 Hz high pass centres the
//  level.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_mix
(
	input         clk,
	input         cen,              // 1.536 MHz
	input         mute,
	input   [9:0] a, b,
	output [15:0] audio             // signed
);

wire [10:0] sum = {1'b0, a} + {1'b0, b};
reg  [10:0] last[32];
reg   [4:0] n = 0;
reg  [15:0] total = 0;
integer i;
initial for (i = 0; i < 32; i = i + 1) last[i] = 0;

always @(posedge clk) if (cen) begin
	n       <= n + 1'd1;
	last[n] <= sum;
	total   <= total + sum - last[n];
end

wire signed [16:0] raw = $signed({2'b00, total[15:1]});     // 16 times the average
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (cen) level <= level + ac;
assign audio = mute ? 16'd0 : ac[15:0];

endmodule
