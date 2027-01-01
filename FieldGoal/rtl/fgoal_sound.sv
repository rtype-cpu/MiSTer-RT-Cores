//============================================================================
//  Field Goal sound: the analog part of Taito's drawing AFR00002
//
//  The voltages of the capacitors are calculated 78,633 times a second
//  (10.065 MHz / 128). Voltages have 12 bits after the point (4096 = 1 V),
//  those of the slow capacitors 20.
//
//    SX1  gated tones from the line counter: walls, paddle, the helmets
//    SX2  music, one bit from the program
//    SX3  TARGET: a 555 with three resistors in turn
//    SX4  DOWN: LM3900 oscillator with a bridged T and a second one as gate
//    SX5  GAME ON: 0 silences the mixer
//    SX6  LAUGH: 566 oscillator, gliding, with an MC3340 as volume control
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// All sounds are built from the drawing of the sound circuits in the manual; MAME does not
// model them.
module fgoal_sound
(
	input                    clk,
	input                    ce10,
	input                    reset,
	input                    pause,
	input              [7:0] v,
	input              [7:0] snd1,
	input              [5:0] snd2,
	output reg signed [15:0] audio
);

// volume controls on the board, value 4096 = 1: input voltage to mixer output. VR1 and VR2 fully up, the others half
localparam signed [12:0] G1 = 13'sd403, G2 = 13'sd403, G3 = 13'sd1548, G4 = 13'sd1970, G6 = 13'sd1552;
localparam [19:0] DOWN_INC = 20'd69982;                        // 328 Hz (VR8 at 1 kohm)

reg  [6:0] div = 0;
reg  [3:0] st = 15;
always @(posedge clk) begin
	if (st != 15) st <= st + 1'd1;
	if (ce10) begin div <= div + 1'd1; if (&div & ~pause) st <= 0; end
	if (reset) begin div <= 0; st <= 15; end
end
wire tick = st == 0;

////////////////////   SX1, SX2   ////////////////////

wire sx1 = |(snd1[7:1] & {v[4], v[6], v[5], v[4], v[7], v[2], v[3]});
wire sx2 = ~snd1[0];

////////////////////   SX3   ////////////////////

