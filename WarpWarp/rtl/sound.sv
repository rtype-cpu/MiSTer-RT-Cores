//============================================================================
//  Namco Gee Bee / Warp & Warp sound
//
//  Discrete sound: one "sound" channel gated from the video line counter or a
//  16 bit noise shift register, and on the colour boards a second "music"
//  channel with a programmable divider. Each channel has a capacitor that is
//  charged by a write, held for 11 ms and then discharges through resistors.
//
//  Drawn from the schematics of Warp & Warp (Rock-Ola, sheets 2 and 4) and of
//  Gee Bee (Gremlin 825-0001, sheet 7). Registers as in the GPL-2.0+ sound
//  emulation by Juergen Buchmueller (geebee.cpp, warpwarp_a.cpp).
//
//  Not from the drawings: 0.5 V for the diodes D18 and D19 and 10k for the volume
//  control of a Gee Bee cabinet are typical values.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

// The line counter steps once per line, 16 kHz, from the schematics (Warp & Warp sheet 2, Gee
// Bee sheet 8); this differs from MAME, which steps it at 8 kHz, an octave lower.
//
// The noise feedback comes from bits 1 and 15, 74164 QA and QG, in the schematics (Warp & Warp
// sheet 4, Gee Bee sheet 9); this differs from MAME, which has bits 1 and 11.
//
// A 74153 scans the four music counter bits, so the level has five steps, from the schematics
// (Warp & Warp sheet 4); this differs from MAME, which has on and off.
//
// The decays come from the resistors and capacitors in the schematics (Warp & Warp sheet 4,
// Gee Bee sheet 7); this differs from MAME, which has other times.
//
// Music goes through 47k and sound through 100k, from the schematics (Warp & Warp sheet 4);
// this differs from MAME, which mixes them equally.
module sound
(
	input             clk,        // 49.152 MHz
	input             reset,
	input             pause,
	input             colour,     // colour board: music channel, other tone gates
	input             loud,       // colour board: twice the level
	input       [6:0] line,       // 1V to 64V of the board's line counter

	input             sound_wr,
	input             music1_wr,
	input             music2_wr,
	input       [7:0] din,

	output     [15:0] audio       // signed, 0 to +32767
);

reg [3:0] sound_l;
reg [5:0] music1_l, music2_l;

always @(posedge clk) begin
	if (reset) begin
		sound_l  <= 0;
		music1_l <= 0;
		music2_l <= 0;
	end
	else begin
		if (sound_wr)  sound_l  <= din[3:0];
		if (music1_wr) music1_l <= din[5:0];
		if (music2_wr) music2_l <= din[5:0];
	end
end

reg [7:0] div;
always @(posedge clk) if (!pause) div <= div + 1'd1;
wire ce_192k = !pause && (&div);     // 16H of the video circuit

// ---------------------------------------------------------------- sound

reg  [6:0] vcnt;
reg [15:0] noise;

always @(posedge clk) begin
	if (!pause) begin
		vcnt <= line;
		if (line[1] & ~vcnt[1]) noise <= {noise[14:0], ~(noise[0] ^ noise[14])};
	end
	if (reset | sound_wr) noise <= 0;
end

// 74151; its inverted output drives the switch. The three tones come from
// 7402 gates on Gee Bee and from 7408 gates on Warp & Warp.
wire [2:0] tone = colour ? vcnt[2:0] & vcnt[6:4] : ~(vcnt[2:0] | vcnt[6:4]);
wire [7:0] pick = {noise[15], tone, vcnt[5:2]};
wire       gate = ~pick[sound_l[2:0]];

// Discharge per 192 kHz step in 1/2^24. 1 uF: 22k with bit 3 set, 100k and the
// 10k volume control while the tone switch is on.
wire [14:0] sound_level;
decay sound_decay (.clk(clk), .reset(reset), .ce(ce_192k), .start(sound_wr),
	.rate((sound_l[3] ? 13'd3971 : 13'd0) + (gate ? 13'd794 : 13'd0)), .level(sound_level));

