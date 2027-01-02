//============================================================================
//  Taito Halley's Comet board: amplifiers and filter of the sound board
//
//  The amplifiers and the filter follow Taito's schematic W51 00038A, and MAME does not model
//  them. More in sound_board.sv.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_mix
(
	input                    clk,
	input                    reset,
	input                    ce_ay,
	input             [71:0] voices,  // three of each chip, 0-255
	input              [1:0] caps,    // 0.1 uF, 0.22 uF
	output reg signed [15:0] audio
);

// The sum of each chip's three voices, 16 steps of the YM2149s added up: 93.75 kHz.
// One voice is 0-4080 then, which are 1.15 V, or 3548 to the volt.
reg         [3:0] n16 = 0;
reg        [13:0] add[0:2], got[0:2];
reg               go = 0;
integer k;
always @(posedge clk) begin
	go <= 0;
	if (ce_ay) begin
		n16 <= n16 + 1'd1;
		go  <= &n16;
		for (k = 0; k < 3; k = k + 1) begin
			add[k] <= ((n16 == 0) ? 14'd0 : add[k]) + voices[k*24 +: 8] + voices[k*24+8 +: 8] + voices[k*24+16 +: 8];
			if (n16 == 0) got[k] <= add[k];
		end
	end
end

// All values have 16 bits behind the point. One multiplier does everything in turns.
reg  signed [35:0] dc0 = 0, dc1 = 0, dc2 = 0, dc3 = 0;  // what the coupling capacitors hold
reg  signed [35:0] v1 = 0, vo = 0;                      // filter: capacitor at the input, output
reg  signed [35:0] in2, sum2;
reg  signed [35:0] ma;
reg  signed [17:0] mb;
reg  signed [53:0] mq;
always @(posedge clk) mq <= ma * mb;
wire signed [35:0] q24 = mq >>> 24, q12 = mq >>> 12;    // for factors times 2^24 and 2^12

// The amplifiers rest at 2.5 V and reach 4 V and 0.15 V
function signed [35:0] clip(input signed [35:0] v);
	clip = (v > 36'sd348127232) ? 36'sd348127232 : (v < -36'sd546308096) ? -36'sd546308096 : v;
endfunction

reg  [4:0] step = 0;
reg signed [35:0] mix;
always @(posedge clk) begin
	if (step != 0) step <= step + 1'd1;
	case (step)
	0: if (go) step <= 1;
	1: begin
		dc0 <= dc0 + (($signed({6'd0, got[0], 16'd0}) - dc0) >>> 16);   // 0.7 s
		dc1 <= dc1 + (($signed({6'd0, got[1], 16'd0}) - dc1) >>> 15);   // 0.4 s
		dc2 <= dc2 + (($signed({6'd0, got[2], 16'd0}) - dc2) >>> 13);   // 0.1 s
	end
	2: begin
		in2 <= $signed({6'd0, got[2], 16'd0}) - dc2;
		ma  <= dc0 - $signed({6'd0, got[0], 16'd0});
		mb  <= 18'sd5936;                                 // 1M / 690k
	end
	3: begin
		ma  <= dc1 - $signed({6'd0, got[1], 16'd0});
		mb  <= 18'sd10240;                                // 1M / 400k
		sum2 <= in2 + vo;
	end
	4: mix <= clip(q12);
	5: begin
		mix <= mix + clip(q12);
		ma  <= sum2;
		mb  <= (caps == 0) ? 18'sd0 : (caps == 1) ? 18'sd1790 : (caps == 2) ? 18'sd813 : 18'sd559;
	end
	6: begin
		ma  <= v1;
		mb  <= (caps == 0) ? 18'sd0 : (caps == 1) ? 18'sd10207 : (caps == 2) ? 18'sd4640 : 18'sd3190;
	end
	7: v1 <= v1 + q24;
	8: v1 <= (caps == 0) ? 36'sd0 : v1 - q24;
	9: begin
		ma <= (caps == 0) ? sum2 : v1;
		mb <= (caps == 0) ? 18'sd561 : 18'sd3443;         // 0.137 and 0.8405
	end
	11: vo  <= clip(vo - q12);
	12: dc3 <= dc3 + ((vo - dc3) >>> 13);                 // 1 uF and 82k
	13: begin
		ma <= dc3 - vo;
		mb <= 18'sd49971;                                 // 1M / 82k
	end
	15: mix <= mix + clip(q12);
	16: begin audio <= mix >>> 18; step <= 0; end         // 20k each; a quarter of it is as loud as other cores
	default: ;
	endcase
	if (reset) begin
		step <= 0;
		v1   <= 0;
		vo   <= 0;
		{dc0, dc1, dc2, dc3} <= 0;
	end
end

endmodule
