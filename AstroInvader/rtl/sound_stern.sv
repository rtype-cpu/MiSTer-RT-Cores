//============================================================================
//  Astro Invader sound board, from Stern's drawing
//
//  Source: Stern Electronics, Astro Invader manual, "I/O Sound Board schematic
//  diagram". Every circuit and every part value below is taken from that
//  drawing.
//  The sound follows the schematic of the board, which MAME does not model: it plays recordings.
//
//  The circuits are calculated 192000 times a second in units of 2^-22 volt.
//  sim/sound_stern_values.py works out the constants from the part values.
//
//  Three places where the drawing can't be right as printed:
//    explosion filter  "560K" would leave no sound; 560 ohm is used, the value
//                      of the same circuit on Taito's boards
//    fire amplifier    "27M" at the bias; 2.7M is used, as in Space Invaders
//    bonus gate        the 556 would hardly run with 47K at the discharge pin
//                      alone; 100K and 47K are used the usual way round
//
//  Each sound has a 50K trimmer. All are taken as fully open, so the loudness
//  of the sounds against each other follows from the resistors.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_stern #(parameter DIV = 256)      // clocks per step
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
	input       [3:0] fleet,       // charge resistors: none, 68k, 82k, 100k
	input             ufo_hit,     // swells while set, then fades

	output reg [15:0] audio        // signed
);

typedef logic signed [26:0] volt;

localparam volt HIGH = 27'sd48234496;    // 11.5 V, output high of an LM3900
localparam volt OP   = 27'sd44040192;    // 10.5 V, output high of an MC17902
localparam volt D    = 27'sd2097152;     // 0.5 V, input of an LM3900
localparam volt TTL  = 27'sd14260634;    // 3.4 V

reg [8:0] div = 0;
wire      tick = (div == DIV - 1) & ~pause;
always @(posedge clk) div <= (div == DIV - 1) ? 9'd0 : div + 1'd1;

