//============================================================================
//  Grand Champion (Taito, 1981): engine sound, sound board drawing 3 (page 51)
//
//  Two voices, the player's car and the others. The circuit is analog; this
//  follows its voltages:
//
//  - four speed bits and an idling rhythm add up in an amplifier (LM3900):
//    1.54 V + 0.20 + 0.44 + 0.94 + 2.0 V, and 2.0 V for the rhythm;
//  - 47 kOhm and 10 uF smooth that, a diode makes the way down fast;
//  - a second amplifier turns it into the voltage of the oscillators: in low gear
//    (SIFT) with more gain, in high gear with less and slowly, so that the pitch
//    falls after a change of gear;
//  - three oscillators make triangles between 1.54 and 2.83 V. Two of them go
//    through diodes, the higher one wins, to the volume chip MC3340. The third is
//    wired to that chip's volume pin, which a diode holds far below the 3.5 V where
//    the volume starts to change while the engine is on. So it is not heard and is
//    left out here.
//
//  Voltages have 12 bits after the point. The amplifiers' supply is not in the
//  drawing; 5 V (4.1 V at most at the output) is a choice.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The two engine voices are built from the schematics (page 51); MAME does not model them.
module engine_voice #(parameter [10:0] UP_2 = 0, DOWN_2 = 0, UP_3 = 0, DOWN_3 = 0, parameter [6:0] SLEW = 0)
(
	input                    clk,
	input                    ce,        // 375 kHz
	input                    slow,      // every 256th ce
	input                    beat,      // 4.1 Hz, for the rhythm
	input                    rst_n,
	input                    on,
	input                    sift,
	input                    idling,
	input              [3:0] speed,
	output reg signed [15:0] out
);

localparam [15:0] V06 = 16'd2458, LOW = 16'd6292, HIGH = 16'd11592, TOP = 16'd16794;

