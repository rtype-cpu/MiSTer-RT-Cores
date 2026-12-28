//============================================================================
//  OKI MSM5232: eight tone voices in two groups of four, each with an envelope
//  on an external capacitor (1 uF here)
//
//  Pitch, envelope and noise follow the data sheet and measured chips: attack
//  0.87 kOhm, decay 17.4 or 101 kOhm, release 17.4 kOhm. Every sample is the
//  mean of 16 chip clocks. The four feet outputs of both groups are added.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module msm5232
(
	input                    clk,      // at least 20 clocks for every ce
	input                    reset,
	input                    ce,       // chip clock, 2 MHz
	input                    we,
	input              [3:0] a,
	input              [7:0] din,
	output reg signed [15:0] sound     // full scale = MAME's 32768
);

////////////////////   REGISTERS   ////////////////////

reg  [6:0] pitch[0:7];
reg        noise[0:7];
reg  [2:0] ar[0:1];
reg  [3:0] dr[0:1];
reg  [3:0] oe[0:1];                // 2', 4', 8', 16'
reg        arm[0:1];

// envelope: 0 attack, 1 decay, 2 release, 3 off
reg  [1:0] sect[0:7];

// divider and number of the 16' output bit for one pitch code
function [8:0] divider(input [6:0] p);
	reg [3:0] k;
	begin
		k = (p == 0) ? 4'd0 : 4'((p - 7'd1) % 7'd12) + 4'd1;
		case (k)
			4'd0: divider = 9'd506;  4'd1: divider = 9'd478;  4'd2: divider = 9'd451;
			4'd3: divider = 9'd426;  4'd4: divider = 9'd402;  4'd5: divider = 9'd379;
			4'd6: divider = 9'd358;  4'd7: divider = 9'd338;  4'd8: divider = 9'd319;
			4'd9: divider = 9'd301;  4'd10: divider = 9'd284; 4'd11: divider = 9'd268;
			default: divider = 9'd253;
		endcase
		if (p == 7'h55 || p == 7'h56) divider = 9'd253;
		if (p == 7'h57) divider = 9'd13;
	end
endfunction
function [2:0] octave(input [6:0] p);
	octave = (p <= 7'h0C || p == 7'h57) ? 3'd7 : (p <= 7'h18) ? 3'd6 : (p <= 7'h24) ? 3'd5 :
	         (p <= 7'h30) ? 3'd4 : (p <= 7'h3C) ? 3'd3 : (p <= 7'h48) ? 3'd2 : 3'd1;
endfunction

reg [11:0] tone_rom[0:127];        // {octave, divider}
integer i;
initial for (i = 0; i < 128; i = i + 1) tone_rom[i] = {octave(i[6:0]), divider(i[6:0])};

////////////////////   SEQUENCER   ////////////////////

// For every chip clock the eight voices go through the tone counters, one
// voice per clock. Once in 16 chip clocks the envelopes and the sum follow.
reg  [3:0] phase = 0;              // chip clock in the sample
reg  [4:0] st = 5'd31;
wire [2:0] vo = st[2:0];
wire       tones = (st[4:3] == 2'd0);

reg  [9:0] cnt[0:7];               // signed value above 0, in half chip clocks
reg  [7:0] tg[0:7];
reg  [4:0] sum16[0:7], sum8[0:7], sum4[0:7], sum2[0:7];
reg  [4:0] h16[0:7], h8[0:7], h4[0:7], h2[0:7];     // the finished sample
reg        take = 0;
reg [15:0] eg[0:7];                // 0 to 32768
reg [28:0] frac[0:7];

reg [11:0] tone;                   // of voice vo
always @(posedge clk) tone <= tone_rom[pitch[(st == 5'd31) ? 3'd0 : vo + 3'd1]];

wire [2:0] n16 = tone[11:9];
wire [2:0] n8  = (n16 != 0) ? n16 - 1'd1 : 3'd0;
wire [2:0] n4  = (n8  != 0) ? n8  - 1'd1 : 3'd0;
wire [2:0] n2  = (n4  != 0) ? n4  - 1'd1 : 3'd0;
wire       turn = (cnt[vo] <= 10'd2);

// noise: 17 bit shift register, one step in 128 chip clocks
reg [16:0] rng = 17'd1;
reg  [3:0] nclk = 0;
reg  [2:0] ndiv = 0;
wire [16:0] rng_n = {1'b0, rng[16:1]} ^ (rng[0] ? 17'h12000 : 17'h0);

////////////////////   ENVELOPES   ////////////////////

// Part of the distance that is covered in a sample of 8 us, for R * 1 uF:
// attack 2^24 / 115.22, decay 2^29 / 2304.46 or 2^29 / 13376.4. The rate code
// slows this down by 1, 2, 4, 8, 16, 32, 16, 32.
function [2:0] slow(input [2:0] r); slow = r[2] ? {2'b10, r[0]} : r; endfunction

reg  [2:0] ev = 0;                 // voice in the envelope pass
reg  [1:0] e_sect;
reg [15:0] e_dist, e_eg;
reg [17:0] e_k;
reg  [2:0] e_sh;
reg [33:0] e_mul;
wire       eg_g = ev[2];
wire [33:0] e_step = e_mul >> e_sh;
// attack has 24 bits after the point, the rest 29
wire [44:0] e_add = {16'd0, frac[ev]} + ((e_sect == 0) ? {6'd0, e_step, 5'd0} : {11'd0, e_step});
wire [15:0] e_int = e_add[44:29];

////////////////////   SUM   ////////////////////

reg signed [19:0] mix;
reg signed [17:0] v_mul;
reg signed  [7:0] v_sq;
wire signed [6:0] f16 = oe[ev[2]][0] ? $signed({2'b0, h16[ev]}) - 7'sd8 : 7'sd0;
wire signed [6:0] f8  = oe[ev[2]][1] ? $signed({2'b0, h8[ev]})  - 7'sd8 : 7'sd0;
wire signed [6:0] f4  = oe[ev[2]][2] ? $signed({2'b0, h4[ev]})  - 7'sd8 : 7'sd0;
wire signed [6:0] f2  = oe[ev[2]][3] ? $signed({2'b0, h2[ev]})  - 7'sd8 : 7'sd0;

reg [2:0] es = 3'd7;               // step of the envelope and sum pass
integer k;

always @(posedge clk) begin
	////////// tones
	if (ce) st <= 0;
	else if (st != 5'd31) st <= (st == 5'd7) ? 5'd31 : st + 1'd1;

	if (tones) begin
		if (turn) begin cnt[vo] <= cnt[vo] + {1'b0, tone[8:0]} - 10'd2; tg[vo] <= tg[vo] + 1'd1; end
		else cnt[vo] <= cnt[vo] - 10'd2;
		if (noise[vo]) begin
			sum16[vo] <= {nclk[3], 4'd0}; sum8[vo] <= {nclk[2], 4'd0};
			sum4[vo]  <= {nclk[1], 4'd0}; sum2[vo] <= {nclk[0], 4'd0};
		end else begin
			sum16[vo] <= ((phase == 0) ? 5'd0 : sum16[vo]) + tg[vo][n16];
			sum8[vo]  <= ((phase == 0) ? 5'd0 : sum8[vo])  + tg[vo][n8];
			sum4[vo]  <= ((phase == 0) ? 5'd0 : sum4[vo])  + tg[vo][n4];
			sum2[vo]  <= ((phase == 0) ? 5'd0 : sum2[vo])  + tg[vo][n2];
		end
	end

	////////// once per sample: envelope and sum, after the last tone pass
	take <= (st == 5'd7) && (phase == 4'd15);
	if (take) for (k = 0; k < 8; k = k + 1) begin h16[k] <= sum16[k]; h8[k] <= sum8[k]; h4[k] <= sum4[k]; h2[k] <= sum2[k]; end
	if (st == 5'd7) begin
		phase <= phase + 1'd1;
		if (phase == 4'd15) begin
			es <= 0; ev <= 0; mix <= 0;
			ndiv <= ndiv + 1'd1;
			if (ndiv == 3'd7) begin
				rng <= rng_n;
				if (rng_n[16] != rng[16]) nclk <= nclk + 1'd1;
			end
		end
	end
	case (es)
		3'd0: begin
			e_sect <= sect[ev];
			e_eg   <= eg[ev];
			e_dist <= (sect[ev] == 0) ? 16'd32768 - eg[ev] : eg[ev];
			e_k    <= (sect[ev] == 0) ? 18'd145607 : (sect[ev] == 2'd1 && dr[eg_g][3]) ? 18'd40135 : 18'd232971;
			e_sh   <= (sect[ev] == 0) ? slow(ar[eg_g]) : (sect[ev] == 2'd1) ? slow(dr[eg_g][2:0]) : 3'd0;
			es <= 3'd1;
		end
		3'd1: begin e_mul <= e_dist * e_k; es <= 3'd2; end
		3'd2: begin
			if (e_sect != 2'd3) begin
				frac[ev] <= e_add[28:0];
				if (e_sect == 0) eg[ev] <= (e_int >= e_dist) ? 16'd32768 : e_eg + e_int;
				else             eg[ev] <= (e_int >= e_dist) ? 16'd0 : e_eg - e_int;
			end
			es <= 3'd3;
		end
		3'd3: begin
			// about 80 % of the full voltage: from attack to decay
			if (e_sect == 0 && !arm[eg_g] && eg[ev] >= 16'd26214) sect[ev] <= 2'd1;
			if ((e_sect == 2'd1 || e_sect == 2'd2) && eg[ev] == 0) sect[ev] <= 2'd3;
			v_sq <= f16 + f8 + f4 + f2;
			es <= 3'd4;
		end
		3'd4: begin v_mul <= v_sq * $signed({1'b0, eg[ev][15:7]}); es <= 3'd5; end
		3'd5: begin
			mix <= mix + (v_mul >>> 1);
			ev <= ev + 1'd1;
			es <= (ev == 3'd7) ? 3'd6 : 3'd0;
		end
		3'd6: begin sound <= (mix > 20'sd32767) ? 16'h7FFF : (mix < -20'sd32768) ? 16'h8000 : mix[15:0]; es <= 3'd7; end
		default: ;
	endcase

	////////// writes
	if (we) begin
		if (!a[3]) begin
			if (din[7]) begin
				noise[a[2:0]] <= (din >= 8'hD8);
				if (din < 8'hD8) pitch[a[2:0]] <= din[6:0];
				sect[a[2:0]] <= 2'd0;
			end else sect[a[2:0]] <= arm[a[2]] ? 2'd1 : 2'd2;
		end
		else case (a[2:0])
			3'd0: ar[0] <= din[2:0];
			3'd1: ar[1] <= din[2:0];
			3'd2: dr[0] <= din[3:0];
			3'd3: dr[1] <= din[3:0];
			3'd4, 3'd5: begin
				oe[a[0]]  <= din[3:0];
				arm[a[0]] <= din[4];
				for (k = 0; k < 4; k = k + 1)
					if (din[4] && sect[{a[0], k[1:0]}] == 2'd1) sect[{a[0], k[1:0]}] <= 2'd0;
			end
			default: ;
		endcase
	end

	if (reset) begin
		for (k = 0; k < 8; k = k + 1) begin
			pitch[k] <= 0; noise[k] <= 0; sect[k] <= 2'd3; eg[k] <= 0; frac[k] <= 0; cnt[k] <= 10'd2; tg[k] <= 0;
		end
		for (k = 0; k < 2; k = k + 1) begin ar[k] <= 0; dr[k] <= 0; oe[k] <= 0; arm[k] <= 0; end
		rng <= 17'd1; nclk <= 0; ndiv <= 0; phase <= 0; es <= 3'd7; sound <= 0;
	end
end

endmodule