wire       sx3 = snd2[5];
reg [12:0] c3  = 0;                                            // 82 kohm, 1 uF: 56.8 ms
wire       c3e = c3 == 13'd4467;
reg  [2:0] n3  = 0;
reg signed [23:0] cap3 = 0;                                    // 0.1 uF
reg        dis3 = 0;
wire       on3 = n3 == 1 || n3 == 3 || n3 == 7;                // LS42 outputs 1, 3, 7: 40, 68, 100 kohm
wire [15:0] k3 = dis3 ? 16'd28448 : n3 == 1 ? 16'd18393 : n3 == 3 ? 16'd14817 : 16'd12123;
wire signed [24:0] d3 = (dis3 ? 25'sd0 : 25'sd4718592) - cap3; // charged from 4.5 V, behind a diode
wire signed [41:0] m3 = d3 * $signed({1'b0, k3});
reg signed [23:0] f3a = 0, f3b = 0;                            // 100 ohm with 4.7 uF, 100 ohm with 10 uF
wire signed [23:0] in3 = (sx3 & ~dis3) ? 24'sd3565158 : 24'sd0;// 3.4 V
wire signed [25:0] e3a = in3 - (f3a <<< 1) + f3b, e3b = f3a - f3b;
wire signed [37:0] p3a = e3a * 12'sd1773, p3b = e3b * 12'sd833;

always @(posedge clk) if (reset) begin c3 <= 0; n3 <= 0; cap3 <= 0; dis3 <= 0; f3a <= 0; f3b <= 0; end
else begin
	if (tick) begin
		c3 <= c3e ? 13'd0 : c3 + 1'd1;
		if (c3e) n3 <= n3 + 1'd1;
		if (on3 | dis3) cap3 <= cap3 + 24'(m3 >>> 24);
		f3a <= f3a + 24'(p3a >>> 16);
		f3b <= f3b + 24'(p3b >>> 16);
	end
	if (st == 1) begin
		if (cap3 > 24'sd3495253) dis3 <= 1;                    // 2/3 and 1/3 of 5 V
		if (cap3 < 24'sd1747627) dis3 <= 0;
	end
	if (!sx3) begin n3 <= 0; if (st == 1) dis3 <= 1; end
end

////////////////////   SX4   ////////////////////

wire       sx4 = snd2[4];
reg [23:0] ph4 = 0;
reg [14:0] amp4 = 15'd2048;                                    // the oscillation grows until the output is at its limits
wire       neg4 = ph4[23];
wire [10:0] q4 = ph4[22:12];
wire [21:0] par4 = q4 * (12'd2048 - {1'b0, q4});               // half a sine as a parabola, 1048576 at the top
reg  [10:0] sin4;
reg  [25:0] pr4;
reg signed [15:0] vo4;
reg signed [19:0] r4;
reg signed [15:0] out4 = 0;
wire signed [15:0] w4 = 16'sd7373 + (neg4 ? -$signed({2'b00, pr4[23:10]}) : $signed({2'b00, pr4[23:10]}));
always @(posedge clk) begin
	if (tick) begin
		ph4 <= sx4 ? ph4 + DOWN_INC : 24'd0;
		if (!sx4) amp4 <= 15'd2048; else if (amp4 < 15'd12288) amp4 <= amp4 + amp4[14:10];
	end
	if (st == 1) sin4 <= par4[20] ? 11'd1023 : {1'b0, par4[19:10]};
	if (st == 2) pr4 <= sin4 * amp4;
	if (st == 3) vo4 <= !sx4 ? 16'sd17203 : w4 < 16'sd410 ? 16'sd410 : w4 > 16'sd17203 ? 16'sd17203 : w4;   // 0.1 to 4.2 V
	// second amplifier: 0.5 V + 680 kohm x (3.4 - 1.7 uA) - 3.09 x (Vo - 0.5 V)
	if (st == 4) r4 <= 20'sd4735 - 20'(((vo4 - 16'sd2048) * 30'sd3165) >>> 10);
	if (st == 5) out4 <= r4 < 0 ? 16'sd0 : r4[15:0];
end

////////////////////   SX6   ////////////////////

wire       sx6 = snd2[1];
reg        old6 = 0, run6 = 0;
reg [13:0] c6 = 0;                                             // 27 kohm, 6.8 uF: 127 ms
wire       c6e = c6 == 14'd10004;
reg  [3:0] n6 = 0;
wire       low6 = n6[0] | n6[3];
reg signed [24:0] vs6 = 0, vn6 = 0, vb6 = 0;                   // 4.7 uF, 1 uF, base; 20 bits after the point
wire signed [25:0] a6 = 26'sd12582912 - vs6, b6 = vs6 - vb6, e6 = vb6 - vn6;
wire signed [38:0] pa6 = a6 * 13'sd454, pb6 = b6 * 13'sd1164, pe6 = e6 * 13'sd3138;
wire signed [42:0] pc6 = vs6 * 18'sd34570 + vn6 * 18'sd19825;
wire signed [24:0] vb6n = 25'(pc6 >>> 16) + 25'sd106955;
reg [14:0] ve6 = 0;                                            // emitter: pitch and volume
wire signed [24:0] ve6n = (vb6 >>> 8) - 25'sd2458;
reg [23:0] ph6 = 0;
wire [25:0] inc6 = ve6 * 11'd1819;                             // 136.4 Hz for each volt
wire [13:0] saw6 = ph6[23] ? ~ph6[22:9] : ph6[22:9];
reg signed [14:0] tri6;                                        // +-1.2 V
reg  [15:0] att6;
wire [15:0] over6 = ve6 > 15'd14336 ? {1'b0, ve6} - 16'd14336 : 16'd0;   // from 3.5 V on 36 dB less for each volt
reg signed [17:0] g6;
reg signed [30:0] pr6;
reg signed [15:0] out6 = 0;
wire signed [30:0] s6 = (pr6 >>> 12) >>> att6[15:12];
always @(posedge clk) if (reset) begin run6 <= 0; n6 <= 0; c6 <= 0; vs6 <= 25'sd7969178; vn6 <= 25'sd5662310; vb6 <= 25'sd5662310; ph6 <= 0; end
else begin
	old6 <= sx6;
	if (sx6 & ~old6) run6 <= 1;
	if (!run6) n6 <= 0;
	if (tick) begin
		c6 <= c6e ? 14'd0 : c6 + 1'd1;
		if (run6 & c6e) begin if (n6 == 9) begin n6 <= 0; run6 <= 0; end else n6 <= n6 + 1'd1; end
		vs6 <= vs6 + 25'(pa6 >>> 24) - 25'(pb6 >>> 24);
		vn6 <= low6 ? 25'sd314573 : vn6 + 25'(pe6 >>> 24);
	end
	if (st == 2) vb6 <= vb6n > 25'sd5662310 ? 25'sd5662310 : vb6n;     // the transistor is fully on from here
	if (st == 3) ve6 <= ve6n < 0 ? 15'd0 : ve6n[14:0];
	if (st == 4) begin ph6 <= ph6 + inc6[25:8]; att6 <= over6 * 3'd6; end
	if (st == 5) tri6 <= 15'(((($signed({1'b0, saw6}) - 15'sd8192) * 28'sd1229)) >>> 11);
	if (st == 6) g6 <= 18'sd18309 - $signed({5'd0, att6[11:0], 1'b0}) - $signed({8'd0, att6[11:2]});      // 4.47 x (1 - f / 2)
	if (st == 7) pr6 <= tri6 * g6;
	if (st == 8) out6 <= s6 > 31'sd12288 ? 16'sd12288 : s6 < -31'sd12288 ? -16'sd12288 : s6[15:0];
