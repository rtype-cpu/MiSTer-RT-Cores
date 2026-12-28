//============================================================================
//  Sound of the SIV-01 board: SN76477 chips, switched by three ports
//
//    port 1 (3000)  7 sound on, 5 invader movement, 2 one sweep instead of a steady one
//    port 2 (3400)  0 ship movement, 1 danger warning, 2 invader hit, 3 planet explosion
//    port 3 (3800)  shot, 6 fixed pitch
//
//  Every write with one of the bits 0-3 of port 2 set starts that sound, and
//  every write to port 3 starts the shot. The sound test of Dai 3 Wakusei
//  writes the same value twice to play a sound twice. The Warp-1 bootleg turns
//  these four bits around: they are 1 at rest and go to 0 for a few screens, with
//  other writes in between, so there a sound starts when its bit falls.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound #(parameter [2:0] STEP = 3'd1)
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	input             bootleg,      // bits 0-3 of port 2 start a sound when they fall
	input       [7:0] port1,
	input       [7:0] port2,
	input       [7:0] port3,
	input             port2_wr,     // one clock, with the new value in the port
	input             port3_wr,
	output     [15:0] audio         // signed
);

`include "sound_values.svh"

reg [5:0] div = 0;
wire cen = (div == 0) & ~pause;     // 1 MHz
always @(posedge clk) div <= (div == 6'd40 - STEP) ? 6'd0 : div + STEP;

reg  [3:0] port2_old;
always @(posedge clk) begin
	if (reset) port2_old <= 0;
	else if (port2_wr) port2_old <= port2[3:0];
end
wire [3:0] start2 = (bootleg ? ~port2[3:0] & port2_old : port2[3:0]) & {4{port2_wr}};
reg march_old;
always @(posedge clk) march_old <= port1[5];
wire march_start = port1[5] & ~march_old;

// The pitch of the hit sound falls while a capacitor charges. The sound ends
// at a fixed voltage. A second hit soon after starts lower, because the
// capacitor needs about a second to empty.
reg [31:0] hit_volts;
reg        hit_on;
reg  [6:0] hit_div;                  // 100 us
wire [31:0] to_goal = HIT_GOAL - hit_volts, to_rest = hit_volts - HIT_REST;
always @(posedge clk) begin
	if (reset) begin
		hit_volts <= HIT_REST; hit_on <= 0; hit_div <= 0;
	end
	else begin
		if (cen) begin
			hit_div <= (hit_div == 7'd99) ? 7'd0 : hit_div + 1'd1;
			if (hit_div == 0) begin
				if (!hit_on) hit_volts <= hit_volts - (to_rest >> 13) - (to_rest >> 14);
				else if (hit_volts >= HIT_STOP) hit_on <= 0;
				else hit_volts <= hit_volts + (to_goal >> 14);
			end
		end
		if (start2[2]) hit_on <= 1;
	end
end

wire signed [15:0] out[6];

// Ship movement
sn76477 #(
	.OS_UP(SHIP_OS_UP), .SLF_UP(SHIP_SLF_UP), .SLF_DOWN(SHIP_SLF_DOWN), .VCO_STEP(SHIP_VCO_STEP), .VCO_SWING(SHIP_VCO_SWING),
	.NOISE_STEP(SHIP_NOISE_STEP), .NF_RATE(SHIP_NF_RATE), .AD_UP(SHIP_AD_UP), .AD_DOWN(SHIP_AD_DOWN),
	.LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
ship (.clk(clk), .cen(cen), .reset(reset), .start(start2[0]), .enable(1'b1), .vco_slf(1'b0), .vco_volts(SHIP_VCO_VOLTS),
	.mixer(3'd1), .envelope(2'd1), .out(out[0]));

// Danger warning
sn76477 #(
	.OS_UP(DANGER_OS_UP), .SLF_UP(DANGER_SLF_UP), .SLF_DOWN(DANGER_SLF_DOWN), .VCO_STEP(DANGER_VCO_STEP), .VCO_SWING(DANGER_VCO_SWING),
	.NOISE_STEP(DANGER_NOISE_STEP), .NF_RATE(DANGER_NF_RATE), .AD_UP(DANGER_AD_UP), .AD_DOWN(DANGER_AD_DOWN),
	.LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
danger (.clk(clk), .cen(cen), .reset(reset), .start(start2[1]), .enable(1'b1), .vco_slf(1'b0), .vco_volts(DANGER_VCO_VOLTS),
	.mixer(3'd0), .envelope(2'd1), .out(out[1]));

// Invader hit
sn76477 #(
	.OS_UP(HIT_OS_UP), .SLF_UP(HIT_SLF_UP), .SLF_DOWN(HIT_SLF_DOWN), .VCO_STEP(HIT_VCO_STEP), .VCO_SWING(HIT_VCO_SWING),
	.NOISE_STEP(HIT_NOISE_STEP), .NF_RATE(HIT_NF_RATE), .AD_UP(HIT_AD_UP), .AD_DOWN(HIT_AD_DOWN),
	.LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
hit (.clk(clk), .cen(cen), .reset(reset), .start(start2[2]), .enable(hit_on), .vco_slf(1'b0), .vco_volts(hit_volts),
	.mixer(3'd0), .envelope(2'd2), .out(out[2]));

// Planet explosion
sn76477 #(
	.OS_UP(PLANET_OS_UP), .SLF_UP(PLANET_SLF_UP), .SLF_DOWN(PLANET_SLF_DOWN), .VCO_STEP(PLANET_VCO_STEP), .VCO_SWING(PLANET_VCO_SWING),
	.NOISE_STEP(PLANET_NOISE_STEP), .NF_RATE(PLANET_NF_RATE), .AD_UP(PLANET_AD_UP), .AD_DOWN(PLANET_AD_DOWN),
	.LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
planet (.clk(clk), .cen(cen), .reset(reset), .start(start2[3]), .enable(1'b1), .vco_slf(1'b0), .vco_volts(PLANET_VCO_VOLTS),
	.mixer(3'd2), .envelope(2'd1), .out(out[3]));

// Invader movement
sn76477 #(
	.OS_UP(MARCH_OS_UP), .SLF_UP(MARCH_SLF_UP), .SLF_DOWN(MARCH_SLF_DOWN), .VCO_STEP(MARCH_VCO_STEP), .VCO_SWING(MARCH_VCO_SWING),
	.NOISE_STEP(MARCH_NOISE_STEP), .NF_RATE(MARCH_NF_RATE), .AD_UP(MARCH_AD_UP), .AD_DOWN(MARCH_AD_DOWN),
	.LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
march (.clk(clk), .cen(cen), .reset(reset), .start(march_start), .enable(port1[5]), .vco_slf(1'b1), .vco_volts(MARCH_VCO_VOLTS),
	.mixer(3'd0), .envelope(port1[2] ? 2'd1 : 2'd2), .out(out[4]));

// Shot: a fixed pitch or a falling one
sn76477 #(
	.OS_UP(SHOT_OS_UP), .SLF_UP(SHOT_SLF_UP), .SLF_DOWN(SHOT_SLF_DOWN), .VCO_STEP(SHOT_VCO_STEP), .VCO_SWING(SHOT_VCO_SWING),
	.NOISE_STEP(SHOT_NOISE_STEP), .NF_RATE(SHOT_NF_RATE), .AD_UP(SHOT_AD_UP), .AD_DOWN(SHOT_AD_DOWN),
	.LEVEL_HIGH(LEVEL_HIGH), .LEVEL_LOW(LEVEL_LOW))
shot (.clk(clk), .cen(cen), .reset(reset), .start(port3_wr), .enable(1'b1), .vco_slf(~port3[6]), .vco_volts(SHOT_VCO_VOLTS),
	.mixer(3'd6), .envelope(2'd1), .out(out[5]));

// Loudness as on the recordings: the shot twice as loud, the explosion a little over half
reg signed [18:0] sum;
always @(posedge clk) sum <= !port1[7] ? 19'd0 :
	19'(out[0]) + 19'(out[1]) + 19'(out[2]) + 19'(out[3] >>> 1) + 19'(out[3] >>> 3) + 19'(out[4]) + (19'(out[5]) <<< 1);

// About 10 kHz low pass, so that the square edges do not fold back.
reg signed [23:0] smooth = 0;
always @(posedge clk) if (cen) smooth <= smooth + 24'(sum) - (smooth >>> 4);
wire signed [18:0] mixed = 19'(smooth >>> 5);

// The amplifier is coupled through capacitors, 2 ms as on the recordings.
reg signed [30:0] level = 0;
wire signed [18:0] ac = mixed - 19'(level >>> 11);
always @(posedge clk) if (cen) level <= level + 31'(ac);

assign audio = pause ? 16'd0 : (ac > 19'sd32767) ? 16'h7FFF : (ac < -19'sd32768) ? 16'h8000 : ac[15:0];

endmodule
