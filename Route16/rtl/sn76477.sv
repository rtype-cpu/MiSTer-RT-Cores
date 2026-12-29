//============================================================================
//  SN76477 with the parts of the Stratovox board
//
//  The voltages of the capacitors are numbers, 1 V = 2^20. The formulas for the
//  times and levels are those measured by the MAME team (sn76477.cpp), with
//    one-shot 4.7K 2.2uF, slow oscillator 75K 1uF, VCO 100K 0.022uF at 0.833 V,
//    noise 47K, noise filter 150K 0.001uF, attack 4.7K, decay 3.3M, 1uF,
//    amplitude 200K, feedback 55K
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sn76477
(
	input                    clk,
	input                    reset,
	input                    tick,       // 48 kHz
	input              [6:0] ctl,        // 0 inhibit, 1 VCO select, 2-3 envelope, 4-6 mixer A B C
	output reg signed [15:0] sound       // 32767 = 1.855 V from the middle
);

function automatic [23:0] up(input [23:0] x, step, top); up = (x + step >= top) ? top : x + step; endfunction
function automatic [23:0] dn(input [23:0] x, step, bot); dn = (x <= bot + step) ? bot : x - step; endfunction

localparam [23:0] ONE_TOP = 24'd2621440, SLF_BOT = 24'd346030, SLF_TOP = 24'd2485125, DIFF = 24'd367002;

reg  [23:0] one_v = 0, slf_v = 0, vco_v = 0, nf_v = 0;
reg         one_on = 0, slf = 0, vco = 0, vco_alt = 0, noise = 0, inh_old = 1;
reg  [30:0] rng = 0;
reg  [15:0] ncnt = 0;
reg  [27:0] ad_v = 0;                     // 1 V = 2^24

wire [23:0] vco_top = (ctl[1] ? slf_v : 24'd873813) + DIFF;
wire        rbit    = (rng[28] ^ rng[0]) | ({rng[28], rng[4:0]} == 0);
wire        attack  = (ctl[3:2] == 0) ? vco : (ctl[3:2] == 1) ? one_on : (ctl[3:2] == 2) ? 1'b1 : (vco & vco_alt);

localparam [27:0] AD_TOP = 28'd74490839;  // 4.44 V

reg rout = 0;
always @(posedge clk) begin
	if (tick) begin
		one_v <= one_on ? up(one_v, 24'd5262, ONE_TOP) : dn(one_v, 24'd28771, 24'd0);
		if (one_v == ONE_TOP) one_on <= 0;

		slf_v <= slf ? dn(slf_v, 24'd1063, SLF_BOT) : up(slf_v, 24'd981, SLF_TOP);
		if (slf_v >= SLF_TOP) slf <= 1; else if (slf_v <= SLF_BOT) slf <= 0;

		vco_v <= vco ? dn(vco_v, 24'd30376, SLF_BOT) : up(vco_v, 24'd30376, vco_top);
		if (vco_v >= vco_top) begin vco <= 1; if (!vco) vco_alt <= ~vco_alt; end
		else if (vco_v <= SLF_BOT) vco <= 0;

		ncnt <= ncnt + 16'd24898;
		if (ncnt + 17'd24898 >= 17'd48000) begin
			ncnt <= ncnt + 16'd24898 - 16'd48000;
			rout <= rbit; rng <= {rbit, rng[30:1]};
		end
		nf_v <= rout ? up(nf_v, 24'd2884600, 24'd5242880) : dn(nf_v, 24'd2927900, 24'd0);
		if (nf_v >= 24'd3512730) noise <= 0; else if (nf_v <= 24'd775946) noise <= 1;

		if (attack) ad_v <= (ad_v + 28'd330192 >= AD_TOP) ? AD_TOP : ad_v + 28'd330192;
		else        ad_v <= (ad_v <= 28'd470) ? 28'd0 : ad_v - 28'd470;
	end
	inh_old <= ctl[0];
	if (inh_old & ~ctl[0]) begin ad_v <= 0; one_on <= 1; end
	if (reset) begin
		one_v <= 0; slf_v <= SLF_BOT; vco_v <= SLF_BOT; nf_v <= 0; ad_v <= 0;
		one_on <= 0; slf <= 0; vco <= 0; vco_alt <= 0; noise <= 0; rng <= 0; ncnt <= 0; inh_old <= 1; rout <= 0;
	end
end

reg mix;
always_comb case (ctl[6:4])
	0: mix = vco;
	1: mix = slf;
	2: mix = noise;
	3: mix = vco & noise;
	4: mix = slf & noise;
	5: mix = vco & slf & noise;
	6: mix = vco & slf;
	7: mix = 0;
endcase

// output level: nothing below 0.9 V, then nearly straight lines, 1.08 V at 4.44 V
wire  [8:0] vq  = ad_v[27:19];                        // 1/32 V
wire [15:0] hi  = (vq < 9'd29) ? 16'd0 : (vq < 9'd36) ? (vq - 9'd28) * 16'd260 : 16'd2090 + (vq - 9'd35) * 16'd161;
wire [15:0] lo  = (vq < 9'd29) ? 16'd0 : (vq < 9'd36) ? (vq - 9'd28) * 16'd210 : 16'd1710 + (vq - 9'd35) * 16'd137;
always @(posedge clk) if (tick) sound <= (ctl[0] | reset) ? 16'sd0 : mix ? $signed(hi) : -$signed(lo);

endmodule