// ---------------------------------------------------------------- music

reg [5:0] mdiv;
reg [1:0] mdiv4;
reg [3:0] mcnt;

always @(posedge clk) if (ce_192k) begin
	// counts from the latched value up to 63
	if (&mdiv) begin
		mdiv  <= music1_l;
		mdiv4 <= mdiv4 + 1'd1;
		if (&mdiv4) mcnt <= mcnt + 1'd1;
	end
	else mdiv <= mdiv + 1'd1;
end

wire [3:0] mbits = mcnt & ~music2_l[3:0];
wire [2:0] quarters = (music2_l[5] & noise[15]) ? 3'd4 : 3'(mbits[0]) + 3'(mbits[1]) + 3'(mbits[2]) + 3'(mbits[3]);

// 10 uF: 47k, 22k as well with bit 4 set, 47k and the 10k volume control while the switch is on
reg [12:0] music_rate;
always @(posedge clk) music_rate <= 13'd186 + (music2_l[4] ? 13'd397 : 13'd0) + 13'd38 * quarters;
wire [14:0] music_level;
decay music_decay (.clk(clk), .reset(reset), .ce(ce_192k), .start(music2_wr), .rate(music_rate), .level(music_level));

// ---------------------------------------------------------------- mix

// The diodes behind the switches of the colour boards take 0.5 of the 3.2 V.
localparam [14:0] DIODE = 15'd5120;
wire [14:0] s_d = (sound_level > DIODE) ? sound_level - DIODE : 15'd0;
wire [14:0] m_d = (music_level > DIODE) ? music_level - DIODE : 15'd0;

// 47k and 100k, full scale with both at their highest level: 206/256 and 97/256.
// Gee Bee has one channel and nothing to mix. How loud its board is next to Warp &
// Warp depends on the volume control; 9/16 makes the games about equally loud.
// Bomb Bee and Cutie Q mostly use the quieter channel, so they get twice the level,
// as if their volume control was turned up. Only the burst at power-on is limited.
wire [14:0] s_bw = 15'(sound_level[14:1]) + 15'(sound_level[14:4]);
reg [14:0] mix, out;
reg [17:0] m_q;
reg [22:0] sum;
always @(posedge clk) begin
	m_q <= m_d * quarters;
	sum <= m_q[16:2] * 8'd206 + (gate ? s_d * 7'd97 : 22'd0);
	mix <= colour ? (loud ? (sum[22] ? 15'd32767 : sum[21:7]) : sum[22:8]) : gate ? s_bw : 15'd0;
	// 2.2 nF, or 1 nF on Gee Bee, across the volume control
	if (ce_192k) out <= colour ? out + 15'(($signed({1'b0, mix}) - $signed({1'b0, out})) >>> 2)
	                           : out + 15'(($signed({1'b0, mix}) - $signed({1'b0, out})) >>> 1);
	if (reset) out <= 0;
end

assign audio = {1'b0, out};

endmodule

// A capacitor: full for 11 ms after a write (10k and 1 uF at a 555), then an
// exponential decay. Writes during the 11 ms don't make them longer.
module decay
(
	input         clk,
	input         reset,
	input         ce,
	input         start,
	input  [12:0] rate,          // per step, in 1/2^24
	output [14:0] level
);

reg [31:0] acc;
reg [11:0] hold;
reg [32:0] loss;

assign level = acc[31:17];

always @(posedge clk) begin
	loss <= acc[31:12] * rate;    // 20 bits x 13 bits, in 1/2^12 of acc's steps
	if (ce) begin
		if (hold != 0) hold <= hold - 1'd1;
		else acc <= acc - {11'd0, loss[32:12]};
	end
	if (start && hold == 0) begin
		acc  <= '1;
		hold <= 12'd2112;
	end
	if (reset) begin acc <= 0; hold <= 0; end
end

endmodule
