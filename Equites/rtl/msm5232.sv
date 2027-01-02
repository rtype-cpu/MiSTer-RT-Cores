//============================================================================
//  OKI MSM5232 tone generator: 8 voices in two groups
//
//  Behaviour, note table and envelope times follow MAME's msm5232
//  (GPL-2.0+, Jarek Burczynski and Hiromitsu Shioya).
//  Each group gives one output for each of 2', 4', 8' and 16'.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module msm5232           // with 0.47 uF envelope capacitors
(
	input                    clk,
	input                    cen,         // chip clock, at least 12 clk apart
	input                    rst,

	input              [3:0] addr,
	input              [7:0] din,
	input                    we,

	// 32768 = full scale
	output reg signed [13:0] o2_1, o4_1, o8_1, o16_1,
	output reg signed [13:0] o2_2, o4_2, o8_2, o16_2,
	output                   solo8, solo16,
	output                   noise,
	output                   gate         // voice 8 held, if control 2 bit 5 lets it out
);

// ---------------------------------------------------------------- notes
// {count, bit of the 16' output}. Twelve counts, repeated for each octave.
function [11:0] note(input [6:0] p);
	reg [6:0] n; reg [2:0] o; reg [8:0] v;
	begin
		n = p - 7'd1; o = 7;
		if      (n >= 72) begin n = n - 7'd72; o = 1; end
		else if (n >= 60) begin n = n - 7'd60; o = 2; end
		else if (n >= 48) begin n = n - 7'd48; o = 3; end
		else if (n >= 36) begin n = n - 7'd36; o = 4; end
		else if (n >= 24) begin n = n - 7'd24; o = 5; end
		else if (n >= 12) begin n = n - 7'd12; o = 6; end
		case (n[3:0])
			0: v = 478; 1: v = 451; 2: v = 426; 3: v = 402; 4: v = 379; 5: v = 358;
			6: v = 338; 7: v = 319; 8: v = 301; 9: v = 284; 10: v = 268; default: v = 253;
		endcase
		if (p == 7'h00) begin v = 506; o = 7; end
		if (p == 7'h55 || p == 7'h56) begin v = 253; o = 1; end
		if (p == 7'h57) begin v = 13; o = 7; end
		note = {v, o};
	end
endfunction

// ---------------------------------------------------------------- registers
reg  [8:0] per[0:7];
reg  [2:0] obit[0:7];
reg  [7:0] nmode;
reg  [1:0] sect[0:7];                // 0 attack, 1 decay, 2 release, 3 idle
reg  [1:0] arm;
reg  [2:0] ar[0:1];
reg  [3:0] dr[0:1];
reg  [3:0] en[0:1];

// ---------------------------------------------------------------- tones
reg  [9:0] cnt[0:7];
reg  [7:0] tg[0:7];
reg [16:0] rng;
reg  [6:0] ndiv;
reg  [3:0] nclk;
assign noise = rng[16];

reg held8, gate_on;
assign gate = held8 & gate_on;

wire [16:0] rng_n = (rng[0] ? rng ^ 17'h04000 : rng) >> 1 | (rng[0] ? 17'h10000 : 17'h0);

function [2:0] dn(input [2:0] n, input [1:0] k);
	dn = (n > {1'b0, k}) ? n - {1'b0, k} : 3'd0;
endfunction

function [3:0] feet(input [7:0] t, input [2:0] o, input nm, input [3:0] nc);
	feet = nm ? {nc[3], nc[2], nc[1], nc[0]} : {t[o], t[dn(o, 1)], t[dn(o, 2)], t[dn(o, 3)]};
endfunction

wire [3:0] ft7 = feet(tg[7], obit[7], nmode[7], nclk);
assign solo16 = ft7[3];
assign solo8  = ft7[2];

// ---------------------------------------------------------------- envelopes
// The capacitor voltage has 28 bits. Each step is 16 chip clocks:
// change = distance * 16 / time constant.
// 2^20 * 16 / (0.47 uF * 2119040 Hz * R) for 870, 17400 and 101000 ohms
localparam [17:0] K_A  = 18'd19363;
localparam [17:0] K_D1 = 18'd968;
localparam [17:0] K_D2 = 18'd167;

reg [27:0] eg[0:7];
reg  [3:0] ediv;
reg  [3:0] ev;                       // voice being stepped, 8 when done
reg  [1:0] est;
reg [27:0] gap;
reg [45:0] prod;
reg  [2:0] sh;
wire       g   = ev[2];
wire [1:0] sec = sect[ev[2:0]];
wire [27:0] egv = eg[ev[2:0]];
function [2:0] duty(input [2:0] r); duty = r[2] ? {1'b1, 1'b0, r[0]} : r; endfunction
wire [27:0] change = (prod >> 20) >> sh;
wire [27:0] fall   = (change == 0 && egv != 0) ? 28'd1 : change;

integer i;
always @(posedge clk) begin
	if (rst) begin
		for (i = 0; i < 8; i = i + 1) begin
			per[i] <= 506; obit[i] <= 7; sect[i] <= 3; cnt[i] <= 1; tg[i] <= 0; eg[i] <= 0;
		end
		nmode <= 0; arm <= 0; held8 <= 0; gate_on <= 0;
		ar[0] <= 0; ar[1] <= 0; dr[0] <= 0; dr[1] <= 0; en[0] <= 0; en[1] <= 0;
		rng <= 1; ndiv <= 0; nclk <= 0; ediv <= 0; ev <= 8; est <= 0;
	end
	else begin
		if (cen) begin
			for (i = 0; i < 8; i = i + 1)
				if (cnt[i] <= 2) begin cnt[i] <= cnt[i] + {1'b0, per[i]} - 10'd2; tg[i] <= tg[i] + 1'd1; end
				else cnt[i] <= cnt[i] - 10'd2;
			ndiv <= ndiv + 1'd1;
			if (&ndiv) begin
				rng <= rng_n;
				if (rng_n[16] != rng[16]) nclk <= nclk + 1'd1;
			end
			ediv <= ediv + 1'd1;
			if (&ediv) begin ev <= 0; est <= 0; end
		end

		if (!ev[3]) begin
			est <= est + 1'd1;
			case (est)
				0: begin
					gap <= (sec == 0) ? ~egv : egv;
					sh   <= (sec == 0) ? duty(ar[g]) : (sec == 1) ? duty(dr[g][2:0]) : 3'd0;
				end
				1: prod <= gap * ((sec == 0) ? K_A : (sec == 1 && dr[g][3]) ? K_D2 : K_D1);
				2: begin
					if (sec == 0) begin
						eg[ev[2:0]] <= egv + change;
						if (!arm[g] && egv[27:24] >= 13) sect[ev[2:0]] <= 1;      // about 80 %
					end
					else if (sec != 3) eg[ev[2:0]] <= egv - fall;
				end
				3: ev <= ev + 1'd1;
			endcase
		end

		if (we) casez (addr)
			4'b0???: begin
				if (addr[2:0] == 7) held8 <= din[7];
				if (din[7]) begin
					sect[addr[2:0]]  <= 0;
					nmode[addr[2:0]] <= (din >= 8'hD8);
					if (din < 8'hD8) {per[addr[2:0]], obit[addr[2:0]]} <= note(din[6:0]);
				end
				else sect[addr[2:0]] <= arm[addr[2]] ? 2'd1 : 2'd2;
			end
			4'd8, 4'd9:   ar[addr[0]] <= din[2:0];
			4'd10, 4'd11: dr[addr[0]] <= din[3:0];
			4'd12, 4'd13: begin
				en[addr[0]]  <= din[3:0];
				arm[addr[0]] <= din[4];
				if (addr[0]) gate_on <= din[5];
				for (i = 0; i < 4; i = i + 1)
					if (din[4] && sect[{addr[0], i[1:0]}] == 1) sect[{addr[0], i[1:0]}] <= 0;
			end
			default:;
		endcase
	end
end

// ---------------------------------------------------------------- outputs
// Each voice swings by half its envelope to both sides: +-1024 at most.
reg [2:0] sv;
reg signed [13:0] s2, s4, s8, s16;
wire [3:0] ft = feet(tg[sv], obit[sv], nmode[sv], nclk);
wire signed [13:0] vol = {4'd0, eg[sv][27:18]};
always @(posedge clk) begin
	sv <= sv + 1'd1;
	if (sv[1:0] == 0) begin
		s2  <= ft[0] ? vol : -vol;
		s4  <= ft[1] ? vol : -vol;
		s8  <= ft[2] ? vol : -vol;
		s16 <= ft[3] ? vol : -vol;
		if (sv[2]) begin
			o2_1 <= en[0][3] ? s2 : 14'sd0; o4_1  <= en[0][2] ? s4  : 14'sd0;
			o8_1 <= en[0][1] ? s8 : 14'sd0; o16_1 <= en[0][0] ? s16 : 14'sd0;
		end
		else begin
			o2_2 <= en[1][3] ? s2 : 14'sd0; o4_2  <= en[1][2] ? s4  : 14'sd0;
			o8_2 <= en[1][1] ? s8 : 14'sd0; o16_2 <= en[1][0] ? s16 : 14'sd0;
		end
	end
	else begin
		s2  <= ft[0] ? s2  + vol : s2  - vol;
		s4  <= ft[1] ? s4  + vol : s4  - vol;
		s8  <= ft[2] ? s8  + vol : s8  - vol;
		s16 <= ft[3] ? s16 + vol : s16 - vol;
	end
	if (rst) sv <= 0;
end

endmodule