end

////////////////////   mixer and output   ////////////////////

reg signed [31:0] sum;
reg signed [31:0] lp = 0;                                      // coupling capacitors, 3 Hz
wire signed [31:0] ac = sum - (lp >>> 12);
reg signed [15:0] x = 0;
reg signed [27:0] vc1 = 0, vc2 = 0;                            // 0.1 uF each, 20 bits after the point
reg signed [27:0] y = 0;
wire signed [27:0] x20 = {{4{x[15]}}, x, 8'd0};
wire signed [27:0] mixd = 28'sd0 + x20 - vc1 + vc2;
wire signed [45:0] py = mixd * 17'sd26214;
wire signed [45:0] p1 = (x20 - vc1 - y) * 17'sd833, p2 = (y - vc2) * 17'sd833;
wire signed [27:0] ys = y >>> 6;                               // 4 times
always @(posedge clk) if (reset) begin lp <= 0; x <= 0; vc1 <= 0; vc2 <= 0; y <= 0; audio <= 0; end
else begin
	if (st == 9) sum <= (32'(sx1 ? 16'sd13926 : 16'sd0) * G1 + 32'(sx2 ? 16'sd20480 : 16'sd0) * G2
	                   + 32'(16'(f3b >>> 8)) * G3 + 32'(out4) * G4 + 32'(out6) * G6) >>> 12;
	if (st == 10) begin
		lp <= lp + ac;
		x <= !snd2[3] ? 16'sd0 : ac > 32'sd10240 ? 16'sd0 : ac < -32'sd6963 ? 16'sd17203 : 16'(32'sd10240 - ac);
	end
	if (st == 11) y <= 28'(py >>> 16);
	if (st == 12) begin vc1 <= vc1 + 28'(p1 >>> 16); vc2 <= vc2 + 28'(p2 >>> 16); end
	if (st == 13) audio <= ys > 28'sd32767 ? 16'sd32767 : ys < -28'sd32767 ? -16'sd32767 : ys[15:0];
end

endmodule