// The products are registered all the time and used at the next step.
function automatic volt part(input volt a, input [23:0] k);      // a * k / 2^24
	logic signed [51:0] p;
	p = a * $signed({1'b0, k});
	return volt'(p >>> 24);
endfunction

function automatic logic signed [29:0] gain(input volt a, input [17:0] k);   // a * k / 2^16
	logic signed [45:0] p;
	p = a * $signed({1'b0, k});
	return 30'(p >>> 16);
endfunction

function automatic volt pos(input volt a);
	return (a < 0) ? 27'sd0 : a;
endfunction

function automatic volt limit(input logic signed [29:0] a);
	return (a < 0) ? 27'sd0 : (a > HIGH) ? HIGH : volt'(a);
endfunction

function automatic volt limit_op(input logic signed [29:0] a);
	return (a < 0) ? 27'sd0 : (a > OP) ? OP : volt'(a);
endfunction

// ---------------------------------------------------------------- noise
// 17 bits of a 14006. Its clock: two gates of a 74C86 with 56K and 0.01 uF, 813 Hz

reg [23:0] noise_acc = 0;
reg [16:0] lfsr = '1;
wire [24:0] noise_next = noise_acc + 25'd71016;
always @(posedge clk) if (tick) begin
	noise_acc <= noise_next[23:0];
	if (noise_next[24]) lfsr <= {lfsr[15:0], lfsr[4] ^ lfsr[16]};
end
wire noise = lfsr[12];

// ---------------------------------------------------------------- triggered one-shots
// MC17902 with a capacitor at the inverting input: 29 ms, 377 ms, 29 ms

wire fire_on, explosion_on, hit_on;
stern_shot #(.LOW(7667498), .TOP(17491480), .RELEASE(14080878), .K(24'd3179)) shot_fire (.*, .start(fire),        .q(fire_on));
stern_shot #(.LOW(8836239), .TOP(25404188), .RELEASE(14080878), .K(24'd88))   shot_expl (.*, .start(explosion),   .q(explosion_on));
stern_shot #(.LOW(1602318), .TOP(11292810), .RELEASE(7340032),  .K(24'd2654)) shot_hit  (.*, .start(invader_hit), .q(hit_on));

// ---------------------------------------------------------------- invader destroyed and UFO
// One swept oscillator, 5.5 falling sweeps a second, serves both.

volt ramp1, osc1;
stern_sweep #(.LOW(5392677), .HIGH(44714277), .DOWN(1142), .UP(98155)) sweep1 (.*, .v(ramp1));
swept_osc   #(.DOWN(24'd264792), .UP(24'd298595))                      vco1   (.*, .control(ramp1), .v(osc1), .falling());

// The amplifier takes half of the envelope, a fixed bias and the triangle
volt env_hit = 0, hit_out;
logic signed [29:0] hit_env, hit_osc;
always @(posedge clk) begin
	if (reset) env_hit <= 0;
	else if (tick) env_hit <= limit(hit_on ? env_hit + 30'sd22705 : env_hit - 30'sd535);

	hit_env <= gain(env_hit, 18'd113440);
	hit_osc <= gain(osc1, 18'd120149);
	hit_out <= limit_op(hit_env - hit_osc - 30'sd31637036);
end

volt ufo_out;
assign ufo_out = ufo ? osc1 : 27'sd0;

// ---------------------------------------------------------------- UFO destroyed
// Falls for 1.25 seconds, rises in 0.1

volt ramp2, osc2;
stern_sweep #(.LOW(4575604), .HIGH(44612143), .DOWN(167), .UP(2017)) sweep2 (.*, .v(ramp2));
swept_osc   #(.DOWN(24'd185918), .UP(24'd209652))                    vco2   (.*, .control(ramp2), .v(osc2), .falling());

volt env_ufo = 0, ufo_hit_out;
logic signed [29:0] ufo_env, ufo_osc;
always @(posedge clk) begin
	if (reset) env_ufo <= 0;
	else if (tick) env_ufo <= limit(ufo_hit ? env_ufo + 30'sd2181 : env_ufo - 30'sd306);

	ufo_env     <= gain(env_ufo, 18'd129645);
	ufo_osc     <= gain(osc2, 18'd120149);
	ufo_hit_out <= limit_op(ufo_env - ufo_osc - 30'sd31637036);
end

// ---------------------------------------------------------------- fire
// A 2.5-2.9 kHz oscillator that the noise bends. The gate follows the control
// bit and fades with 0.2 s (0.47 uF, 220K + 200K).

localparam volt LOW3 = 27'sd28574649, HIGH3 = 27'sd40852521;
volt env_fire = 0, gate = 0, gate_step, osc3 = LOW3, down3, fire_osc, fire_out, fire_low = 0;
logic signed [29:0] gate_part, osc_part;
reg  osc3_up = 1;
always @(posedge clk) begin
	down3     <= 27'sd230690 + (noise ? 27'sd37441 : 27'sd0) + part(pos(env_fire - 27'sd4194304), 24'd56339);
	gate_step <= (fire && gate < 27'sd47815066) ? part(27'sd47815066 - gate, 24'd184891) : part(-gate, 24'd443);

	// envelope through 470k, oscillator, bias
	fire_osc  <= limit(30'(pos(env_fire - 27'sd4194304)) + part(pos(env_fire - 27'sd4194304), 24'd3212660)
	                   - (osc3_up ? 30'sd46137344 : 30'sd0) - 30'sd10004192);
	gate_part <= gain(gate, 18'd51401);
	osc_part  <= gain(fire_osc, 18'd42406);
	fire_out  <= limit_op(gate_part - osc_part);

	if (reset) begin
		env_fire <= 0;
		gate     <= 0;
		osc3     <= LOW3;
		osc3_up  <= 1;
		fire_low <= 0;
	end
	else if (tick) begin
		env_fire <= limit(fire_on ? env_fire + 30'sd98536 : env_fire - 30'sd761);
		gate     <= gate + gate_step;
		fire_low <= fire_low + part(fire_out - fire_low, 24'd518991);       // 1000 pF into the trimmer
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
// The one-shot charges 1 uF through a diode, 220K + 220K empty it.

volt env_expl = 0, expl_step, expl_raw, expl_1 = 0, expl_2 = 0;
always @(posedge clk) begin
	expl_step <= (explosion_on && env_expl < 27'sd41523610) ? part(27'sd41523610 - env_expl, 24'd87154) : part(-env_expl, 24'd199);
	expl_raw  <= limit_op(gain(env_expl, 18'd50681) - (noise ? 30'sd27514634 : 30'sd0));
	if (reset) begin
		env_expl <= 0;
		expl_1   <= 0;
		expl_2   <= 0;
	end
	else if (tick) begin
		env_expl <= env_expl + expl_step;
		expl_1   <= expl_1 + part(expl_raw - expl_1, 24'd1490017);
		expl_2   <= expl_2 + part(expl_1 - expl_2, 24'd87154);
	end
end

// ---------------------------------------------------------------- fleet
// 556: the selected resistors and 75k charge 0.1 uF, 75k discharges it. With
// no resistor selected the output stays high. One filter: 100 ohm, 4.7 uF.

reg [11:0] fleet_cnt = 0;
reg        fleet_out = 1;
reg [11:0] fleet_high;
always @(*) case (fleet[3:1])
	3'd1:  fleet_high = 12'd2600;
	3'd2:  fleet_high = 12'd2853;
	3'd3:  fleet_high = 12'd2035;
	3'd4:  fleet_high = 12'd3178;
	3'd5:  fleet_high = 12'd2095;
	3'd6:  fleet_high = 12'd2177;
	3'd7:  fleet_high = 12'd1850;
	default: fleet_high = 12'd4095;
endcase

volt fleet_1 = TTL;
always @(posedge clk) if (tick) begin
	if (fleet_out ? (fleet[3:1] != 0 && fleet_cnt >= fleet_high) : (fleet_cnt >= 12'd998)) begin
		fleet_out <= ~fleet_out;
		fleet_cnt <= 0;
	end
	else if (!fleet_out || fleet[3:1] != 0) fleet_cnt <= fleet_cnt + 1'd1;
	fleet_1 <= fleet_1 + part((fleet_out ? TTL : 27'sd0) - fleet_1, 24'd184891);
end

// ---------------------------------------------------------------- bonus
// 555 with 1K, 30K and 0.015 uF: 1574 Hz, cut into 7 pieces a second

reg  [6:0] tone_cnt = 0;
reg [14:0] cut_cnt = 0;
reg        tone = 0, cut = 1;
always @(posedge clk) if (tick) begin
	tone_cnt <= tone_cnt + 1'd1;
	if (tone_cnt == (tone ? 7'd61 : 7'd59)) begin
		tone     <= ~tone;
		tone_cnt <= 0;
	end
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
volt bonus_out;
assign bonus_out = (bonus & cut & tone) ? TTL : 27'sd0;

// ---------------------------------------------------------------- mixer
// Output resistor of each sound against its trimmer and 22K, then the 0.1 uF
// and 10K in front of the LM377.

logic signed [29:0] m_fleet, m_expl, m_hit, m_ufo_hit, m_ufo, m_bonus, m_fire;
logic signed [30:0] sum, low = 31'sd8656204, high, low_step;
logic signed [55:0] low_p;
always @(posedge clk) begin
	m_fleet   <= gain(fleet_1,             18'd39780);      // 10.2K
	m_expl    <= gain(expl_2,              18'd36464);      // 12.6K
	m_hit     <= gain(hit_out,             18'd16452);      // 47K
	m_ufo_hit <= gain(ufo_hit_out,         18'd16452);      // 47K
	m_ufo     <= gain(ufo_out,             18'd12181);      // 69K
	m_bonus   <= gain(bonus_out,           18'd12327);      // 68K
	m_fire    <= gain(fire_out - fire_low, 18'd6229);       // 150K
	sum       <= 31'(m_fleet) + 31'(m_expl) + 31'(m_hit) + 31'(m_ufo_hit) + 31'(m_ufo) + 31'(m_bonus) + 31'(m_fire);
	high      <= sum - low;
	low_p     <= high * $signed(25'd87154);
	low_step  <= 31'(low_p >>> 24);
	if (reset) low <= 31'sd8656204;              // the fleet output rests high
	else if (tick) low <= low + low_step;
end

logic signed [30:0] smooth = 0;
always @(posedge clk) begin
	if (reset) smooth <= 0;
	else if (tick) smooth <= smooth + (((enable ? high : 31'sd0) - smooth) >>> 2);   // 8 kHz, the speaker
	audio <= pause ? 16'd0 : (smooth > 31'sd16773120) ? 16'h7FFF : (smooth < -31'sd16773120) ? 16'h8001 : 16'(smooth >>> 9);
end

endmodule

// ---------------------------------------------------------------- parts

// A rising edge sets the output. It holds itself until the capacitor has
// charged from LOW towards TOP as far as RELEASE, then it goes back to LOW.
module stern_shot #(parameter signed [26:0] LOW = 0, TOP = 0, RELEASE = 0, parameter [23:0] K = 0)
(
	input      clk, reset, tick,
	input      start,
	output reg q
);
	reg signed [26:0] cap = LOW;
	reg signed [51:0] p;
	reg               start_old = 0;
	always @(posedge clk) begin
		p <= ((q ? TOP : LOW) - cap) * $signed({1'b0, K});
		if (reset) begin
			q         <= 0;
			cap       <= LOW;
			start_old <= start;
		end
		else if (tick) begin
			start_old <= start;
			cap       <= cap + 27'(p >>> 24);
			if (start && !start_old) q <= 1;
			else if (q && cap > RELEASE) q <= 0;
		end
	end
endmodule

module stern_sweep #(parameter signed [26:0] LOW = 0, HIGH = 0, DOWN = 0, UP = 0)
(
	input                    clk, reset, tick,
	output reg signed [26:0] v
);
	reg up = 0;
	always @(posedge clk) begin
		if (reset) begin v <= HIGH; up <= 0; end
		else if (tick) begin
			v <= up ? v + UP : v - DOWN;
			if (up ? (v > HIGH) : (v < LOW)) up <= ~up;
		end
	end
endmodule
