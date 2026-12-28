//============================================================================
//  Galaxian sound: tone with four levels, background of three oscillators whose
//  pitch follows a slow ramp, explosion and shot.
//
//  The board does this with 555 timers and resistors and capacitors. Here the
//  voltages of the capacitors are worked out 192000 times a second (once in 192
//  clocks), with the values of the parts on the Galaxian drawing, see
//  tools/sndconst.py. One multiplier does all of it, one step in four clocks.
//  Voltages have 28 bits behind the point in the memories, 20 at the multiplier.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,         // 36.864 MHz
	input             reset,
	input             halt,
	input             ce_tone,     // 1.536 MHz
	input             noise,       // sampled noise bit

	input       [7:0] pitch,       // 7800
	input       [3:0] lfo,         // 6004-6007
	input       [7:0] ctl,         // 6800-6807: 0-2 background, 3 explosion, 5 shot, 6 and 7 tone volume

	output reg signed [15:0] audio
);

`include "sound_const.vh"

////////////////////   TONE   ////////////////////

// Counts from the latch to 255, then steps a 4 bit counter. Bits 0, 2 and 3 of that are
// mixed. The time each one is high is counted, as they are faster than the steps below.
reg   [7:0] pc = 0;
reg   [3:0] nc = 0;
reg   [7:0] n;                     // clock in the sample, 0-191
reg   [7:0] ha, hc, hd, wa, wc, wd;
always @(posedge clk) begin
	if (ce_tone & ~halt) begin
		if (pc == 8'hFF) begin
			pc <= pitch;
			if (pitch != 8'hFF) nc <= nc + 1'd1;
		end
		else pc <= pc + 1'd1;
	end
	n <= (n == 8'd191) ? 8'd0 : n + 1'd1;
	if (n == 8'd191) begin
		wa <= ha + nc[0]; wc <= hc + nc[2]; wd <= hd + nc[3];
		ha <= 0; hc <= 0; hd <= 0;
	end
	else begin ha <= ha + nc[0]; hc <= hc + nc[2]; hd <= hd + nc[3]; end
	if (reset) n <= 0;
end

////////////////////   ONE MULTIPLIER   ////////////////////

// 33 bits: 28 bits behind the point
function signed [24:0] v20(input signed [32:0] v); v20 = v[32:8]; endfunction
function signed [32:0] v28(input signed [24:0] v); v28 = {v, 8'd0}; endfunction

reg signed [24:0] ma;
reg signed [17:0] mb;
reg signed [42:0] mp;
always @(posedge clk) mp <= ma * mb;
wire signed [32:0] p0  = {mp[24:0], 8'd0};   // factor without a point
wire signed [32:0] p17 = mp >>> 9;          // factor with 17 bits behind the point
wire signed [32:0] p20 = mp >>> 12;
wire signed [32:0] p24 = mp >>> 16;

reg signed [32:0] ramp, bg, bv0, bv1, bv2;     // background: ramp, its mixed voltage, three timing capacitors
reg signed [32:0] hit, x1, x2, y1, y2, yn;     // explosion: capacitor, band pass
reg signed [32:0] frc, fv, fcap, fout, fc;     // shot
reg signed [32:0] mix, tone, acc;
reg signed [32:0] cv;                          // control voltage of the background timers
reg   bf0, bf1, bf2, ff;           // timers: 1 charging
reg   signed [24:0] fcv;           // control voltage of the shot timer
reg signed [16:0] h0, h1, h2;      // last outputs, averaged
wire  [5:0] s = n[7:2];
wire  [1:0] q = n[1:0];

wire signed [32:0] BGT = v28(BG_TOP), BGB = v28(BG_BOT);
wire signed [16:0] now = (mix >>> 13);
wire signed [18:0] sum = now + h0 + h1 + h2;
wire signed [32:0] cvh = cv >>> 1;
wire signed [24:0] fcvh = fcv >>> 1;
wire signed [32:0] nfv0 = bv0 + p20, nfv1 = bv1 + p20, nfv2 = bv2 + p20;
wire signed [32:0] nf = fv + p20;
wire signed [32:0] hu = ctl[3] ? v28(HIT_V) : 33'sd0;
wire signed [32:0] fu = ctl[5] ? v28(HIT_V) : 33'sd0;   // 4 V less one diode
wire signed [32:0] nh = hit + p24, nc2 = fcap + p24;
// the charging current stops at the voltage of the latch, which is always above 10/3 V
wire signed [32:0] rnext = ramp + bg_inc(lfo);

wire [17:0] ta = ctl[7] ? (ctl[6] ? TA3 : TA2) : (ctl[6] ? TA1 : TA0);
wire [17:0] tc = ctl[7] ? (ctl[6] ? TC3 : TC2) : (ctl[6] ? TC1 : TC0);
wire [17:0] td = ctl[7] ? (ctl[6] ? TD3 : TD2) : (ctl[6] ? TD1 : TD0);
wire [17:0] tb = ctl[7] ? (ctl[6] ? TB3 : TB2) : (ctl[6] ? TB1 : TB0);
wire  [1:0] nbg = {1'b0, ctl[0] & bf0} + {1'b0, ctl[1] & bf1} + {1'b0, ctl[2] & bf2};
wire signed [24:0] bgon = (nbg == 0) ? 25'sd0 : (nbg == 1) ? BG_ON : (nbg == 2) ? BG_ON * 2 : BG_ON * 3;

always @(posedge clk) if (~halt) begin
	case ({s, q})
	// ramp of the background: 5/3 to 10/3 V, then down at once
	{6'd0, 2'd0}: ramp <= (rnext >= BGT) ? rnext - BGT + BGB : rnext;
	{6'd1, 2'd0}: begin ma <= v20(ramp); mb <= CV_GAIN; end
	{6'd1, 2'd3}: cv <= (mp >>> 8) - v28(CV_OFS);                        // factor with 16 bits
	{6'd2, 2'd0}: begin
		if (bv0 >= cv) bf0 <= 0; else if (bv0 <= cvh) bf0 <= 1;
		if (bv1 >= cv) bf1 <= 0; else if (bv1 <= cvh) bf1 <= 1;
		if (bv2 >= cv) bf2 <= 0; else if (bv2 <= cvh) bf2 <= 1;
	end
	{6'd3, 2'd0}: begin ma <= bf0 ? V_5 - v20(bv0) : -v20(bv0); mb <= bf0 ? V0_UP[17:0] : V0_DN[17:0]; end
	{6'd3, 2'd3}: bv0 <= nfv0;
	{6'd4, 2'd0}: begin ma <= bf1 ? V_5 - v20(bv1) : -v20(bv1); mb <= bf1 ? V1_UP[17:0] : V1_DN[17:0]; end
	{6'd4, 2'd3}: bv1 <= nfv1;
	{6'd5, 2'd0}: begin ma <= bf2 ? V_5 - v20(bv2) : -v20(bv2); mb <= bf2 ? V2_UP[17:0] : V2_DN[17:0]; end
	{6'd5, 2'd3}: bv2 <= nfv2;
	{6'd6, 2'd0}: begin
		if (~ctl[0]) begin bv0 <= 33'sd0; bf0 <= 1; end
		if (~ctl[1]) begin bv1 <= 33'sd0; bf1 <= 1; end
		if (~ctl[2]) begin bv2 <= 33'sd0; bf2 <= 1; end
	end
	{6'd7, 2'd0}: begin ma <= bgon - v20(bg); mb <= BG_LP; end
	{6'd7, 2'd3}: bg <= bg + p17;

	// tone and background
	{6'd8, 2'd0}: begin ma <= {17'd0, wa}; mb <= ta; end
	{6'd8, 2'd3}: tone <= p0;
	{6'd9, 2'd0}: begin ma <= {17'd0, wc}; mb <= tc; end
	{6'd9, 2'd3}: tone <= tone + p0;
	{6'd10,2'd0}: begin ma <= {17'd0, wd}; mb <= td; end
	{6'd10,2'd3}: tone <= tone + p0;
	{6'd11,2'd0}: begin ma <= v20(bg); mb <= tb; end
	{6'd11,2'd3}: tone <= tone + p17;

	// explosion: a capacitor charged by the latch and emptied while the noise is 1, band pass filter
	{6'd12,2'd0}: begin ma <= v20(hu - hit); mb <= HIT_K; end
	{6'd12,2'd3}: if (hu > hit) hit <= hu; else if (noise) hit <= nh;
	{6'd13,2'd0}: begin ma <= v20((noise ? hit : 33'sd0) - x2); mb <= BP_G; end
	{6'd13,2'd3}: acc <= y1 + (y1 - y2) - p20;
	{6'd14,2'd0}: begin ma <= v20(y1 - y2); mb <= BP_D; end
	{6'd14,2'd3}: acc <= acc - p20;
	{6'd15,2'd0}: begin ma <= v20(y1); mb <= BP_W; end
	{6'd15,2'd3}: acc <= acc - p24;
	{6'd16,2'd0}: begin
		y2 <= y1; x2 <= x1; x1 <= noise ? hit : 33'sd0;
		y1 <= (acc > v28(BP_HI)) ? v28(BP_HI) : (acc < v28(BP_LO)) ? v28(BP_LO) : acc;
	end

	// shot: the noise and a slow voltage control a timer, which empties a capacitor
	{6'd17,2'd0}: begin ma <= (ctl[5] ? 25'sd0 : F_4V) - v20(frc); mb <= F_RC; end
	{6'd17,2'd3}: frc <= frc + p24;
	{6'd18,2'd0}: begin ma <= v20(frc); mb <= F_MIX; end
	{6'd18,2'd3}: fcv <= v20(p17) + (noise ? F_NOISE : 25'sd0);
	{6'd19,2'd0}: if (fcv >= F_QTR) begin
		if (v20(fv) >= fcv) ff <= 0; else if (v20(fv) <= fcvh) ff <= 1;
	end
	{6'd20,2'd0}: begin ma <= ff ? V_5 - v20(fv) : -v20(fv); mb <= ff ? F_UP[17:0] : F_DN[17:0]; end
	{6'd20,2'd3}: if (fcv >= F_QTR) fv <= nf;
	{6'd21,2'd0}: begin ma <= v20(fu - fcap); mb <= F_CAP; end
	{6'd21,2'd3}: if (fu > fcap) fcap <= fu; else if (ff) fcap <= nc2;
	{6'd22,2'd0}: fout <= ff ? fcap : 33'sd0;

	// end mixer, coupling capacitor, output
	{6'd23,2'd0}: begin ma <= v20(fout - fc); mb <= M_FC; end
	{6'd23,2'd3}: fc <= fc + p17;
	{6'd24,2'd0}: begin ma <= v20(fout - fc); mb <= M_F; end
	{6'd24,2'd3}: acc <= p17;
	{6'd25,2'd0}: begin ma <= v20(y1); mb <= M_H; end
	{6'd25,2'd3}: acc <= acc + p17;
	{6'd26,2'd0}: begin ma <= v20(tone); mb <= M_T; end
	{6'd26,2'd3}: acc <= acc + p17;
	{6'd27,2'd0}: begin ma <= v20(acc - yn); mb <= M_AC; end
	{6'd27,2'd3}: yn <= yn + p24;
	{6'd28,2'd0}: mix <= acc - yn;
	{6'd29,2'd0}: begin
		h0 <= now; h1 <= h0; h2 <= h1;
		audio <= (sum > 19'sd131068) ? 16'sh7FFF : (sum < -19'sd131072) ? 16'sh8000 : sum[17:2];
	end
	default: ;
	endcase
	if (reset) begin
		ramp <= v28(BG_BOT); bg <= 33'sd0; bv0 <= 33'sd0; bv1 <= 33'sd0; bv2 <= 33'sd0; bf0 <= 1; bf1 <= 1; bf2 <= 1; hit <= 33'sd0; x1 <= 33'sd0; x2 <= 33'sd0; y1 <= 33'sd0; y2 <= 33'sd0;
		frc <= v28(F_4V); fv <= 33'sd0; ff <= 1; fcap <= 33'sd0; fc <= 33'sd0; yn <= 33'sd0; mix <= 33'sd0; h0 <= 0; h1 <= 0; h2 <= 0; audio <= 0; fcv <= 0; tone <= 33'sd0; acc <= 33'sd0; fout <= 33'sd0; cv <= 33'sd0;
	end
end
else audio <= 0;

endmodule
