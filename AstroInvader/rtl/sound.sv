//============================================================================
//  Astro Invader sound board
//
//  Every sound is an analogue circuit of LM3900 amplifiers and 555 timers. The
//  service manual describes each circuit but not its part values, and the
//  sheet with them is not known. The circuits, the control bits and the values
//  that the manual does name match the Space Invaders sound board, so the
//  values of that board are used. Loudness was set by a trimmer for each sound.
//
//  The circuits are calculated 192000 times a second in units of 2^-22 volt.
//  sim/sound_values.py works out the constants from the part values.
//
//  Circuits of the Space Invaders board: MAME mw8080bw_a.cpp (BSD-3-Clause,
//  Derrick Renaud and others).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound #(parameter DIV = 256)      // clocks per step
(
	input             clk,
	input             reset,
	input             pause,

	input             enable,
	input             ufo,         // on while set
	input             fire,        // short noise
	input             explosion,   // long noise
	input             invader_hit, // started by the rising edge
	input             bonus,       // on while set
	input       [3:0] fleet,       // charge resistors: 40k, 68k, 82k, 100k
	input             ufo_hit,     // swells while set, then fades

	output reg [15:0] audio        // signed
);

typedef logic signed [26:0] volt;

localparam volt HIGH = 27'sd48234496;    // 11.5 V, output high of an LM3900
localparam volt D    = 27'sd2097152;     // 0.5 V, input of an LM3900
localparam volt TTL  = 27'sd14260634;    // 3.4 V

reg [8:0] div = 0;
wire      tick = (div == DIV - 1) & ~pause;
always @(posedge clk) div <= (div == DIV - 1) ? 9'd0 : div + 1'd1;

