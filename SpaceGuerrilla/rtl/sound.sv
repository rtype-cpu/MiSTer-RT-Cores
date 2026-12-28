//============================================================================
//  Sound of Space Guerrilla: AN APPROXIMATION
//
//  No drawing of the sound boards (OEC-5 and IOC2-A) and no recording is known.
//  Only the parts are: an SN76477, a noise shift register (4006 and 4030),
//  555 timers and a 7493 counter. When each sound is switched is read from the
//  program, how it sounds is made up here in the manner of those parts.
//
//    sound1 (9405)  0 extra life (MAME does not know it), 1 player hit, 2 shot, 3 boss (SN76477)
//    sound2 (9406)  0 always on, 4 on during a game
//    sound3 (9407)  0 swarm, 1 rocket, 2 alien hit, 3 dive bomb
//
//  Shot and alien hit are short low pulses, the sound starts when they end. The
//  bits of the boss, the swarm and the rocket stay high for as long as these are on
//  the screen, the one of the extra life for 50 pictures, and the swarm's goes low exactly when the boss' goes high. So they
//  are taken to switch sounds that last (MAME plays one short sample each).
//  At power-on the program sets the resting levels, which look like the start of
//  three sounds. Sounds therefore only start while sound2 bit 4 is high.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound #(parameter [2:0] STEP = 3'd1)
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	input       [7:0] sound1,
	input       [7:0] sound2,
	input       [7:0] sound3,
	output     [15:0] audio         // signed
);

