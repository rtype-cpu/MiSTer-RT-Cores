//============================================================================
//  SN76477 sound generator with fixed resistors and capacitors
//
//  Counts the voltage on each capacitor, 2^28 = 1 volt, once per cen (1 MHz).
//  The thresholds and curves are the measurements in MAME's sn76477.cpp.
//  The steps come from gen_sound.py. VCO duty cycle is 50 %. The output of the
//  slow oscillator is high while its capacitor charges, as heard on the
//  recordings of the board (MAME has it the other way round).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sn76477 #(parameter [31:0]
	OS_UP = 0, SLF_UP = 0, SLF_DOWN = 0, VCO_STEP = 0, VCO_SWING = 0,
	NOISE_STEP = 0, NF_RATE = 0, AD_UP = 0, AD_DOWN = 0,
	parameter [959:0] LEVEL_HIGH = 0, LEVEL_LOW = 0)
(
	input             clk,
	input             cen,
	input             reset,
	input             start,        // falling edge of the enable pin
	input             enable,
	input             vco_slf,      // 0 outside voltage, 1 slow oscillator
	input      [31:0] vco_volts,
	input       [2:0] mixer,        // C B A
	input       [1:0] envelope,     // 2 1
	output reg signed [15:0] out
);

localparam [31:0] V_LOW     = 32'd88583700;    // 0.33 V
localparam [31:0] V_SLF_TOP = 32'd636192031;   // 2.37 V
localparam [31:0] V_OS_TOP  = 32'd671088640;   // 2.5 V
localparam [31:0] V_AD_TOP  = 32'd1191853425;  // 4.44 V
localparam [31:0] V_NF_TOP  = 32'd1342177280;  // 5 V
localparam [31:0] V_NF_HIGH = 32'd899258778;   // 3.35 V
localparam [31:0] V_NF_LOW  = 32'd198642237;   // 0.74 V

function [31:0] up(input [31:0] now, step, limit);
	up = (now + step >= limit) ? limit : now + step;
endfunction
function [31:0] down(input [31:0] now, step, limit);
	down = (now <= limit + step) ? limit : now - step;
endfunction

reg [31:0] os, slf, vco, nf, ad;
reg        os_run, slf_out, vco_out, vco_alt, noise_out, started;
reg [23:0] noise_cnt;
reg [30:0] rng;
wire [31:0] vco_top = (vco_slf ? slf : vco_volts) + VCO_SWING + V_LOW;
wire [24:0] noise_next = noise_cnt + NOISE_STEP[23:0];
wire       rng_in = (rng[4:0] == 0 && !rng[28]) | (rng[28] ^ rng[0]);

// The noise filter is a resistor and a capacitor, NF_RATE / 65536 per step.
wire [31:0] nf_to_top = V_NF_TOP - nf;
wire [31:0] nf_up   = nf_to_top[31:16] * NF_RATE[15:0];
wire [31:0] nf_down = nf[31:16] * NF_RATE[15:0];

reg ad_up;
always @(*) case (envelope)
	2'd0: ad_up = vco_out;
	2'd1: ad_up = os_run;
	2'd2: ad_up = 1;
	2'd3: ad_up = vco_out & vco_alt;
endcase

reg mix;
always @(*) case (mixer)
	3'd0: mix = vco_out;
	3'd1: mix = slf_out;
	3'd2: mix = noise_out;
	3'd3: mix = vco_out & noise_out;
	3'd4: mix = slf_out & noise_out;
	3'd5: mix = vco_out & slf_out & noise_out;
	3'd6: mix = vco_out & slf_out;
	3'd7: mix = 0;
endcase

// Loudness for each tenth of a volt: ad x 10 / 2^28
wire [35:0] ad10 = ad * 4'd10;
reg   [5:0] tenth;
reg  [14:0] level;

always @(posedge clk) begin
	if (reset) begin
		os <= 0; slf <= V_LOW; vco <= V_LOW; nf <= 0; ad <= 0;
		os_run <= 0; slf_out <= 1; vco_out <= 0; vco_alt <= 0; noise_out <= 1;
		noise_cnt <= 0; rng <= 0; out <= 0; tenth <= 0; level <= 0;
	end
	else if (cen) begin
		if (os_run) os <= up(os, OS_UP, V_OS_TOP);
		if (os == V_OS_TOP) os_run <= 0;

		slf <= slf_out ? up(slf, SLF_UP, V_SLF_TOP) : down(slf, SLF_DOWN, V_LOW);
		if (slf == V_SLF_TOP) slf_out <= 0;
		else if (slf == V_LOW) slf_out <= 1;

		if (vco_out) begin
			vco <= down(vco, VCO_STEP, V_LOW);
			if (vco == V_LOW) vco_out <= 0;
		end
		else begin
			vco <= up(vco, VCO_STEP, vco_top);
			if (vco + VCO_STEP >= vco_top) begin
				vco_out <= 1;
				vco_alt <= ~vco_alt;
			end
		end

		noise_cnt <= noise_next[23:0];
		if (noise_next[24]) rng <= {rng_in, rng[30:1]};
		nf <= rng[30] ? nf + nf_up : nf - nf_down;
		if (nf >= V_NF_HIGH) noise_out <= 0;
		else if (nf <= V_NF_LOW) noise_out <= 1;

		ad <= ad_up ? up(ad, AD_UP, V_AD_TOP) : down(ad, AD_DOWN, 0);

		tenth <= ad10[33:28];
		level <= mix ? LEVEL_HIGH[tenth * 15 +: 15] : LEVEL_LOW[tenth * 15 +: 15];
		if (!enable) out <= 0;
		else out <= mix ? {1'b0, level} : -{1'b0, level};

		if (started) begin
			ad <= 0;
			os <= 0;
			os_run <= 1;
		end
	end
end

// Keeps a start pulse until the next step.
always @(posedge clk) begin
	if (start) started <= 1;
	else if (cen || reset) started <= 0;
end

endmodule
