//============================================================================
//  Analog part of the Mad Alien sound board (DE-0047)
//
//  Port A of the sound chip switches its three channels to the mixing point,
//  directly or through two band filters and a difference amplifier. Port B runs
//  the two motors: 555 timers whose pitch is moved by a voltage, each with a
//  counter and resistors for the waveform.
//
//  Every 4 us all voltages of the capacitors make one step, one multiplication
//  after the other. Voltages have 28 bits of fraction, factors 24. Parts and
//  values are those of the schematic, R = 10K at timer 1F and the 1.27K at the
//  filters (with the switch) are from Derrick Renaud's BSD-3-Clause madalien_a.cpp.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The motor's first resistors sit at QA, QC and QD, from the schematic of the sound board;
// this differs from MAME, which has QA and QB.
//
// C24 is loaded by the mixing point and R63 counts once, from the schematic of the sound
// board; this differs from MAME.
//
// The three direct channels are equally loud, from the 270 ohm switches in the schematic; this
// differs from MAME, which weights them by their port bit.
module madalien_sound
(
	input             clk,
	input             ce_4m,
	input             reset,

	input       [7:0] a, b, c,          // sound chip, 0 to 1 V
	input       [7:0] pa, pb,

	input             mame_mix,         // simulation: the circuit as MAME has it, to compare

	output     [15:0] audio
);

localparam signed [35:0] V5 = 36'sd1342177280, V4_5 = 36'sd1207959552, V3_5 = 36'sd939524096, V3_33 = 36'sd894784853,
	V1_67 = 36'sd447392427, V2_4 = 36'sd644245094, CV0 = 36'sd277691851,
	TTL_2 = 36'sd456340275, TTL_3 = 36'sd304226850, EN_33 = 36'sd260765871, EN_22 = 36'sd391148807;

// 1 - exp(-4 us / RC), or 4 us / RC where several currents meet
localparam [29:0]
	K_1L_UP = 1142,    K_1L_DN = 1386,     // 26.7K, 22K and 2.2 uF
	K_1F_22 = 9241,    K_1F_15 = 11728,    K_1F_BOTH = 15687, K_1F_DN = 30476,   // 0.22 uF
	K_CR    = 143,                         // 100K, 4.7 uF
	K_1C_UP = 29447,   K_1C_DN = 92182,    // 69K, 22K and 0.033 uF
	K_A_IN  = 528416,  K_A_GND = 67109,    K_A_FB = 6711,     // 1.27K, 10K, 100K and 0.1 uF
	K_B_IN  = 777083,  K_B_GND = 98690,    K_B_FB = 9869,     // the same with 0.068 uF
	K_C24_IN = 61624,  K_C24_MIX = 203360, // 33K and 10K (the unit of the conductances) with 0.033 uF
	K_COUPLE = 286,    K_OUT = 4158599,    // 235K with 1 uF, 15K || 220K with 1000 pF
	G_SW = 16336140, G_B0 = 5667340, G_EN = 3954226, G_GAIN = 50840048, G_CV = 11570494;

// ---------------------------------------------------------------- state

reg signed [35:0] v1l, v1f, v1c, vcr, fa_a, fa_b, fc_a, fc_b, v24, vh, vo;
reg               ff1l, ff1f, ff1c;
reg         [3:0] cnt1, cnt2;
reg signed [35:0] cv2, diff, sum, vm;

