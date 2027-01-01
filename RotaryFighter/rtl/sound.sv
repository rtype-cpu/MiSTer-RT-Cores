// made by tools/mksound.py
//============================================================================
//  Space Stranger I/O board sounds (fig. 11 to 17 of the service manual).
//
//  Each circuit is worked out as voltages, one step every 5 us. LM3900 stages
//  are taken as ideal current differencing amplifiers with rails at 0 and 14 V
//  and inputs at 0.6 V. The trimmers VR1 to VR7 are taken as half way up.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

// The sounds are worked out from the schematics in the service manual; this differs from MAME,
// which plays samples.
module sound
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	input             rot,

	input             ufo, shot, base, hit, bonus, ufo_hit,
	input       [3:0] step,
	input             enable,       // amplifier on
	input             c9n,          // line counter bit 4, inverted: 488 Hz

	output reg signed [15:0] audio
);

// constants: one volt is 262144, one step is 5 us, factors are 65536 = 1

reg [7:0] div = 0;
reg       c1 = 0, c2 = 0, c3 = 0;
always @(posedge clk) if(~pause) begin
	div <= div == 199 ? 8'd0 : div + 1'd1;
	c1  <= div == 0;
	c2  <= c1;
	c3  <= c2;
end
wire      ce = c1 & ~pause, ce2 = c2 & ~pause, ce3 = c3 & ~pause;

