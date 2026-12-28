//============================================================================
//  Safari Rally sound: one SN76477
//
//  THE WIRING IS A GUESS. No drawing, manual or recording was at hand, only
//  the bytes that the program writes to 3000. What speaks for each guess:
//
//  bits 0-4  resistors at the VCO (pin 18), each half of the one before, so the
//            tone is proportional to the number. The program counts these five
//            bits down from 1F to 00 for a falling tone, plays tunes with
//            neighbours (12-15, a step is close to a semitone there), and uses
//            00 for silence: without a resistor the VCO stands still.
//  bit 6     mixer A and B: noise instead of VCO alone goes through while the
//            VCO output is high. Used while the car steers (5F), for one of the
//            two big animals (53-55), and for the crash.
//  bit 7     envelope: one-shot with decay instead of steady. Its start also
//            triggers the one-shot. Only the crash uses it: 95, then C0 (noise,
//            the VCO stands still), then DC to C4, and C4 stays for seconds
//            without a write of 00, so the sound must have died away by itself.
//  bit 5     never set.
//
//  How the chip works (thresholds, mixer and envelope modes) follows MAME's
//  sn76477.cpp (BSD-3-Clause, Zsolt Vasvari). All frequencies and times are
//  guesses too.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound #(parameter CLK_HZ = 44_000_000)
(
	input             clk,
	input             reset,
	input             pause,
	input       [7:0] data,
	output reg [15:0] audio      // signed
);

localparam integer RATE       = 1_000_000;         // steps per second
localparam integer VCO_STEP   = 40;                // Hz for each count of bits 0-4
localparam integer NOISE_HZ   = 12_000;            // noise generator
localparam integer FILTER_HZ  = 2_000;             // noise filter: full swings per second
localparam integer ONESHOT_MS = 900;
localparam integer DECAY_MS   = 1100;

localparam [23:0] VCO_INC    = (longint'(VCO_STEP) <<< 24) / RATE;
localparam [23:0] NOISE_INC  = (longint'(NOISE_HZ) <<< 24) / RATE;
localparam [16:0] FILTER_INC = (longint'(2 * FILTER_HZ) <<< 16) / RATE;
localparam [20:0] SHOT_LEN   = ONESHOT_MS * (RATE / 1000);
localparam integer DECAY_DIV = DECAY_MS * (RATE / 1000) / 256;

// ---------------------------------------------------------------- 1 MHz steps

reg [6:0] div = 0;
reg       step = 0;
always @(posedge clk) begin
	step <= 0;
	if (!pause) begin
		div <= div + 1'd1;
		if (div == CLK_HZ / RATE - 1) begin div <= 0; step <= 1; end
	end
end

// ---------------------------------------------------------------- VCO

reg  [23:0] vco = 0;
wire        vco_out = ~vco[23];
always @(posedge clk) begin
	if (step) begin
		if (data[4:0] != 0) vco <= vco + VCO_INC * data[4:0];
		else                vco <= 0;               // stands still, output high
	end
	if (reset) vco <= 0;
end

// ---------------------------------------------------------------- noise and its filter

reg [24:0] noise_acc = 0;
reg [16:0] lfsr = 17'h1FFFF;
reg [16:0] ncap = 0;                 // filter capacitor, 10000 is 5 V
reg        noise = 0;
always @(posedge clk) if (step) begin
	noise_acc <= {1'b0, noise_acc[23:0]} + NOISE_INC;
	if (noise_acc[24]) lfsr <= {lfsr[15:0], lfsr[16] ^ lfsr[13]};
	if (lfsr[0]) ncap <= (ncap + FILTER_INC > 17'h10000) ? 17'h10000 : ncap + FILTER_INC;
	else         ncap <= (ncap < FILTER_INC) ? 17'd0 : ncap - FILTER_INC;
	if      (ncap > 17'd43909) noise <= 0;         // 3.35 V
	else if (ncap < 17'd9699)  noise <= 1;         // 0.74 V
end

// ---------------------------------------------------------------- one-shot and envelope

reg        b7_old = 0;
reg [20:0] shot = 0;
reg  [8:0] env = 9'd256;             // 256 is full
reg [12:0] env_div = 0;
always @(posedge clk) begin
	if (step) begin
		b7_old <= data[7];
		if (data[7] & ~b7_old) shot <= SHOT_LEN;
		else if (shot != 0)    shot <= shot - 1'd1;

		if (!data[7] || shot != 0) begin env <= 9'd256; env_div <= 0; end
		else if (env_div == DECAY_DIV - 1) begin
			env_div <= 0;
			if (env != 0) env <= env - 1'd1;
		end
		else env_div <= env_div + 1'd1;
	end
	if (reset) begin b7_old <= 0; shot <= 0; env <= 9'd256; end
end

// ---------------------------------------------------------------- output

wire mix = vco_out & (noise | ~data[6]);
reg  signed [10:0] chip = 0;         // the pin, +-256
always @(posedge clk) if (step) chip <= mix ? $signed({2'b00, env}) : -$signed({2'b00, env});

// Coupling capacitor (about 20 Hz), then a low-pass for the edges (about 5 kHz)
reg signed [31:0] dc = 0, lp = 0;
wire signed [31:0] in = $signed({chip, 21'd0}) >>> 3;    // full scale +-2^26
always @(posedge clk) begin
	if (step) begin
		dc <= dc + ((in - dc) >>> 13);
		lp <= lp + ((in - dc - lp) >>> 5);
	end
	if (reset) begin dc <= 0; lp <= 0; end
	audio <= lp[28:13];                                  // +-2^13, twice that at most
end

endmodule
