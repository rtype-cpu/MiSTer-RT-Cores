//============================================================================
//  Zaccaria sound board 1B1131, from the circuit diagram and parts list in the
//  Astro Wars manual. Where the two differ the parts list is used: C3 0.1 uF
//  (diagram 22 nF), C7 10 uF (2.2), R19 22k (150k), R30 56k (68k), R36 39k
//  (47k), R37 8.2k (10k).
//
//  The capacitors are calculated 447 thousand times per second, one after the
//  other with one multiplier. Voltages have 20 bits after the point.
//
//  Not in the documents: where the noise comes from. It is taken from the star
//  shift register once per line.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,        // 57.27 MHz
	input             reset,
	input             pause,
	input             line,       // one clk per line
	input             tone,       // object chip 1
	input       [5:0] ctrl,       // 0 beep, 1 explosion, 2 shot, 3-5 tone in three ways
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- noise

reg [16:0] noise;
always @(posedge clk) begin
	if (reset) noise <= 0;
	else if (line & ~pause) noise <= {noise[15:0], ~noise[16] ^ noise[4]};
end
wire noise_n = ~noise[16];

// ---------------------------------------------------------------- second 555: 1.7 kHz beep

reg [14:0] beep_cnt;
reg        beep;
always @(posedge clk) begin
	if (reset | ~ctrl[0]) begin beep <= 0; beep_cnt <= 0; end
	else if (~pause) begin
		beep_cnt <= beep_cnt + 15'd1;
		if (beep_cnt == (beep ? 15'd18738 : 15'd15482)) begin beep_cnt <= 0; beep <= ~beep; end
	end
end

// ---------------------------------------------------------------- one step: y = y + (x - y) * k

localparam signed [24:0] V_LOW = 25'sd209715, V_HIGH = 25'sd3565158, V_CC = 25'sd5242880, V_BE = 25'sd576717, V_DIODE = 25'sd2936013, V_MIN = 25'sd104858;

reg         [6:0] step;
wire        [4:0] op    = step[6:2];
wire        [1:0] phase = step[1:0];
reg signed [36:0] y[0:31];
reg signed [36:0] yr;
reg signed [24:0] x, d;
reg        [23:0] k;
reg signed [49:0] p;
reg signed [24:0] v5, v_exp, v_shot, mix;
reg               charge;          // first 555

wire signed [24:0] c_exp   = 25'(y[0] >>> 12);
wire signed [24:0] c_shot  = 25'(y[1] >>> 12);
wire signed [24:0] c_sweep = 25'(y[2] >>> 12);
wire signed [24:0] c_osc   = 25'(y[3] >>> 12);

function signed [24:0] level(input on);
	level = on ? V_HIGH : V_LOW;
endfunction

always @(*) begin
	x = 0; k = 0;
	case (op)
		// C1, C7: charged through a diode, emptied by the amplifier's input
		5'd0:  begin x = ctrl[1] ? V_DIODE : V_BE; k = ctrl[1] ? 24'd31217 : 24'd80; end
		5'd1:  begin x = ctrl[2] ? V_DIODE : V_BE; k = ctrl[2] ? 24'd31217 : 24'd80; end
		// C4: the shot's pitch. C6: its oscillator
		5'd2:  begin x = (level(~ctrl[2]) + v5) >>> 1; k = 24'd725; end
		5'd3:  begin x = charge ? V_CC : 25'sd0; k = charge ? 24'd147552 : 24'd169572; end
		// explosion, shot, tone through SOUND 4, tone through SOUND 5: RC filters
		5'd4:  begin x = v_exp;  k = 24'd656382; end
		5'd5:  begin x = 25'(y[4] >>> 12); k = 24'd55050; end
		5'd6:  begin x = v_shot; k = 24'd656382; end
		5'd7:  begin x = 25'(y[6] >>> 12); k = 24'd542445; end
		5'd8:  begin x = level(tone & ctrl[3]); k = 24'd542445; end
		5'd9:  begin x = level(tone & ctrl[4]); k = 24'd656382; end
		5'd10: begin x = 25'(y[9] >>> 12); k = 24'd55050; end
		// C10-C15 in front of the mixer
		5'd11: begin x = 25'(y[5] >>> 12);  k = 24'd10006; end
		5'd12: begin x = 25'(y[7] >>> 12);  k = 24'd3409; end
		5'd13: begin x = level(beep);       k = 24'd1105; end
		5'd14: begin x = 25'(y[8] >>> 12);  k = 24'd1634; end
		5'd15: begin x = 25'(y[10] >>> 12); k = 24'd6435; end
		5'd16: begin x = level(tone & ctrl[5]); k = 24'd1634; end
		// C16 behind the volume control; the last one only keeps the sampling clean
		5'd17: begin x = mix; k = 24'd937; end
		5'd18: begin x = out; k = 24'd3360120; end
		// products: the pitch voltage and the two amplifiers
		5'd19: begin x = c_sweep; k = 24'd1115454; end
		5'd20: begin x = c_exp;   k = 24'd4462026; end
		5'd21: begin x = c_shot;  k = 24'd4462026; end
		default: ;
	endcase