// a * k / 65536
function logic signed [23:0] mul(input logic signed [23:0] a, input [17:0] k);
	logic signed [42:0] p;
	p   = a * $signed({1'b0, k});
	mul = p >>> 16;
endfunction
function logic signed [23:0] clip(input signed [25:0] a);
	clip = a < 0 ? 24'sd0 : a > 24'sd3670016 /* 14.0 V */ ? 24'(24'sd3670016 /* 14.0 V */) : 24'(a);
endfunction

//////////////////////////// fig. 11, UFO flying: SN76477, slow triangle bends the square wave

// SLF 0.64 / (R91 C63) = 5.33 Hz from 0.33 to 2.37 V; VCO 0.64 / (R92 C53) at the low end
localparam SLF_D = 24'sd29 /* 2.0*2.04*0.64/(120.0e3*1.0e-6)*5e-6 V */;
localparam VCO_D = 24'sd4673 /* 2.0*2.39*0.64/(3.9e3*0.22e-6)*5e-6 V */;
reg signed [23:0] slf = 24'sd86508 /* 0.33 V */, vco = 24'sd86508 /* 0.33 V */;
reg  slf_up = 1, vco_up = 1;
always @(posedge clk) if(ce) begin
	slf <= slf_up ? slf + SLF_D : slf - SLF_D;
	if(slf >= 24'sd621281 /* 2.37 V */) slf_up <= 0;
	if(slf <= 24'sd86508 /* 0.33 V */) slf_up <= 1;
	vco <= vco_up ? vco + VCO_D : vco - VCO_D;
	if(vco >= slf + 24'sd91750 /* 0.35 V */) vco_up <= 0;
	if(vco <= 24'sd86508 /* 0.33 V */)       vco_up <= 1;
end
wire signed [23:0] s1 = ufo & vco_up ? 24'sd996147 /* 3.8 V */ : 0;

//////////////////////////// noise: 4006 shift register, 17 stages

reg [16:0] lfsr = 1;
reg [12:0] ncnt = 0;
always @(posedge clk) if(~pause) begin
	ncnt <= ncnt == 5322 ? 13'd0 : ncnt + 1'd1;      // 7515 Hz
	if(ncnt == 0) lfsr <= {lfsr[15:0], (lfsr[4] ^ lfsr[16]) | ~|lfsr};
end
wire noise = lfsr[12];

//////////////////////////// one shots: started by the rising edge

reg        shot1, base1, hit1;
reg        o_shot, o_base, o_hit;
reg [17:0] t_shot, t_base, t_hit;
localparam [17:0] T_01 = 5870 /* 0.02935/5e-6 */, T_22 = 129140 /* 0.6457/5e-6 */;   // 0.1 uF, 2.2 uF
always @(posedge clk) if(ce) begin
	o_shot <= shot; o_base <= base; o_hit <= hit;
	if(t_shot != 0) t_shot <= t_shot - 1'd1; else if(shot & ~o_shot) t_shot <= T_01;
	if(t_base != 0) t_base <= t_base - 1'd1; else if(base & ~o_base) t_base <= T_22;
	if(t_hit  != 0) t_hit  <= t_hit  - 1'd1; else if(hit  & ~o_hit)  t_hit  <= T_01;
	shot1 <= t_shot != 0; base1 <= t_base != 0; hit1 <= t_hit != 0;
	if(reset) begin
		{o_shot, o_base, o_hit} <= 3'b111;
		t_shot <= 0; t_base <= 0; t_hit <= 0;
	end
end

//////////////////////////// fig. 12, beam explosion: noise under a slow envelope

localparam BASE_K = 1974 /* DT/(680.0e3*1.0e-6)*65536.0*4096.0 */;
reg signed [35:0] base_e = 0;                     // 12 more bits, it falls slowly
wire signed [23:0] base_v = base_e[35:12];
reg signed [23:0] lp1 = 0, lp2 = 0;
wire signed [23:0] base_o = clip(base_v - 24'sd157286 /* 0.6 V */ - 24'sd1284506 /* 4.9 V */ - (noise ? 24'sd2988442 /* 11.4 V */ : 0) + 24'sd157286 /* 0.6 V */);
always @(posedge clk) if(ce) begin
	if(base1) base_e <= {24'sd3407872 /* 13.0 V */, 12'd0};
	else if(base_e > 0) base_e <= base_e - ((base_v * BASE_K) >>> 16);
	lp1 <= lp1 + mul(base_o - lp1, 5851 /* 65536.0*DT/(560.0*0.1e-6) */);
	lp2 <= lp2 + mul(lp1 - lp2,    482 /* 65536.0*DT/(6.8e3*0.1e-6) */);
	if(reset) begin base_e <= 0; lp1 <= 0; lp2 <= 0; end
end

//////////////////////////// fig. 12, beam shooting: a triangle shaken by the noise

// R106 4.7M envelope, R38 3.3M supply, R103/R104/R105 noise, R65 1M from the
// comparator, C56 330 pF; the comparator turns at 8.66 and 12.07 V
reg signed [23:0] env3 = 0, tri3 = 24'sd2359296 /* 9.0 V */, gate3 = 0;
reg  up3 = 1;
localparam K3 = 211 /* 65536.0*DT/(4.7e6*330.0e-12) */;
wire signed [23:0] down3 = 24'sd17332 /* 14.4/3.3e6/330.0e-12*5e-6 V */ + mul(env3, K3[17:0]) + (noise ? 24'sd3932 /* 0.99e-6/330.0e-12*5e-6 V */ : -24'sd3932 /* 0.99e-6/330.0e-12*5e-6 V */);
// 470K envelope against 560K square wave, then the gate of the next stage
wire signed [23:0] a3 = clip((env3 + (env3 >>> 3) + (env3 >>> 4)) - 24'sd783811 /* 2.99 V */ - (up3 ? 24'sd3512730 /* 13.4 V */ : 0) + 24'sd157286 /* 0.6 V */);
wire signed [23:0] b3 = clip(gate3 - 24'sd783811 /* 2.99 V */ - a3 + 24'sd157286 /* 0.6 V */);
reg signed [23:0] hp3 = 0;
wire signed [23:0] s3 = b3 - hp3;
always @(posedge clk) if(ce) begin
	if(shot1) env3 <= 24'sd3512730 /* 13.4 V */;
	else env3 <= env3 > 24'sd86 /* 14.4/(1.0e6*0.22e-6)*5e-6 V */ ? env3 - 24'sd86 /* 14.4/(1.0e6*0.22e-6)*5e-6 V */ : 24'sd0;
	tri3 <= tri3 - down3 + (up3 ? 24'sd53223 /* 13.4e-6/330.0e-12*5e-6 V */ : 0);
	if(tri3 >= 24'sd3164078 /* 12.07 V */) up3 <= 0;
	if(tri3 <= 24'sd2270167 /* 8.66 V */)  up3 <= 1;
	if(shot) gate3 <= 24'sd3617587 /* 13.8 V */;
	else gate3 <= gate3 - mul(gate3, 6 /* 65536.0*DT/(560.0e3*0.1e-6) */);
	hp3 <= hp3 + mul(b3 - hp3, 1638 /* 65536.0*DT/(200.0e3*1.0e-9) */);
	if(reset) begin env3 <= 0; gate3 <= 0; end
end

//////////////////////////// fig. 13 and 14: a slow triangle bends a fast one

// slow one between 2.04 and 10.97 V: 141 V/s up and 144 V/s down with 0.1 uF
reg signed [23:0] m4 = 24'sd786432 /* 3.0 V */, m5 = 24'sd786432 /* 3.0 V */, v4 = 24'sd1310720 /* 5.0 V */, v5 = 24'sd1310720 /* 5.0 V */, env4 = 0, env5 = 0;
reg  mu4 = 1, mu5 = 1, vu4 = 1, vu5 = 1;
localparam [17:0] K4U = 786 /* 65536.0*DT*1.12766e-6/470.0e-12 */, K4D = 697 /* 65536.0*DT*1.0e-6/470.0e-12 */;
localparam [17:0] K5U = 1120 /* 65536.0*DT*1.12766e-6/330.0e-12 */, K5D = 993 /* 65536.0*DT*1.0e-6/330.0e-12 */;
wire signed [23:0] c4 = m4 - 24'sd157286 /* 0.6 V */, c5 = m5 - 24'sd157286 /* 0.6 V */;
always @(posedge clk) if(ce) begin
	m4 <= mu4 ? m4 + 24'sd185 /* 141.0*5e-6 V */ : m4 - 24'sd189 /* 144.0*5e-6 V */;
	m5 <= mu5 ? m5 + 24'sd84 /* 141.0*5e-6/2.2 V */ : m5 - 24'sd86 /* 144.0*5e-6/2.2 V */;
	if(m4 >= 24'sd2875720 /* 10.97 V */) mu4 <= 0;
	if(m4 <= 24'sd534774 /* 2.04 V */)  mu4 <= 1;
	if(m5 >= 24'sd2875720 /* 10.97 V */) mu5 <= 0;
	if(m5 <= 24'sd534774 /* 2.04 V */)  mu5 <= 1;
	v4 <= vu4 ? v4 + mul(c4, K4U) : v4 - mul(c4, K4D);
	v5 <= vu5 ? v5 + mul(c5, K5U) : v5 - mul(c5, K5D);
	if(v4 >= 24'sd2726298 /* 10.4 V */) vu4 <= 0;
	if(v4 <= 24'sd335544 /* 1.28 V */) vu4 <= 1;
	if(v5 >= 24'sd2726298 /* 10.4 V */) vu5 <= 0;
	if(v5 <= 24'sd335544 /* 1.28 V */) vu5 <= 1;
	if(ufo_hit) env4 <= 24'sd3670016 /* 14.0 V */;
	else env4 <= env4 > 24'sd19 /* 14.4*5e-6 V */ ? env4 - 24'sd19 /* 14.4*5e-6 V */ : 24'sd0;
	if(hit1) env5 <= 24'sd3670016 /* 14.0 V */;
	else env5 <= env5 > 24'sd40 /* 14.4*5e-6/0.47 V */ ? env5 - 24'sd40 /* 14.4*5e-6/0.47 V */ : 24'sd0;
	if(reset) begin env4 <= 0; env5 <= 0; end
end
wire signed [23:0] s4 = clip(env4 - 24'sd951583 /* 3.63 V */ - v4 + 24'sd157286 /* 0.6 V */);
wire signed [23:0] s5 = clip(mul(env5, 79561 /* 65536.0*1.214 */) - 24'sd951583 /* 3.63 V */ - mul(v5, 94831 /* 65536.0*1.447 */) + 24'sd196608 /* 0.75 V */);

//////////////////////////// fig. 15, footsteps: 555, the resistor sets the pitch

reg signed [23:0] c6 = 24'sd786432 /* 3.0 V */, f1 = 0, f2 = 0;
reg  q6 = 1;
reg [17:0] k6;
always @(posedge clk) k6 <= step[3] ? 33 /* 65536.0*DT/(98.0e3*0.1e-6) */ : step[0] ? 23 /* 65536.0*DT/(144.0e3*0.1e-6) */ :
	step[2] ? 21 /* 65536.0*DT/(158.0e3*0.1e-6) */ : 19 /* 65536.0*DT/(176.0e3*0.1e-6) */;
always @(posedge clk) if(ce) begin
	if(~q6) c6 <= c6 - mul(c6, 44 /* 65536.0*DT/(75.0e3*0.1e-6) */);
	else if(|step) c6 <= c6 + mul(24'sd1153434 /* 4.4 V */ - c6, k6);
	if(c6 >= 24'sd873726 /* 3.333 V */) q6 <= 0;
	if(c6 <= 24'sd436994 /* 1.667 V */) q6 <= 1;
	f1 <= f1 + mul((q6 ? 24'sd917504 /* 3.5 V */ : 24'sd0) - f1, 697 /* 65536.0*5e-6/0.47e-3 */);
	f2 <= f2 + mul(f1 - f2, 164 /* 65536.0*5e-6/2.0e-3 */);
end

//////////////////////////// fig. 16, extended buzzer: 488 Hz chopped by a 555

// 100K, 47K. The manual says 0.1 uF, Space Invaders has 1 uF there; that is used.
reg [15:0] b7 = 0;
localparam [15:0] B7_H = 20374 /* 0.693*147.0e3*1.0e-6/5e-6 */, B7_L = 6514 /* 0.693*47.0e3*1.0e-6/5e-6 */;
always @(posedge clk) if(ce) b7 <= ~bonus ? 16'd0 : b7 == B7_H + B7_L ? 16'd0 : b7 + 1'd1;
wire signed [23:0] s7 = bonus & b7 < B7_H & c9n ? 24'sd917504 /* 3.5 V */ : 0;

//////////////////////////// fig. 17, amplifier

// 100K over the resistance from each source to the summing point
reg signed [27:0] sum;
reg signed [39:0] dc = 0;
wire signed [27:0] ac = sum - 28'(dc >>> 12);
reg  [8:0] vol = 0;
wire signed [37:0] amp = ac * $signed({1'b0, vol});
wire signed [37:0] pcm = amp >>> 14;                // 16 V p-p fills the range
always @(posedge clk) begin
	if(ce2) sum <= mul(s1, 41681 /* 65536.0*0.636 */) + mul(lp2, 75629 /* 65536.0*1.154 */) + mul(s3, 18678 /* 65536.0*0.285 */)
		+ mul(s4, 41681 /* 65536.0*0.636 */) + mul(s5, 41681 /* 65536.0*0.636 */) + mul(f2, 93061 /* 65536.0*1.42 */) + mul(s7, 29098 /* 65536.0*0.444 */);
	if(ce3) begin
		dc <= dc + ac;                              // 7.7 Hz high pass
		if(enable) begin if(~vol[8]) vol <= vol + 1'd1; end
		else if(vol != 0) vol <= vol - 1'd1;
		audio <= pcm > 32767 ? 16'sd32767 : pcm < -32768 ? 16'sh8000 : pcm[15:0];
	end
	if(reset) begin vol <= 0; dc <= 0; end
end

endmodule
