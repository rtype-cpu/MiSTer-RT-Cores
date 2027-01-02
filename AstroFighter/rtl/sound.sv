//============================================================================
//  Sound of the Data East Astro Fighter board
//
//  Astro Fighter (game 0): the discrete circuit of the Gremlin sound board
//  800-3017, worked out part by part from the drawing in the owner's manual.
//    - 555 timers: background hum, ship tone and refuelling tone
//    - LM566 oscillators with a falling voltage: player's shot, gas station shot
//    - both shots go through a bucket brigade delay with echo
//    - MM5837 noise, three envelopes and filters: the three explosions
//
//  Tomahawk 777 (game 2): the seven sounds of its own audio board, drawing 93-324
//  (Electro-Sport): sonar, UFO explosion, morse, missile, UFO, explosion and the
//  SN76477 for the UFO under water.
//  The first six follow the schematic of this board; MAME does not model them.
//  Not on the drawing, so chosen here: the sonar's feedback resistor (470K) and
//  R63 (10K), R33 (47K), R62 of the UFO (75K). The drawing numbers the wires to
//  IC6 and to the morse timer one too high; the names at IC13 are followed.
//
//  The effects of Space Fighter are not known.
//
//  The analog part is worked out once in 512 clocks (82.8 kHz) by one multiplier
//  that runs through a list of steps. Voltages are signed 8.24 numbers.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

// The sounds are worked out from the schematic in the owner's manual, part by part, and use no
// recordings.
module sound
(
	input             clk,          // 42.38 MHz
	input             reset,
	input             pause,
	input       [1:0] game,
	input             fire_high,    // player's shot with a ten times smaller capacitor
	input             wr1,          // 8006
	input             wr2,          // 8007
	input       [7:0] din,
	output reg [15:0] audio
);

localparam GAME_ASTROF = 2'd0, GAME_TOMAHAWK = 2'd2;

reg [7:0] p1, p2;
always @(posedge clk) begin
	if (wr1) p1 <= din;
	if (wr2) p2 <= din;
	if (reset) {p1, p2} <= 0;
end

