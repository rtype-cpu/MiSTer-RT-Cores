//============================================================================
//  Namco Gee Bee / Warp & Warp sound
//
//  Discrete sound: one "sound" channel gated from the vertical line counter or
//  a 16 bit noise shift register, and on the colour boards a second "music"
//  channel with a programmable divider. Each channel has a level that is set
//  by a write and then decays as a capacitor discharges.
//
//  Behaviour and decay times follow the GPL-2.0+ sound emulation by
//  Juergen Buchmueller (geebee.cpp, warpwarp_a.cpp).
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module sound
(
	input             clk,        // 49.152 MHz
	input             reset,
	input             pause,
	input             colour,     // colour board: other decay times, music channel
	input             fast_v,     // 0: line counter steps at 8 kHz, 1: at 16 kHz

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

// ---------------------------------------------------------------- clocks

reg [7:0] div;
always @(posedge clk) if (!pause) div <= div + 1'd1;

wire ce_192k = !pause && (&div);

// 49.152 MHz / 3072 = 16 kHz, one step per line
reg [12:0] line_div;
wire [12:0] line_max = fast_v ? 13'd3071 : 13'd6143;
wire ce_v = !pause && (line_div >= line_max);
always @(posedge clk) if (!pause) line_div <= ce_v ? 13'd0 : line_div + 1'd1;

// ---------------------------------------------------------------- sound

reg  [6:0] vcnt;
reg [15:0] noise;
wire [6:0] vnext = vcnt + 1'd1;

always @(posedge clk) begin
	if (ce_v) begin
		vcnt <= vnext;
		if (vnext[1:0] == 2'd2) noise <= {noise[14:0], ~(noise[0] ^ noise[10])};
	end
	if (reset | sound_wr) noise <= 0;
end

reg gate;
always @(*) case (sound_l[2:0])
	3'd0: gate = vcnt[2];
	3'd1: gate = vcnt[3];
	3'd2: gate = vcnt[4];
	3'd3: gate = vcnt[5];
	3'd4: gate = ~vcnt[0] & ~vcnt[4];
	3'd5: gate = ~vcnt[1] & ~vcnt[5];
	3'd6: gate = ~vcnt[2] & ~vcnt[6];
	3'd7: gate = noise[15];
endcase

// Clocks per decay step; the level falls by 1/4096 at each step.
wire [12:0] sound_rate = colour ? (sound_l[3] ? 13'd1438 : 13'd2875)
                                : (sound_l[3] ? 13'd211  : 13'd436);
wire [14:0] sound_level;
decay sound_decay (.clk(clk), .reset(reset), .pause(pause), .start(sound_wr), .rate(sound_rate), .level(sound_level));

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

wire music_gate = |(mcnt & ~music2_l[3:0]) | (music2_l[5] & noise[15]);
wire [14:0] music_level;
decay music_decay (.clk(clk), .reset(reset), .pause(pause), .start(music2_wr),
	.rate(music2_l[4] ? 13'd1438 : 13'd4505), .level(music_level));

// ---------------------------------------------------------------- mix

wire [14:0] s = gate       ? sound_level : 15'd0;
wire [14:0] m = music_gate ? music_level : 15'd0;

reg [15:0] mix;
always @(posedge clk) mix <= colour ? ({1'b0, s} + {1'b0, m}) >> 1 : {1'b0, s};

assign audio = mix;

endmodule

// Exponential decay from full level
module decay
(
	input         clk,
	input         reset,
	input         pause,
	input         start,
	input  [12:0] rate,
	output [14:0] level
);

reg [26:0] acc;
reg [12:0] cnt;

assign level = acc[26:12];

always @(posedge clk) begin
	if (!pause) begin
		if (cnt >= rate - 1'd1) begin
			cnt <= 0;
			acc <= acc - {12'd0, acc[26:12]};
		end
		else cnt <= cnt + 1'd1;
	end
	if (start) begin
		acc <= '1;
		cnt <= 0;
	end
	if (reset) acc <= 0;
end

endmodule