wire signed [35:0] ua = {8'd0, a, a, a, a[7:4]};
wire signed [35:0] ub = {8'd0, b, b, b, b[7:4]};
wire signed [35:0] uc = {8'd0, c, c, c, c[7:4]};

// MAME multiplies the 270 ohm of the switches by the weight of their port bits too: 4.3K and 34.6K
wire signed [35:0] ub_sw = mame_mix ? (ub >>> 1) + (ub >>> 2) - (ub >>> 5) : ub;
wire signed [35:0] uc_sw = mame_mix ? (uc >>> 2) - (uc >>> 6) - (uc >>> 8) : uc;

function signed [35:0] rail(input signed [35:0] v);
	rail = v > V3_5 ? V3_5 : v < -V5 ? -V5 : v;
endfunction

// Band filter, with the voltages on its two capacitors. At the rail the input of the amplifier
// leaves 0 V, the capacitors keep what they have.
wire signed [35:0] oa  = rail(fa_a - fa_b), oc = rail(fc_a - fc_b);
wire signed [35:0] xa  = fa_b + oa,         xc = fc_b + oc;

wire signed [35:0] plus  = (pa[3] | (mame_mix & pa[2])) ? ub >>> 1 : 36'sd0;
// Two resistors at QA, QB. MAME gives 0 V for every count above 3, as its table ends there
wire               over  = mame_mix & |cnt1[3:2];
wire signed [35:0] vlow  = (cnt1[0] & ~over ? TTL_2 : 36'sd0) + (cnt1[1] & ~over ? TTL_2 : 36'sd0);
wire signed [35:0] vhigh = (cnt1[0] ? TTL_3 : 36'sd0) + (cnt1[2] ? TTL_3 : 36'sd0) + (cnt1[3] ? TTL_3 : 36'sd0);      // three at QA, QC, QD
wire signed [35:0] ven   = (cnt2[1] ? EN_33 : 36'sd0) + (cnt2[2] ? EN_22 : 36'sd0) + (cnt2[3] ? EN_33 : 36'sd0);
wire signed [35:0] vstep = pb[6] ? V2_4 : 36'sd0;                      // two diodes take 1 V

wire [29:0] inv, gs;
mix_table mix_table(.clk(clk), .sel({mame_mix, pb[2:0], pa[7], pa[4], pa[0]}), .inv(inv), .gs(gs));

// ---------------------------------------------------------------- one multiplier

reg  [3:0] tick = 0;
reg  [4:0] op = 5'd31;
reg  [1:0] ph = 0;
// MAME multiplies the inputs of the two filters by the weight of their port bits (2 and 32)
reg  signed [35:0] mx;
reg  signed [30:0] mk;
reg  signed [66:0] prod;
wire signed [35:0] p = prod >>> 24;

wire motor = |pb[4:3];

always @(posedge clk) begin
	if (ce_4m) tick <= tick + 1'd1;
	if (ce_4m && &tick) {op, ph} <= 0;
	else if (op != 5'd31) begin
		ph <= (ph == 2'd2) ? 2'd0 : ph + 1'd1;
		if (ph == 2'd2) op <= (op == 5'd23) ? 5'd31 : op + 1'd1;
	end

	if (ph == 2'd0) case (op)
		5'd0:  {mx, mk} <= {(ff1l ? V5 : 36'sd0) - v1l, 1'b0, ff1l ? K_1L_UP : K_1L_DN};
		5'd1:  {mx, mk} <= {(ff1f ? V4_5 : 36'sd0) - v1f, 1'b0, ~ff1f ? K_1F_DN : &pb[4:3] ? K_1F_BOTH : pb[4] ? K_1F_15 : K_1F_22};
		5'd2:  {mx, mk} <= {vstep - vcr, 1'b0, K_CR};
		5'd3:  {mx, mk} <= {(vstep > vcr) ? vstep - vcr : 36'sd0, 1'b0, G_CV};
		5'd4:  {mx, mk} <= {(ff1c ? V5 : 36'sd0) - v1c, 1'b0, ff1c ? K_1C_UP : K_1C_DN};
		5'd5:  {mx, mk} <= {(pa[1] ? (mame_mix ? ua <<< 1 : ua) : 36'sd0) - xa, 1'b0, K_A_IN};
		5'd6:  {mx, mk} <= {xa, 1'b0, K_A_GND};
		5'd7:  {mx, mk} <= {fa_b - fa_a, 1'b0, K_A_FB};
		5'd8:  {mx, mk} <= {(pa[5] ? (mame_mix ? ub <<< 5 : ub) : 36'sd0) - xc, 1'b0, K_B_IN};
		5'd9:  {mx, mk} <= {xc, 1'b0, K_B_GND};
		5'd10: {mx, mk} <= {fc_b - fc_a, 1'b0, K_B_FB};
		5'd11: {mx, mk} <= {plus - ua, 1'b0, pa[2] ? G_GAIN : 30'd0};
		5'd12: {mx, mk} <= {(pa[0] ? ua : 36'sd0) + (pa[4] ? ub_sw : 36'sd0) + (pa[7] ? uc_sw : 36'sd0), 1'b0, G_SW};
		5'd13: {mx, mk} <= {mame_mix ? vlow : vhigh, 1'b0, pb[0] ? G_B0 : 30'd0};
		5'd14: {mx, mk} <= {ven, 1'b0, G_EN};
		5'd15: {mx, mk} <= {v24, 1'b0, gs};
		5'd16: {mx, mk} <= {sum, 1'b0, inv};
		5'd17: {mx, mk} <= {vm - v24, 1'b0, mame_mix ? 30'd0 : gs};
		5'd18: {mx, mk} <= {diff, 1'b0, K_C24_MIX};
		5'd19: {mx, mk} <= {vlow - v24, 1'b0, K_C24_IN};
		5'd20: {mx, mk} <= {vm - vh, 1'b0, K_COUPLE};
		5'd21: {mx, mk} <= {vm - vh - vo, 1'b0, K_OUT};
		default: {mx, mk} <= 0;
	endcase

	prod <= mx * mk;

	if (ph == 2'd2) case (op)
		5'd0:  v1l <= v1l + p;
		5'd1:  v1f <= v1f + p;
		5'd2:  vcr <= vcr + p;
		5'd3:  cv2 <= CV0 + p;
		5'd4:  v1c <= v1c + p;
		5'd5:  diff <= p;
		5'd6:  diff <= diff - p;
		5'd7:  begin fa_a <= fa_a + p; fa_b <= fa_b + diff - p; end
		5'd8:  diff <= p;
		5'd9:  diff <= diff - p;
		5'd10: begin fc_a <= fc_a + p; fc_b <= fc_b + diff - p; end
		5'd11: diff <= rail(plus + p);
		5'd12: sum <= p + oa + oc + diff;
		5'd13: sum <= sum + p;
		5'd14: sum <= sum + p;
		5'd15: sum <= sum + p;
		5'd16: vm  <= p;
		5'd17: diff <= p;
		5'd18: v24 <= v24 + p;
		5'd19: v24 <= v24 + p;
		5'd20: vh  <= vh + p;
		5'd21: vo  <= vo + p;
		// The timers. A counter steps when the output of its timer goes high.
		5'd22: begin
			if (v1l >= V3_33) ff1l <= 0; else if (v1l <= V1_67) ff1l <= 1;

			if (~motor)                   {ff1f, cnt1} <= 0;
			else if (v1f >= v1l)          ff1f <= 0;
			else if (v1f <= (v1l >>> 1))  begin ff1f <= 1; if (~ff1f) cnt1 <= cnt1 + 1'd1; end

			if (~pb[5])                   {ff1c, cnt2} <= 0;
			else if (v1c >= cv2)          ff1c <= 0;
			else if (v1c <= (cv2 >>> 1))  begin ff1c <= 1; if (~ff1c) cnt2 <= cnt2 + 1'd1; end
		end
		default: ;
	endcase

	if (reset) begin
		{v1l, v1f, v1c, vcr, fa_a, fa_b, fc_a, fc_b, v24, vh, vo, cv2, diff, sum, vm} <= 0;
		{ff1l, ff1f, ff1c, cnt1, cnt2} <= 0;
	end
end

// 1 V is 8192
wire signed [35:0] s = vo >>> 15;
assign audio = s > 36'sd32767 ? 16'h7FFF : s < -36'sd32768 ? 16'h8000 : s[15:0];

endmodule