reg [8:0] cnt = 0;
`ifdef VERILATOR
always @(posedge clk) if (~pause) cnt <= cnt + 2'd2;       // the simulation has half the clocks
`else
always @(posedge clk) if (~pause) cnt <= cnt + 1'd1;
`endif
wire tick   = ~pause & (cnt[5:0] == 0);    // 662 kHz
wire sample = ~pause & (cnt == 0);         // 82.8 kHz

// ---------------------------------------------------------------- 555 timers
//
// 47k to the supply, 22k to pin 7, 15k in the discharge path. At 662 kHz the output
// is high for 21.57 and low for 31.49 counts per nF.

wire lfo, hum, ship, refuel;

// slow oscillator, 1 uF: 33 ms on, 47 ms off. It stops the hum and the ship tone while low
timer555 ic8(clk, tick, 1'b1, 17'd21570, 17'd31490, lfo);

// 22 nF, a command adds 22 nF and another one 47 nF
reg [16:0] hum_h, hum_l;
always @(posedge clk) case (p1[1:0])
	0: {hum_h, hum_l} <= {17'd475,  17'd693};
	1: {hum_h, hum_l} <= {17'd949,  17'd1386};
	2: {hum_h, hum_l} <= {17'd1488, 17'd2173};
	3: {hum_h, hum_l} <= {17'd1963, 17'd2866};
endcase
timer555 ic9 (clk, tick, lfo & p1[3], hum_h, hum_l, hum);
timer555 ic10(clk, tick, lfo & p1[6], 17'd216, 17'd315, ship);
timer555 ic5 (clk, tick, p2[3],       17'd216, 17'd315, refuel);

// ---------------------------------------------------------------- noise

reg [16:0] noise = 1;
always @(posedge clk) if (sample) noise <= {noise[15:0], noise[16] ^ noise[13]};

// ---------------------------------------------------------------- SN76477
//
// The slow triangle (about 8 Hz) sets the upper limit
// of a faster one. The output is the direction of the faster one.

reg [25:0] slf = 26'd5536482, vco = 26'd5536482;
reg        slf_down = 0, vco_down = 0;
localparam SLF_MIN = 26'd5536482, SLF_MAX = 26'd39762002, VCO_ABOVE = 26'd5872026;
always @(posedge clk) if (tick) begin
	slf <= slf_down ? slf - 26'd902 : slf + 26'd831;
	if (slf >= SLF_MAX) slf_down <= 1;
	if (slf <= SLF_MIN) slf_down <= 0;
	vco <= vco_down ? vco - 26'd71175 : vco + 26'd71175;
	if (vco >= slf + VCO_ABOVE) vco_down <= 1;
	if (vco <= SLF_MIN)         vco_down <= 0;
end

// ---------------------------------------------------------------- Tomahawk 777
//
// 555 timers of drawing 93-324, in counts of 662 kHz

// IC8: 1K, 47K, 2.2 uF, 6.9 Hz. It counts the sonar and bends the UFO explosion.
wire clock7;
timer555 t_ic8(clk, tick, 1'b1, 17'd48467, 17'd47463, clock7);

// IC3 halves it, IC4 counts to ten: a ping of 73 ms at the counts 1, 2, 4 and 9
reg       clock7_old = 0, half = 0;
reg [3:0] count = 0;
always @(posedge clk) begin
	clock7_old <= clock7;
	if (clock7 & ~clock7_old) begin
		half <= ~half;
		if (~half) count <= (count == 9) ? 4'd0 : count + 1'd1;
	end
end
wire ping = clock7 & half & (count == 1 || count == 2 || count == 4 || count == 9) & p1[0];

// IC6: 47K, 100K, 4700 pF, with 150K from IC8: 1302 and 777 Hz
wire burst;
timer555 t_ic6(clk, tick, 1'b1, clock7 ? 17'd293 : 17'd637, 17'd216, burst);

// morse: 47K, 75K, 0.01 uF, 732 Hz
wire morse;
timer555 t_morse(clk, tick, p1[2], 17'd560, 17'd344, morse);

// IC9, missile: 56K, 100K, 2200 pF. 10 uF at the control pin: from 3160 down to 2340 Hz
wire       missile;
reg [16:0] missile_h;
always @(posedge clk) missile_h <= 17'd182 - ((r[VFIRE][24:18] * 7'd73) >> 6);
timer555 t_ic9(clk, tick, 1'b1, missile_h, 17'd101, missile);

// IC12, UFO: 47K, 47K, 0.01 uF, 1023 Hz, bent to 950 Hz by IC11
wire ufo_lfo, ufo;
timer555 t_ic11(clk, tick, 1'b1,  17'd94900, 17'd47450, ufo_lfo);
timer555 t_ic12(clk, tick, p1[4], ufo_lfo ? 17'd481 : 17'd431, 17'd216, ufo);

// ---------------------------------------------------------------- list of steps
//
// Every step: r[d] = r[c] + (a - r[s]) * b, limited to lo..hi

reg signed [31:0] r[0:31];
initial for (integer i = 0; i < 32; i = i + 1) r[i] = 0;

localparam [4:0]
	ZERO = 0,  HUM1 = 1,  HUM2 = 2,  SHP1 = 3,  SHP2 = 4,  VFIRE = 5, VGAS = 6, XFIRE = 7,
	XGAS = 8,  PFIRE = 9, PGAS = 10, TMP = 11,  NODE = 12, LP1 = 13,  LP2 = 14, LP3 = 15,
	EA = 16,   ES = 17,   EG = 18,   A1 = 19,   A2 = 20,   S1 = 21,   S2 = 22,  G1 = 23,
	G2 = 24,   MIX = 25,  DC = 26,   GAIN = 27, OUT = 28,  GN = 29;

// sources that are not registers
localparam [5:0]
	X_HUM = 32, X_SHIP = 33, X_REF = 34, X_CHG = 35, X_BBD = 36, X_ON = 37, X_SN = 38,
	X_NA = 39,  X_NS = 40,   X_NG = 41,  X_TF = 42,  X_TG = 43,  X_ZERO = 44, X_06 = 45, X_ONE = 46,
	X_43 = 47,  X_036 = 48,  X_084 = 49, X_MIS = 50, X_UEX = 51, X_MOR = 52, X_UFO = 53, X_NT = 54,
	X_PING = 55, X_SON = 56;

localparam [2:0] L_NONE = 0, L_WRAP = 1, L_SWEEP = 2, L_ONE = 3, L_NODE = 4, L_AMP = 5, L_OPAMP = 6, L_PM1 = 7;

function signed [31:0] V(input integer milli); V = (milli * 16777) + (milli * 27) / 125; endfunction

reg  [5:0] a_sel;
reg  [4:0] s_sel, c_sel, d_sel;
reg signed [23:0] b;               // 65536 is 1.0
reg        b_reg;                  // b comes from r[GN]
reg  [2:0] lim;
reg        en;
reg  [5:0] step = 0;

reg  [5:0] slow = 0;
always @(posedge clk) if (sample) slow <= slow + 1'd1;
wire slow_now = slow == 0;         // the slow discharges move once in 64 samples

wire boom   = p1[2];
wire ch_a   = boom & p2[0], ch_s = boom & p2[1], ch_g = boom & p2[2];
wire astrof = game == GAME_ASTROF;

wire fire_low = r[VFIRE] < V(600);
wire gas_low  = r[VGAS]  < V(600);

`define OP(aa,ss,cc,dd,bb,ll) begin a_sel = aa; s_sel = ss; c_sel = cc; d_sel = dd; b = bb; lim = ll; end