// The products are registered all the time and used at the next step.
function automatic volt part(input volt a, input [23:0] k);
	logic signed [51:0] p;
	p = a * $signed({1'b0, k});
	return volt'(p >>> 24);
endfunction

function automatic volt pos(input volt a);
	return (a < 0) ? 27'sd0 : a;
endfunction

function automatic volt limit(input logic signed [29:0] a);
	return (a < 0) ? 27'sd0 : (a > HIGH) ? HIGH : volt'(a);
endfunction

// ---------------------------------------------------------------- noise
// 17 bits of a 4006, clocked at 7.5 kHz

reg [23:0] noise_acc = 0;
reg [16:0] lfsr = '1;
wire [24:0] noise_next = noise_acc + 25'd656671;
always @(posedge clk) if (tick) begin
	noise_acc <= noise_next[23:0];
	if (noise_next[24]) lfsr <= {lfsr[15:0], lfsr[4] ^ lfsr[16]};
end
wire noise = lfsr[12];

// ---------------------------------------------------------------- triggered one-shots

wire fire_on, explosion_on, hit_on;
one_shot #(.CHARGE(24'd175),  .DISCHARGE(24'd87))  shot_fire (.*, .start(fire),        .q(fire_on));
one_shot #(.CHARGE(24'd79),   .DISCHARGE(24'd40))  shot_expl (.*, .start(explosion),   .q(explosion_on));
one_shot #(.CHARGE(24'd1748), .DISCHARGE(24'd874)) shot_hit  (.*, .start(invader_hit), .q(hit_on));

// ---------------------------------------------------------------- invader hit and UFO
// One swept oscillator, 12 falling sweeps a second, serves both.

volt ramp1, osc1;
sweep     #(.DOWN(2512), .UP(237786))                 sweep1 (.*, .v(ramp1));
swept_osc #(.DOWN(24'd264792), .UP(24'd298595))       vco1   (.*, .control(ramp1), .v(osc1), .falling());

volt env_hit = 0, hit_osc, hit_out;
always @(posedge clk) begin
	if (reset) env_hit <= 0;
	else if (tick) env_hit <= limit(hit_on ? env_hit + 30'sd50593 : env_hit - 30'sd535);

	// envelope through 680k, oscillator through 470k, bias through 2.7M
	hit_osc <= pos(osc1 - D) + part(pos(osc1 - D), 24'd7496132);
	hit_out <= limit(30'(pos(env_hit - D)) - hit_osc - 30'sd12147947);
end

wire signed [26:0] ufo_out = ufo ? osc1 - 27'sd19922944 : 27'sd0;

// ---------------------------------------------------------------- UFO hit
// 6 sweeps up and down a second

volt ramp2, osc2;
wire osc2_falling;
sweep     #(.DOWN(2512), .UP(2601))                   sweep2 (.*, .v(ramp2));
swept_osc #(.DOWN(24'd185918), .UP(24'd209652))       vco2   (.*, .control(ramp2), .v(osc2), .falling(osc2_falling));

volt env_ufo = 0, ufo_hit_out;
always @(posedge clk) begin
	if (reset) env_ufo <= 0;
	else if (tick) env_ufo <= limit(ufo_hit ? env_ufo + 30'sd2261 : env_ufo - 30'sd251);

	ufo_hit_out <= osc2_falling ? 27'sd0 : limit(30'(pos(env_ufo - D)) - 30'sd12147947);
end

// ---------------------------------------------------------------- fire
// A 2.5-2.9 kHz oscillator that the noise bends. The gate follows the control bit.

localparam volt LOW3 = 27'sd28574649, HIGH3 = 27'sd40852521;
volt env_fire = 0, gate = 0, gate_step, osc3 = LOW3, down3, fire_osc, fire_out;
reg  osc3_up = 1;
always @(posedge clk) begin
	down3     <= 27'sd230690 + (noise ? 27'sd37441 : 27'sd0) + part(pos(env_fire - 27'sd4194304), 24'd56339);
	gate_step <= fire ? part(27'sd45640158 - gate, 24'd852929) : part(D - gate, 24'd1560);

	// envelope through 470k, oscillator, bias, then the gate with its own bias
	fire_osc <= limit(30'(pos(env_fire - 27'sd4194304)) + part(pos(env_fire - 27'sd4194304), 24'd3212660)
	                  - (osc3_up ? 30'sd46137344 : 30'sd0) - 30'sd10004192);
	fire_out <= limit(30'(pos(gate - D)) - pos(fire_osc - D) - 30'sd10004192);

	if (reset) begin
		env_fire <= 0;
		gate     <= D;
		osc3     <= LOW3;
		osc3_up  <= 1;
	end
	else if (tick) begin
		env_fire <= limit(fire_on ? env_fire + 30'sd108465 : env_fire - 30'sd761);
		gate     <= gate + gate_step;
		if (osc3_up) begin
			osc3 <= osc3 + 27'sd728178 - down3;
			if (osc3 > HIGH3) osc3_up <= 0;
		end
		else begin
			osc3 <= osc3 - down3;
			if (osc3 < LOW3) osc3_up <= 1;
		end
	end
end

// ---------------------------------------------------------------- explosion

volt env_expl = D, expl_step, expl_raw, expl_1 = 0, expl_2 = 0;
always @(posedge clk) begin
	expl_step <= explosion_on ? part(27'sd45085729 - env_expl, 24'd8864) : part(D - env_expl, 24'd129);
	expl_raw  <= noise ? 27'sd0 : limit(30'(pos(env_expl - D)) - 30'sd12147947);
	if (reset) begin
		env_expl <= D;
		expl_1   <= 0;
		expl_2   <= 0;
	end
	else if (tick) begin
		env_expl <= env_expl + expl_step;
		expl_1   <= expl_1 + part(expl_raw - expl_1, 24'd155315);
		expl_2   <= expl_2 + part(expl_1 - expl_2, 24'd70321);
	end
end

// ---------------------------------------------------------------- fleet
// 556: the selected resistors and 75k charge 0.1 uF, 75k discharges it. With
// no resistor selected the output stays high.

reg [11:0] fleet_cnt = 0;
reg        fleet_out = 1;
reg [11:0] fleet_high;
always @(*) case (fleet)
	4'd1:  fleet_high = 12'd2077;
	4'd2:  fleet_high = 12'd2582;
	4'd3:  fleet_high = 12'd1809;
	4'd4:  fleet_high = 12'd2835;
	4'd5:  fleet_high = 12'd1840;
	4'd6:  fleet_high = 12'd2026;
	4'd7:  fleet_high = 12'd1702;
	4'd8:  fleet_high = 12'd3160;
	4'd9:  fleet_high = 12'd1870;
	4'd10: fleet_high = 12'd2085;
	4'd11: fleet_high = 12'd1718;
	4'd12: fleet_high = 12'd2168;
	4'd13: fleet_high = 12'd1737;
	4'd14: fleet_high = 12'd1844;
	4'd15: fleet_high = 12'd1646;
	default: fleet_high = 12'd4095;
endcase

volt fleet_1 = TTL, fleet_2 = TTL;
always @(posedge clk) if (tick) begin
	if (fleet_out ? (fleet != 0 && fleet_cnt >= fleet_high) : (fleet_cnt >= 12'd998)) begin
		fleet_out <= ~fleet_out;
		fleet_cnt <= 0;
	end
	else if (!fleet_out || fleet != 0) fleet_cnt <= fleet_cnt + 1'd1;
	fleet_1 <= fleet_1 + part((fleet_out ? TTL : 27'sd0) - fleet_1, 24'd184891);
	fleet_2 <= fleet_2 + part(fleet_1 - fleet_2, 24'd43634);
end

// ---------------------------------------------------------------- bonus
// 480 Hz, cut into 7 pieces a second

reg  [7:0] tone_cnt = 0;
reg [14:0] cut_cnt = 0;
reg        tone = 0, cut = 1;
always @(posedge clk) if (tick) begin
	tone_cnt <= (tone_cnt == 8'd199) ? 8'd0 : tone_cnt + 1'd1;
	if (tone_cnt == 8'd199) tone <= ~tone;
	if (!bonus) begin
		cut     <= 1;
		cut_cnt <= 0;
	end
	else if (cut_cnt == (cut ? 15'd19562 : 15'd6254)) begin
		cut     <= ~cut;
		cut_cnt <= 0;
	end
	else cut_cnt <= cut_cnt + 1'd1;
end
wire signed [26:0] bonus_out = (bonus & cut & tone) ? TTL : 27'sd0;

// ---------------------------------------------------------------- mixer
// The trimmers are set by ear: fleet and explosion twice as loud as the rest.

volt fire_low = 0;
logic signed [30:0] sum, centre = 0, ac, smooth = 0;
always @(posedge clk) begin
	if (reset) begin
		fire_low <= 0;
		centre   <= 0;
		smooth     <= 0;
	end
	else if (tick) begin
		fire_low <= fire_low + part(fire_out - fire_low, 24'd572545);       // 0.001 uF
		sum      <= 31'(hit_out) + 31'(ufo_out >>> 1) + 31'(ufo_hit_out) + 31'(bonus_out)
		            + 31'(fire_out) - 31'(fire_low) + (31'(fleet_2) <<< 1) + (31'(expl_2) <<< 1);
		centre   <= centre + ((sum - centre) >>> 11);
		ac       <= enable ? sum - centre : 31'sd0;
		smooth     <= smooth + ((ac - smooth) >>> 2);                             // 8 kHz, the speaker
	end
	audio <= pause ? 16'd0 : (smooth > 31'sd67106816) ? 16'h7FFF : (smooth < -31'sd67106816) ? 16'h8001 : 16'(smooth >>> 11);
end

endmodule

// ---------------------------------------------------------------- parts

// Rising edge through 470 pF sets the output. It holds itself through 2.2M
// until the capacitor has charged through 1M to the release level.
module one_shot #(parameter [23:0] CHARGE = 0, DISCHARGE = 0)
(
	input      clk, reset, tick,
	input      start,
	output reg q
);
	reg signed [26:0] cap = 0;
	reg signed [51:0] p;
	reg               start_old = 0;
	always @(posedge clk) begin
		p <= q ? (27'sd25165824 - cap) * $signed({1'b0, CHARGE}) : -cap * $signed({1'b0, DISCHARGE});
		if (reset) begin
			q         <= 0;
			cap       <= 0;
			start_old <= start;
		end
		else if (tick) begin
			start_old <= start;
			if (start && !start_old) q <= 1;
			else if (q && cap > 27'sd13759264) begin
				q   <= 0;
				cap <= 27'sd2516582;            // through the diode
			end
			else cap <= cap + 27'(p >>> 24);
		end
	end
endmodule

// Ramp between 1.23 V and 10.82 V
module sweep #(parameter signed [26:0] DOWN = 0, UP = 0)
(
	input                    clk, reset, tick,
	output reg signed [26:0] v
);
	localparam signed [26:0] LOW = 27'sd5172975, HIGH = 27'sd45368388;
	reg up = 0;
	always @(posedge clk) begin
		if (reset) begin v <= HIGH; up <= 0; end
		else if (tick) begin
			v <= up ? v + UP : v - DOWN;
			if (up ? (v > HIGH) : (v < LOW)) up <= ~up;
		end
	end
endmodule

// Triangle between 0.84 V and 8.66 V, its speed follows the control voltage
module swept_osc #(parameter [23:0] DOWN = 0, UP = 0)
(
	input                    clk, reset, tick,
	input      signed [26:0] control,
	output reg signed [26:0] v,
	output reg               falling
);
	localparam signed [26:0] LOW = 27'sd3523215, HIGH = 27'sd36322673;
	reg signed [26:0] c;
	reg signed [51:0] p;
	always @(posedge clk) begin
		c <= control - 27'sd2097152;
		p <= c * $signed({1'b0, falling ? DOWN : UP});
		if (reset) begin v <= LOW; falling <= 0; end
		else if (tick) begin
			v <= falling ? v - 27'(p >>> 24) : v + 27'(p >>> 24);
			if (falling ? (v < LOW) : (v > HIGH)) falling <= ~falling;
		end
	end
endmodule