`include "sound_values.svh"

reg [5:0] div = 0;
wire cen = (div == 0) & ~pause;     // 1 MHz
always @(posedge clk) div <= (div == 6'd40 - STEP) ? 6'd0 : div + STEP;
reg [9:0] ms = 0;
wire tick = cen & (ms == 0);        // 1.024 ms
always @(posedge clk) if (cen) ms <= ms + 1'd1;

wire game = sound2[4];
reg [7:0] old1 = 0, old3 = 0;
always @(posedge clk) begin old1 <= sound1; old3 <= sound3; end
wire [7:0] start1 = sound1 & ~old1 & {8{game}};
wire [7:0] start3 = sound3 & ~old3 & {8{game}};

wire signed [15:0] extra, death, shot, begins, swarm, rocket, hit, crack, dive, boss;

//    noise, first and last pitch in Hz, how fast it changes and fades (2^n ms), rises, filter
fx #(.NOISE(1), .F0(7000), .F1(900),  .FS(8), .ES(9), .LP(7)) u_death  (.clk, .cen, .tick, .reset, .start(start1[1]), .gate(1'b0), .out(death));
fx #(.NOISE(0), .F0(1900), .F1(220),  .FS(6), .ES(7), .LP(5)) u_shot   (.clk, .cen, .tick, .reset, .start(start1[2]), .gate(1'b0), .out(shot));
fx #(.NOISE(0), .F0(140),  .F1(900),  .FS(9), .ES(8), .LP(6)) u_begins (.clk, .cen, .tick, .reset, .start(start3[0]), .gate(1'b0), .out(begins));
fx #(.NOISE(1), .F0(2500), .F1(12000),.FS(10),.ES(5), .AS(7), .LP(7)) u_rocket (.clk, .cen, .tick, .reset, .start(1'b0), .gate(sound3[1] & game), .out(rocket));
fx #(.NOISE(0), .F0(800),  .F1(110),  .FS(5), .ES(6), .LP(6)) u_hit    (.clk, .cen, .tick, .reset, .start(start3[2]), .gate(1'b0), .out(hit));
fx #(.NOISE(1), .F0(9000), .F1(2500), .FS(6), .ES(6), .LP(6)) u_crack  (.clk, .cen, .tick, .reset, .start(start3[2]), .gate(1'b0), .out(crack));
fx #(.NOISE(0), .F0(2600), .F1(300),  .FS(9), .ES(10),.LP(6)) u_dive   (.clk, .cen, .tick, .reset, .start(start3[3]), .gate(1'b0), .out(dive));

// Extra life: a tone that is switched on and off, about 6 times in the 50 pictures
reg [6:0] chime = 0;
always @(posedge clk) if (reset || !sound1[0]) chime <= 0; else if (tick) chime <= chime + 1'd1;
fx #(.NOISE(0), .F0(1200), .F1(1200), .FS(1), .ES(4), .AS(2), .LP(6)) u_extra (.clk, .cen, .tick, .reset, .start(1'b0),
	.gate(sound1[0] & game & ~chime[6]), .out(extra));

// Swarm: a low tone that pulses about four times a second
reg [7:0] beat = 0;
always @(posedge clk) if (reset || !sound3[0]) beat <= 0; else if (tick) beat <= beat + 1'd1;
fx #(.NOISE(0), .F0(92), .F1(92), .FS(1), .ES(5), .AS(4), .LP(8)) u_swarm (.clk, .cen, .tick, .reset, .start(1'b0),
	.gate(sound3[0] & game & ~beat[7]), .out(swarm));

// Boss: a pitch that goes up and down five times a second. The values are those that
// MAME borrows from another game.
sn76477 #(
	.OS_UP(0), .SLF_UP(BOSS_SLF), .SLF_DOWN(BOSS_SLF), .VCO_STEP(BOSS_VCO_STEP), .VCO_SWING(BOSS_VCO_SWING),
	.NOISE_STEP(0), .NF_RATE(0), .AD_UP(BOSS_ATTACK), .AD_DOWN(BOSS_ATTACK), .LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
u_boss (.clk(clk), .cen(cen), .reset(reset), .start(1'b0), .enable(sound1[3]), .vco_slf(1'b1), .vco_volts(32'd0),
	.mixer(3'd0), .envelope(2'd2), .out(boss));

// Loudness in sixteenths, a choice of this core: the sounds that last are the quiet ones.
reg signed [23:0] weighted;
reg signed [19:0] sum;
always @(posedge clk) begin
	weighted <= 24'(death) * 5'sd10 + 24'(shot) * 5'sd9 + 24'(begins) * 5'sd5 + 24'(swarm) * 5'sd2 + 24'(rocket) * 5'sd5
		+ 24'(hit) * 5'sd4 + 24'(crack) * 5'sd4 + 24'(dive) * 5'sd9 + 24'(boss) * 5'sd11 + 24'(extra) * 5'sd5;
	sum <= 20'(weighted >>> 4);
end
// About 5 kHz low pass, then the coupling of the amplifier, 20 Hz.
reg signed [24:0] smooth = 0;
always @(posedge clk) if (cen) smooth <= smooth + 25'(sum) - (smooth >>> 5);
wire signed [19:0] mixed = 20'(smooth >>> 5);
reg signed [32:0] level = 0;
wire signed [20:0] ac = 21'(mixed) - 21'(level >>> 13);
always @(posedge clk) if (cen) level <= level + 33'(ac);

assign audio = pause ? 16'd0 : (ac > 21'sd32767) ? 16'h7FFF : (ac < -21'sd32768) ? 16'h8000 : ac[15:0];

endmodule

// One sound: a square wave or a shift register noise, with a pitch that moves from F0 to F1, a
// loudness that jumps up at start and fades, or rises and stays as long as gate is high, and a filter.
module fx #(parameter NOISE = 0, F0 = 1000, F1 = 1000, FS = 8, ES = 8, AS = 1, LP = 5)
(
	input                    clk,
	input                    cen,       // 1 MHz
	input                    tick,      // 1.024 ms
	input                    reset,
	input                    start,
	input                    gate,
	output reg signed [15:0] out
);

localparam signed [31:0] P0 = F0 * 4295, P1 = F1 * 4295;     // 2^32 / 1 MHz

reg signed [31:0] pitch = 0;
reg        [32:0] phase = 0;
reg        [23:0] env = 0;
reg        [16:0] noise = 17'h1FFFF;
reg               gate_old = 0;
wire signed [31:0] way = P1 - pitch;
wire bit_out = NOISE ? noise[0] : phase[31];
wire signed [15:0] now = bit_out ? {1'b0, env[23:9]} : -{1'b0, env[23:9]};
reg signed [31:0] filter = 0;

always @(posedge clk) begin
	gate_old <= gate;
	if (cen) begin
		phase <= {1'b0, phase[31:0]} + {1'b0, pitch};
		if (phase[32]) noise <= {noise[0] ^ noise[3], noise[16:1]};
		filter <= filter + 32'(now) - (filter >>> LP);
		out <= 16'(filter >>> LP);
	end
	if (tick) begin
		pitch <= pitch + (way >>> FS);
		if (gate) env <= env + ((24'hFFFFFF - env) >> AS);
		else      env <= (env[23:ES] == 0) ? 24'd0 : env - (env >> ES);
	end
	if (start) begin env <= 24'hFFFFFF; pitch <= P0; end
	if (gate & ~gate_old) pitch <= P0;
	if (reset) begin env <= 0; pitch <= P0; phase <= 0; noise <= 17'h1FFFF; filter <= 0; out <= 0; end
end

endmodule