// Idling: ten beats, over and over until the signal is gone
reg       act = 0;
reg [3:0] beats = 0;
always @(posedge clk) begin
	if (idling) act <= 1;
	if (ce && beat && act) begin
		if (beats == 4'd9) begin beats <= 0; act <= idling; end
		else beats <= beats + 1'd1;
	end
	if (!rst_n) begin act <= 0; beats <= 0; end
end
wire rhythm = act & (beats[0] | beats[3]);
wire low_gear = sift | act;

wire [15:0] sum = LOW + (speed[0] ? 16'd819 : 16'd0) + (speed[1] ? 16'd1802 : 16'd0) + (speed[2] ? 16'd3834 : 16'd0) + (speed[3] ? 16'd8192 : 16'd0)
                + (rhythm ? 16'd8192 : 16'd0);
reg  [15:0] want = LOW;
always @(posedge clk) want <= (sum > TOP) ? TOP : sum;

reg  signed [29:0] cap = 0;                                   // 12 more bits
wire signed [17:0] cap_v = cap[29:12];
wire signed [17:0] rise  = $signed({2'b00, want}) - cap_v;
reg  signed [29:0] rise_m;
reg  signed [29:0] ctl = 0;
wire signed [17:0] ctl_v = ctl[29:12];
reg         [15:0] over, v_low, v_high;
wire signed [17:0] fall  = $signed({2'b00, v_high}) - ctl_v;
reg  signed [29:0] fall_m;
wire        [16:0] low_sum = 17'd6689 + over + ({over, 4'd0} + {over, 3'd0} + over >> 8);

always @(posedge clk) begin
	rise_m <= (rise * $signed(18'd95)) >>> 4;                  // 0.47 s
	fall_m <= (fall * $signed({11'd0, SLEW})) >>> 4;           // 4 s and 0.4 s
	over   <= (cap_v > $signed({2'b00, V06})) ? cap_v[15:0] - V06 : 16'd0;
	v_low  <= (low_sum > TOP) ? TOP : low_sum[15:0];
	v_high <= 16'd3834 + ((over * 7'd91) >> 8);
	if (ce && slow) begin
		if (!on)                                          cap <= cap - (cap >>> 2);
		else if (rise < -$signed({2'b00, V06}))           cap <= {2'b00, want + V06, 12'd0};
		else                                              cap <= cap + rise_m;
		if (low_gear) ctl <= {2'b00, v_low, 12'd0};
		else          ctl <= ctl + fall_m;
	end
	if (!rst_n) begin cap <= 0; ctl <= 0; end
end

reg  [15:0] drive = 0;
always @(posedge clk) drive <= (ctl_v > $signed({2'b00, V06})) ? ctl_v[15:0] - V06 : 16'd0;

reg  [34:0] osc2 = {LOW, 19'd0}, osc3 = {LOW, 19'd0};         // 31 bits after the point
reg         up2 = 1, up3 = 1;
wire [15:0] t2 = osc2[34:19], t3 = osc3[34:19];
reg  [26:0] inc2, inc3;
always @(posedge clk) begin
	inc2 <= drive * (up2 ? UP_2 : DOWN_2);
	inc3 <= drive * (up3 ? UP_3 : DOWN_3);
	if (ce) begin
		osc2 <= up2 ? osc2 + inc2 : osc2 - inc2;
		osc3 <= up3 ? osc3 + inc3 : osc3 - inc3;
		if (t2 >= HIGH) up2 <= 0; else if (t2 <= LOW) up2 <= 1;
		if (t3 >= HIGH) up3 <= 0; else if (t3 <= LOW) up3 <= 1;
		out <= on ? $signed((t2 > t3) ? t2 : t3) - 16'sd8942 : 16'sd0;
	end
end

endmodule


module engine
(
	input                    clk,
	input                    ce,        // 375 kHz
	input                    rst_n,
	input              [7:0] port_c,    // ENGINE CS, SIFT1, SIFT2, ATTACK UP1-3, IDLING, FOG
	input              [7:0] port_d,    // PLAYER SPEED 4-1, ATTACK SPEED 4-1
	output reg signed [17:0] out
);

reg  [7:0]  n = 0;
reg  [16:0] b = 0;
wire slow = &n;
wire beat = (b == 17'd91499);
always @(posedge clk) if (ce) begin n <= n + 1'd1; b <= beat ? 17'd0 : b + 1'd1; end

wire signed [15:0] player, attack;
engine_voice #(.UP_2(1082), .DOWN_2(901), .UP_3(1219), .DOWN_3(1135), .SLEW(11)) voice_player
	(.clk(clk), .ce(ce), .slow(slow), .beat(beat), .rst_n(rst_n), .on(port_c[7]), .sift(port_c[6]), .idling(port_c[1]), .speed(port_d[7:4]), .out(player));
engine_voice #(.UP_2(1082), .DOWN_2(901), .UP_3(268), .DOWN_3(250), .SLEW(112)) voice_attack
	(.clk(clk), .ce(ce), .slow(slow), .beat(beat), .rst_n(rst_n), .on(port_c[7]), .sift(port_c[5]), .idling(port_c[1]), .speed(port_d[3:0]), .out(attack));

// How loud the other cars are: a chain of resistors that a 7445 shorts at one point.
// Relative to the player's voice, 256 = the same.
reg [7:0] near;
always @(*) case (port_c[4:2])
	3'd0, 3'd7: near = 8'd33;
	3'd1, 3'd6: near = 8'd70;
	3'd2, 3'd5: near = 8'd109;
	default:    near = 8'd149;
endcase
reg signed [24:0] attack_m;
reg signed [17:0] mix, tun;
always @(posedge clk) begin
	attack_m <= attack * $signed({1'b0, near});
	if (ce) mix <= player + (attack_m >>> 8);
end

// FOG (in the tunnel): 0.01 uF and 22 kOhm take the low tones away, 3.7 times the gain
reg  signed [33:0] base = 0;
wire signed [17:0] high = mix - $signed(base[33:16]);
reg  signed [29:0] high_m;
always @(posedge clk) begin
	high_m <= high * $signed(12'd775);
	if (ce) begin
		base <= base + high_m;
		tun  <= high + high + high + (high >>> 1) + (high >>> 3);
		out  <= port_c[0] ? tun : mix;
	end
end

endmodule