always @(*) begin
	`OP(X_ZERO, ZERO, ZERO, ZERO, 0, L_NONE)
	b_reg = 0;
	en = 1;
	if (game == GAME_TOMAHAWK) case (step)
		// missile: the two capacitors, volume of the MC3340
		// (step 0 is no place for a step that depends on slow_now: it changes there)
		29: if (p1[3])         `OP(X_ONE,  VFIRE, VFIRE, VFIRE, 787, L_NONE)
		    else if (slow_now) `OP(X_ZERO, VFIRE, VFIRE, VFIRE, 393, L_NONE)
		    else en = 0;
		1:  if (p1[3])         `OP(X_43,   VGAS,  VGAS,  VGAS,  240, L_NONE)
		    else if (slow_now) `OP(X_036,  VGAS,  VGAS,  VGAS,  172, L_NONE)
		    else en = 0;
		2:  `OP(X_084, VGAS,  ZERO, XFIRE, -76218, L_ONE)
		3:  `OP(XFIRE, ZERO,  ZERO, GN,   65536, L_NONE)
		4:  begin `OP(XFIRE, ZERO, ZERO, GN, 0, L_ONE) b_reg = 1; end
		5:  begin `OP(X_MIS, ZERO, ZERO, MIX, 0, L_NONE) b_reg = 1; end
		6:  `OP(MIX,   ZERO, ZERO, MIX,  18678, L_NONE)

		// UFO explosion: 10 uF, 15K
		7:  if (p1[1])         `OP(X_ONE,  ES, ES, ES, 3500, L_NONE)
		    else if (slow_now) `OP(X_ZERO, ES, ES, ES, 338,  L_NONE)
		    else en = 0;
		8:  `OP(ES,    ZERO, ZERO, GN,   65536, L_NONE)
		9:  begin `OP(X_UEX, ZERO, ZERO, TMP, 0, L_NONE) b_reg = 1; end
		10: `OP(TMP,   ZERO, MIX,  MIX,  91914, L_NONE)

		11: `OP(X_MOR, ZERO, MIX,  MIX,  29983, L_NONE)
		12: `OP(X_UFO, ZERO, MIX,  MIX,  7373,  L_NONE)
		13: `OP(X_SN,  ZERO, MIX,  MIX,  30474, L_NONE)

		// explosion: 3.3 uF and 220K, three filters, amplifier that overloads
		14: if (p1[6])         `OP(X_43,   EG, EG, EG, 240, L_NONE)
		    else if (slow_now) `OP(X_ZERO, EG, EG, EG, 70,  L_NONE)
		    else en = 0;
		15: `OP(X_NT,  G1,   G1,   G1,   247,   L_NONE)       // 32K, 0.1 uF
		16: `OP(G1,    S1,   S1,   S1,   766,   L_NONE)       // 22K, 22K, 0.047 uF, 0.01 uF
		17: `OP(S2,    S1,   S1,   S1,   766,   L_NONE)
		18: `OP(S1,    S2,   S1,   S1,   3599,  L_NONE)
		19: `OP(S1,    S2,   S2,   S2,   3599,  L_NONE)
		20: `OP(S2,    G2,   G2,   G2,   528,   L_NONE)       // 0.1 uF, 15K
		21: `OP(S2,    G2,   ZERO, TMP,  40 * 65536, L_AMP)
		22: `OP(TMP,   ZERO, MIX,  MIX,  12124, L_NONE)

		// sonar: swings up and dies away with 10 ms, 1055 Hz
		23: `OP(X_PING, A1,  A1,   A1,   77,    L_NONE)
		24: `OP(X_ONE, ZERO, PFIRE, PFIRE, 213941, L_WRAP)
		25: `OP(A1,    ZERO, ZERO, GN,   65536, L_NONE)
		26: begin `OP(X_SON, ZERO, ZERO, TMP, 0, L_NONE) b_reg = 1; end
		27: `OP(TMP,   A2,   A2,   A2,   4790,  L_NONE)
		28: `OP(A2,    ZERO, MIX,  MIX,  114688, L_NONE)

		// coupling capacitor, operational amplifier, mute transistor
		48: `OP(MIX,   DC,   DC,   DC,   100, L_NONE)
		49: `OP(MIX,   DC,   ZERO, OUT,  65536, L_OPAMP)
		50: `OP(X_ON,  GAIN, GAIN, GAIN, 400, L_NONE)
		51: `OP(GAIN,  ZERO, ZERO, GN,   65536, L_NONE)
		52: begin `OP(OUT, ZERO, ZERO, OUT, 0, L_NONE) b_reg = 1; end
		default: en = 0;
	endcase
	else case (step)
		// hum and ship tone: two RC stages of 22k, 10 nF loading each other: 276 and 1894 Hz
		0:  `OP(X_HUM,  HUM1, HUM1, HUM1, 1359, L_NONE)
		1:  `OP(HUM1,   HUM2, HUM2, HUM2, 8775, L_NONE)
		2:  `OP(X_SHIP, SHP1, SHP1, SHP1, 1359, L_NONE)
		3:  `OP(SHP1,   SHP2, SHP2, SHP2, 8775, L_NONE)

		// shot capacitors: charged through 1k, discharged through 100k and the transistor's base
		4:  if (p1[5])         `OP(X_CHG,  VFIRE, VFIRE, VFIRE, 360, L_NONE)
		    else if (slow_now) `OP(X_ZERO, VFIRE, VFIRE, VFIRE, fire_low ? 230 : 336, L_NONE)
		    else en = 0;
		5:  if (p1[4])         `OP(X_CHG,  VGAS,  VGAS,  VGAS,  792, L_NONE)
		    else if (slow_now) `OP(X_ZERO, VGAS,  VGAS,  VGAS,  gas_low ? 507 : 737, L_NONE)
		    else en = 0;

		// voltage across the LM566's timing resistor: 20 times what is above 0.6 V, 3.9 V at most
		6:  `OP(X_06, VFIRE, ZERO, XFIRE, -20 * 65536, L_SWEEP)
		7:  `OP(X_06, VGAS,  ZERO, XGAS,  -20 * 65536, L_SWEEP)

		// oscillators: 61.7 Hz and 1313 Hz per volt
		8:  `OP(XFIRE, ZERO, PFIRE, PFIRE, fire_high ? 125123 : 12512, L_WRAP)
		9:  `OP(XGAS,  ZERO, PGAS,  PGAS,  266219, L_WRAP)

		// player's shot: triangle, attenuator (closes when the voltage falls), 0.39 V p-p
		10: `OP(XFIRE, ZERO, ZERO, TMP, 50412, L_ONE)
		11: `OP(TMP,   ZERO, ZERO, GN,  65536, L_NONE)
		12: begin `OP(TMP, ZERO, ZERO, TMP, 0, L_ONE) b_reg = 1; end
		13: `OP(TMP,   ZERO, ZERO, GN,  65536, L_NONE)
		14: `OP(X_TF,  ZERO, ZERO, TMP, 98304, L_PM1)
		15: begin `OP(TMP, ZERO, ZERO, TMP, 0, L_NONE) b_reg = 1; end
		16: `OP(TMP,   ZERO, ZERO, NODE, 12780, L_NONE)

		// gas station shot, 1.5 V p-p
		17: `OP(XGAS,  ZERO, ZERO, TMP, 50412, L_ONE)
		18: `OP(TMP,   ZERO, ZERO, GN,  65536, L_NONE)
		19: begin `OP(TMP, ZERO, ZERO, TMP, 0, L_ONE) b_reg = 1; end
		20: `OP(TMP,   ZERO, ZERO, GN,  65536, L_NONE)
		21: `OP(X_TG,  ZERO, ZERO, TMP, 98304, L_PM1)
		22: begin `OP(TMP, ZERO, ZERO, TMP, 0, L_NONE) b_reg = 1; end
		23: `OP(TMP,   ZERO, NODE, NODE, 49152, L_NONE)

		// echo: part of the delayed signal goes back in
		24: `OP(LP3,   ZERO, NODE, NODE, 26608, L_NODE)
		25: `OP(X_BBD, LP1,  LP1,  LP1,  11495, L_NONE)
		26: `OP(LP1,   LP2,  LP2,  LP2,  10040, L_NONE)
		27: `OP(LP2,   LP3,  LP3,  LP3,  33672, L_NONE)

		// explosion capacitors 1, 3.3 and 6.8 uF
		28: if (ch_a)          `OP(X_CHG,  EA, EA, EA, 792, L_NONE)
		    else if (slow_now) `OP(X_ZERO, EA, EA, EA, 75,  L_NONE)
		    else en = 0;
		29: if (ch_s)          `OP(X_CHG,  ES, ES, ES, 240, L_NONE)
		    else if (slow_now) `OP(X_ZERO, ES, ES, ES, 47,  L_NONE)
		    else en = 0;
		30: if (ch_g)          `OP(X_CHG,  EG, EG, EG, 116, L_NONE)
		    else if (slow_now) `OP(X_ZERO, EG, EG, EG, 45,  L_NONE)
		    else en = 0;

		// noise with that height, two low-pass stages (2.2, 22 and 33 nF), amplifier
		31: `OP(X_NA,  A1,   A1,   A1,   1636,  L_NONE)
		32: `OP(A1,    A2,   A2,   A2,   14339, L_NONE)
		33: `OP(X_NS,  S1,   S1,   S1,   165,   L_NONE)
		34: `OP(S1,    S2,   S2,   S2,   1597,  L_NONE)
		35: `OP(X_NG,  G1,   G1,   G1,   110,   L_NONE)
		36: `OP(G1,    G2,   G2,   G2,   1066,  L_NONE)

		// mixer
		37: `OP(X_REF, ZERO, ZERO, MIX,  15860, L_NONE)
		38: `OP(HUM2,  ZERO, MIX,  MIX,  20185, L_NONE)
		39: `OP(SHP2,  ZERO, MIX,  MIX,  5964,  L_NONE)
		40: `OP(LP3,   ZERO, MIX,  MIX,  80019, L_NONE)
		41: `OP(A2,    ZERO, ZERO, TMP,  54 * 65536, L_AMP)
		42: `OP(TMP,   ZERO, MIX,  MIX,  1671,  L_NONE)
		43: `OP(S2,    ZERO, ZERO, TMP,  54 * 65536, L_AMP)
		44: `OP(TMP,   ZERO, MIX,  MIX,  29491, L_NONE)
		45: `OP(G2,    ZERO, ZERO, TMP,  54 * 65536, L_AMP)
		46: `OP(TMP,   ZERO, MIX,  MIX,  20316, L_NONE)
		47: if (~astrof) `OP(X_ZERO, ZERO, ZERO, MIX, 0, L_NONE)      // Space Fighter: not known
		    else en = 0;

		// coupling capacitor, operational amplifier, mute transistor
		48: `OP(MIX,   DC,   DC,   DC,   100, L_NONE)
		49: `OP(MIX,   DC,   ZERO, OUT,  65536, L_OPAMP)
		50: `OP(X_ON,  GAIN, GAIN, GAIN, 400, L_NONE)
		51: `OP(GAIN,  ZERO, ZERO, GN,   65536, L_NONE)
		52: begin `OP(OUT, ZERO, ZERO, OUT, 0, L_NONE) b_reg = 1; end
		default: en = 0;
	endcase
end

// ---------------------------------------------------------------- delay line
//
// MN3008, 2048 stages at about 12.8 kHz: 80 ms

reg signed [15:0] bbd[0:1023];
reg signed [15:0] bbd_out;
reg         [9:0] bbd_a = 0;
reg         [2:0] bbd_div = 0;
always @(posedge clk) begin
	bbd_out <= bbd[bbd_a];
	if (sample) begin
		bbd_div <= (bbd_div == 6) ? 3'd0 : bbd_div + 1'd1;
		if (bbd_div == 6) begin
			bbd[bbd_a] <= r[NODE][26:11];
			bbd_a <= (bbd_a == 945) ? 10'd0 : bbd_a + 1'd1;
		end
	end
end
initial for (integer i = 0; i < 1024; i = i + 1) bbd[i] = 0;

// ---------------------------------------------------------------- the machine

function signed [31:0] triangle(input [31:0] p);       // phase to a triangle of +-1 V
	reg [23:0] t;
	begin
		t = p[31] ? ~p[30:7] : p[30:7];
		triangle = $signed({7'd0, t, 1'b0}) - 32'sd16777216;
	end
endfunction

reg signed [31:0] a_mux;
always @(*) case (a_sel)
	X_HUM:   a_mux = hum    ? V(3500) : 0;
	X_SHIP:  a_mux = ship   ? V(3500) : 0;
	X_REF:   a_mux = refuel ? V(3500) : 0;
	X_CHG:   a_mux = V(2750);
	X_BBD:   a_mux = {{5{bbd_out[15]}}, bbd_out, 11'd0};
	X_ON:    a_mux = p1[7] ? V(1000) : 0;
	X_SN:    a_mux = (game == GAME_TOMAHAWK && p1[5]) ? (vco_down ? V(1000) : -V(1000)) : 0;
	X_NA:    a_mux = noise[0] ? r[EA] >>> 1 : -(r[EA] >>> 1);
	X_NS:    a_mux = noise[0] ? r[ES] >>> 1 : -(r[ES] >>> 1);
	X_NG:    a_mux = noise[0] ? r[EG] >>> 1 : -(r[EG] >>> 1);
	X_TF:    a_mux = triangle(r[PFIRE]);
	X_TG:    a_mux = triangle(r[PGAS]);
	X_06:    a_mux = V(600);
	X_ONE:   a_mux = V(1000);
	X_43:    a_mux = V(4300);
	X_036:   a_mux = V(360);
	X_084:   a_mux = V(840);
	X_MIS:   a_mux = missile ? V(1000) : -V(1000);
	X_UEX:   a_mux = burst   ? V(1000) : -V(1000);
	X_MOR:   a_mux = morse   ? V(1000) : 0;
	X_UFO:   a_mux = ufo     ? V(1000) : 0;
	X_NT:    a_mux = (r[EG] < V(600)) ? 0 : noise[0] ? r[EG] - V(600) : V(600) - r[EG];
	X_PING:  a_mux = ping ? V(1000) : 0;
	X_SON:   a_mux = triangle(r[PFIRE]);
	default: a_mux = a_sel[5] ? 0 : r[a_sel[4:0]];
endcase

reg signed [31:0] lo, hi;
always @(*) case (lim)
	L_SWEEP: {lo, hi} = {32'd0,     V(3900)};
	L_ONE:   {lo, hi} = {32'd0,     V(1000)};
	L_PM1:   {lo, hi} = {-V(1000),  V(1000)};
	L_NODE:  {lo, hi} = {-V(3000),  V(3000)};
	L_AMP:   {lo, hi} = {-V(6000),  V(6000)};
	L_OPAMP: {lo, hi} = {-V(3500),  V(3500)};
	default: {lo, hi} = {32'h80000000, 32'h7fffffff};
endcase

reg signed [31:0] diff, add, res;
reg signed [23:0] bq;
reg signed [50:0] prod;
wire signed [39:0] full = add + (prod >>> 11);
wire [2:0] ph = cnt[2:0];

always @(posedge clk) if (~pause) begin
	case (ph)
		0: begin
			diff <= a_mux - r[s_sel];
			add  <= r[c_sel];
			bq   <= b_reg ? r[GN][31:8] : b;
		end
		2: prod <= $signed(diff[31:5]) * bq;
		4: res  <= (lim == L_WRAP) ? full[31:0] : (full < lo) ? lo : (full > hi) ? hi : full[31:0];
		6: begin
			if (en) r[d_sel] <= res;
			step <= (cnt[8:3] == 63) ? 6'd0 : step + (step != 63);
		end
		default: ;
	endcase

	if (cnt == 0) audio <= r[OUT][26:11];       // 3.5 V: 7/8 of full scale
end
endmodule

module timer555
(
	input        clk, tick, run,
	input [16:0] high, low,
	output reg   q
);
reg [16:0] n = 0;
initial q = 0;
always @(posedge clk) if (tick) begin
	n <= n + 1'd1;
	if (~run)                          {q, n} <= 0;
	else if (n >= (q ? high : low))    begin q <= ~q; n <= 0; end
end
endmodule