end

reg [23:0] gain;
always @(*) case (op)
	5'd11: gain = 24'd1031326;
	5'd12: gain = 24'd226892;
	5'd13: gain = 24'd68755;
	5'd14: gain = 24'd103133;
	5'd15: gain = 24'd482748;
	5'd16: gain = 24'd103133;
	default: gain = 0;
endcase

wire               product = (op >= 5'd19);
wire signed [24:0] scaled  = 25'(p >>> 21);
reg  signed [24:0] out, sum;
reg         [23:0] mul_k;
always @(posedge clk) if (~pause) p <= d * $signed({1'b0, mul_k});

function signed [24:0] at_least(input signed [24:0] v);
	at_least = (v < V_MIN) ? V_MIN : v;
endfunction

wire signed [24:0] sum_1 = sum + scaled;
wire signed [24:0] mixed = V_BE - sum_1;
integer i;
always @(posedge clk) begin
	if (~pause) step <= step + 7'd1;
	if (~pause) case (phase)
		2'd0: begin
			// last product of the operation before, for the mixer
			if (op >= 5'd12 && op <= 5'd17) sum <= (op == 5'd12) ? scaled : sum_1;
			if (op == 5'd17) mix <= (mixed > 25'sd4404019) ? 25'sd4404019 : at_least(mixed);
			yr <= y[op];
		end
		2'd1: begin d <= product ? x : x - 25'(yr >>> 12); mul_k <= k; end
		2'd2: mul_k <= gain;
		2'd3: begin
			if (!product) y[op] <= yr + 37'(p >>> 12);
			if (op == 5'd17) out <= d;
			// first 555: between half the voltage at pin 5 and all of it
			if (op == 5'd3) begin
				if (c_osc >= v5) charge <= 0;
				else if (c_osc <= (v5 >>> 1)) charge <= 1;
			end
			if (op == 5'd19) v5 <= scaled + 25'sd1227110 + (noise_n ? 25'sd417222 : 25'sd24542);
			if (op == 5'd20) v_exp  <= noise_n ? V_MIN : at_least(scaled - 25'sd2771347);
			if (op == 5'd21) v_shot <= charge  ? V_MIN : at_least(scaled - 25'sd4089693);
			if (op == 5'd18) audio <= (out_y > 25'sd2097151) ? 16'sd32767 : (out_y < -25'sd2097152) ? 16'sh8000 : 16'(out_y >>> 6);
		end
	endcase
	if (reset) begin
		step <= 0; charge <= 1; out <= 0; sum <= 0; mix <= V_BE; audio <= 0;
		v5 <= 25'sd3145728; v_exp <= V_MIN; v_shot <= V_MIN;
		for (i = 0; i < 32; i = i + 1) y[i] <= 0;
	end
end
wire signed [24:0] out_y = 25'(y[18] >>> 12);

endmodule
