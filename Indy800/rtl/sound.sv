//============================================================================
//  Indy 800: the sound of the eight car boards, from sheet 2 of their drawing
//
//  Engine:  a 555 whose current follows the speed, divided by 3, 6 and 4
//  Horn:    760 Hz out of the car's line counter
//  Screech: an LM324 oscillator of about 790 Hz, disturbed by the noise
//  Crunch:  the noise for 0.6 s after a crash
//  The resistors and capacitors of the mixer are followed. The setting of the
//  engine's pot (62K of 250K) and the level of the noise are not in the manual.
//  The machine had one loudspeaker for each player; here all are mixed.
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input                    clk,        // 57.27 MHz
	input                    reset, stop,
	input             [39:0] speed,
	input              [7:0] skid, crash, tone, quiet,
	input              [1:0] volume,     // the switch of the machine: full, 1/2, 1/4, 1/8
	output reg signed [15:0] out
);

// one step in 4.47 us: 256 clocks. The cars are done one after the other
`ifdef FASTSIM
reg  [5:0] cnt = 0;
`else
reg  [7:0] cnt = 0;
`endif
always @(posedge clk) cnt <= cnt + 1'd1;
wire       cars = cnt < 32;
wire [2:0] n    = cnt[4:2];
wire [1:0] sub  = cnt[1:0];
reg  [5:0] sdiv = 0;
always @(posedge clk) if (&cnt) sdiv <= sdiv + 1'd1;
wire       slow = sdiv == 0;                                  // every 286 us

function [12:0] rate(input [4:0] s);                          // charge of the 555's capacitor in one step
	case (s)
		5'd0: rate = 13'd766; 5'd1: rate = 13'd859; 5'd2: rate = 13'd966; 5'd3: rate = 13'd1061;
		5'd4: rate = 13'd1211; 5'd5: rate = 13'd1307; 5'd6: rate = 13'd1417; 5'd7: rate = 13'd1514;
		5'd8: rate = 13'd1725; 5'd9: rate = 13'd1824; 5'd10: rate = 13'd1935; 5'd11: rate = 13'd2034;
		5'd12: rate = 13'd2188; 5'd13: rate = 13'd2287; 5'd14: rate = 13'd2400; 5'd15: rate = 13'd2499;
		5'd16: rate = 13'd2850; 5'd17: rate = 13'd2950; 5'd18: rate = 13'd3063; 5'd19: rate = 13'd3163;
		5'd20: rate = 13'd3319; 5'd21: rate = 13'd3420; 5'd22: rate = 13'd3533; 5'd23: rate = 13'd3634;
		5'd24: rate = 13'd3851; 5'd25: rate = 13'd3951; 5'd26: rate = 13'd4065; 5'd27: rate = 13'd4166;
		5'd28: rate = 13'd4323; 5'd29: rate = 13'd4424; 5'd30: rate = 13'd4538; 5'd31: rate = 13'd4639;
	endcase
endfunction

reg [22:0] lf = 1;                                            // noise
always @(posedge clk) if (cars && sub == 0) lf <= {lf[21:0], lf[22] ^ lf[17]};

//////////////////////////// oscillators

reg [24:0] inc[0:7];                                          // 12 bits of fraction: the 10 uF let the pitch follow in 0.43 s
reg [19:0] ph[0:7];
reg  [4:0] dis[0:7];
reg  [1:0] d3[0:7], d4[0:7];
reg        d6[0:7];
reg signed [22:0] vs[0:7];                                    // capacitor of the screech, 1 V = 1024 and 8 bits of fraction
reg        yh[0:7];
reg [11:0] cr[0:7];

reg signed [19:0] pert = 0;                                   // noise, 1 V = 1024 and 4 bits of fraction
reg        [24:0] r_inc;
reg        [19:0] r_ph;
reg         [4:0] r_dis;
reg  signed [22:0] r_vs;
reg               r_yh, r_q, r_sk;
reg        [24:0] w_inc;
wire       [20:0] sum  = {1'b0, r_ph} + r_inc[24:12];
wire signed [25:0] goal = $signed({1'b0, rate(speed[n*5 +: 5]), 12'd0});
wire signed [25:0] dif  = goal - $signed({1'b0, r_inc});
wire signed [22:0] vt   = r_yh ? 23'sd3538944 : 23'sd26112;    // 13.5 V, 0.1 V
wire signed [22:0] vd   = vt - r_vs;
wire signed [26:0] vm   = (27'(vd) <<< 4) - vd;
wire signed [14:0] th   = (r_yh ? 15'sd7281 : 15'sd3881) + 15'(pert >>> 6) - 15'(pert >>> 8);
integer i;
reg signed [17:0] tn = 0, tp = 0;                             // what reaches node N, and P directly
reg signed  [4:0] tc = 0;                                     // crunch
always @(posedge clk) begin
	if (cars) case (sub)
		0: begin
			r_inc <= inc[n]; r_ph <= ph[n]; r_dis <= dis[n]; r_vs <= vs[n]; r_yh <= yh[n];
			r_q   <= quiet[n] | stop; r_sk <= skid[n];
			if (n == 0) begin tn <= 0; tp <= 0; tc <= 0; end
		end
		1: if (!stop) begin
			if (slow) inc[n] <= r_inc + 25'(dif >>> 11) + 25'(dif >>> 13) + 25'(dif >>> 14);
			if (r_dis != 0) begin
				dis[n] <= r_dis - 1'd1;
				if (r_dis == 1) begin                                    // the 555 goes high: the dividers count
					d3[n] <= d3[n] == 2 ? 2'd0 : d3[n] + 1'd1;
					if (d3[n] == 2) d6[n] <= ~d6[n];
					d4[n] <= d4[n] + 1'd1;
				end
			end
			else begin ph[n] <= sum[20] ? 20'd0 : sum[19:0]; if (sum[20]) dis[n] <= 5'd23; end
			if (quiet[n]) begin d3[n] <= 0; d6[n] <= 0; d4[n] <= 0; end
			if (!r_sk) begin vs[n] <= 23'sd78643; yh[n] <= 1; end
			else begin
				vs[n] <= r_vs + 23'(vm >>> 12);
				if (r_yh ? (r_vs >>> 8) >= th : (r_vs >>> 8) <= th) yh[n] <= ~r_yh;
			end
			if (crash[n]) cr[n] <= 12'd2012; else if (slow && cr[n] != 0) cr[n] <= cr[n] - 1'd1;
		end
		2: if (!r_q) begin
			tn <= tn + (d3[n] == 1 ? 18'sd375 : -18'sd375) + (d6[n] ? 18'sd375 : -18'sd375) + (d4[n][1] ? 18'sd375 : -18'sd375)
			         + (tone[n] ? 18'sd0 : -18'sd7501) + (r_sk ? (r_yh ? 18'sd76 : -18'sd76) : 18'sd0);
			if (r_sk) tp <= tp + (r_yh ? 18'sd137 : -18'sd137);
			if (cr[n] != 0) tc <= tc + (lf[0] ? 5'sd1 : -5'sd1);
		end
		default: ;
	endcase
	if (reset) for (i = 0; i < 8; i = i + 1) begin
		inc[i] <= {13'd766, 12'd0}; ph[i] <= 0; dis[i] <= 0; d3[i] <= 0; d4[i] <= 0; d6[i] <= 0; vs[i] <= 23'sd78643; yh[i] <= 1; cr[i] <= 0;
	end
end

//////////////////////////// mixer. 1 V = 4096 and 12 bits of fraction

reg signed [31:0] vn = 0, lp = 0, dc = 0;
reg signed [23:0] nc = 0;                                     // crunch behind the 1 kHz of the noise amplifier, 1 V = 256 and 8 bits
reg signed [31:0] p = 0, hp = 0;
reg signed [15:0] cv = 0;
reg signed [28:0] mx = 0;
wire signed [10:0] gain = volume == 0 ? 11'sd1023 : volume == 1 ? 11'sd512 : volume == 2 ? 11'sd254 : 11'sd133;
always @(posedge clk) begin
	case (cnt)
		33: begin
			pert <= pert + (((lf[3] ? 20'sd124518 : -20'sd124518) - pert) >>> 5) - (((lf[3] ? 20'sd124518 : -20'sd124518) - pert) >>> 8);
			nc   <= nc + (24'(tc * 24'sd498073 - nc) >>> 5) - (24'(tc * 24'sd498073 - nc) >>> 8);
		end
		34: cv <= 16'(nc >>> 8);
		35: vn <= vn + ((((32'(tn) <<< 12) + (cv * 16'sd148 <<< 4)) - vn) >>> 14) * 32'sd132;
		36: p  <= (vn >>> 1) + (32'(tp) <<< 12) + (cv * 16'sd266 <<< 4);
		37: begin lp <= lp + ((p - lp) >>> 14) * 32'sd147; hp <= p - lp; end
		38: begin dc <= dc + ((hp - dc) >>> 12) + ((hp - dc) >>> 14); hp <= hp - dc; end
		39: mx <= 29'(hp >>> 12) * gain;
		40: out <= (mx >>> 8) + (mx >>> 11) + (mx >>> 12) > 32767 ? 16'sh7FFF : (mx >>> 8) + (mx >>> 11) + (mx >>> 12) < -32768 ? 16'sh8000 : 16'((mx >>> 8) + (mx >>> 11) + (mx >>> 12));
		default: ;
	endcase
	if (reset) begin vn <= 0; lp <= 0; dc <= 0; nc <= 0; pert <= 0; out <= 0; end
end
endmodule
