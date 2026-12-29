//============================================================================
//  Birdie King sound board, analog part
//
//  Values from the schematic of the sound board. The two AY-3-8910 set the
//  volumes and filters with their own port pins:
//
//  AY 1, all channels, goes two ways that are added again:
//    straight, inverted, behind 0.1 uF / 10K,    off when port B bit 4 is 1
//    through a low pass (B0, B1 pick the corner), off when port B bit 5 is 1
//    then a volume ladder on port A
//  AY 2, all channels, straight, no volume
//  AY 2 port A is an 8 bit DAC: 4 kHz low pass, volume ladder on AY 2 port B
//  All of it goes through a last 3.6 kHz low pass.
//
//  Before all that each sound chip is averaged over 1024 clocks. Tones with the periods
//  0, 1 (93.75 kHz) and 2 (46.9 kHz) fit in there a whole number of times and leave only
//  their mean level, so they can't come back as a whistle when the output is sampled.
//
//  One multiplier works through the filters every 256 clocks (187.5 kHz).
//  1 V = 2^19. Coefficients are 2^24 = 1.
//
//  Assumed, not in the schematic: one AY channel at full level makes 1 V on
//  the 1K load, channels add up, and the DAC makes 4.5 V.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module analog
(
	input             clk,         // 48 MHz
	input             reset,
	input             raw,         // 1: no filters and no volumes, the plain mix of the sources
	input             mute,
	input             stop,        // paused: everything stands still

	input       [9:0] ay1,         // sum of the three channels, 255 = one channel at full level
	input       [9:0] ay2,
	input       [7:0] ay1_pa,      // port pins, high when they are inputs
	input       [7:0] ay1_pb,
	input       [7:0] ay2_pa,
	input       [7:0] ay2_pb,

	output reg [15:0] audio        // signed
);

typedef logic signed [26:0] s27;

// volume ladder: bit 7 4.7K, 10K, 20K, 39K, 82K, 150K, 330K, bit 0 680K to ground
// AY 1: two times 10K feed it. DAC: 3.9K. Both then have a gain of 1M / 390K.
// Conductances in nS, results as coefficients.
function automatic int ladder(input [7:0] b);
	ladder = (b[7] ? 212766 : 0) + (b[6] ? 100000 : 0) + (b[5] ? 50000 : 0) + (b[4] ? 25641 : 0)
	       + (b[3] ? 12195  : 0) + (b[2] ? 6667   : 0) + (b[1] ? 3030  : 0) + (b[0] ? 1471  : 0);
endfunction

// Gains with 1M / 390K included: 2688656 = 2^20 * 2.5641, scaled to stay in 32 bits.
reg [25:0] vol_ay [0:255];
reg [25:0] vol_dac[0:255];
initial for (int i = 0; i < 256; i++) begin
	vol_ay [i] = 26'(((2688656 / 8) * 1000 / ((200000 + ladder(8'(i))) / 100)) * 128);
	vol_dac[i] = 26'(((2688656 / 8) * 1000 / ((256410 + ladder(8'(i))) / 256)) * 128);
end

reg [25:0] g_ay, g_dac;
always @(posedge clk) begin
	g_ay  <= vol_ay [ay1_pa];
	g_dac <= vol_dac[ay2_pb];
end

// low pass of AY 1: R 1M in, 180K back, 270K, 470 pF and the capacitors that B0 and B1 ground
localparam s27 A0 = 27'sd1635328, B0 = 27'sd9085136;                         // no capacitor
localparam s27 A1 = 27'sd19038,   B1 = 27'sd105767, S1 = 27'sd195316;        // 4.7 nF
localparam s27 A2 = 27'sd8948,    B2 = 27'sd49710,  S2 = 27'sd91797;         // 10 nF
localparam s27 A3 = 27'sd6087,    B3 = 27'sd33817,  S3 = 27'sd62448;         // both
localparam s27 C2 = 27'sd705113;
// low pass of the DAC: 2.2M in, 1M back, 270K, 120 pF, 47 pF
localparam s27 DA = 27'sd338933, DB = 27'sd745654, DS = 27'sd3846263, DC = 27'sd7051227;

localparam s27 K_159HZ  = 27'sd89478;     // 0.1 uF into 10K
localparam s27 K_1HZ6   = 27'sd899;       // 0.1 uF into 1M
localparam s27 K_3K6    = 27'sd2033602;   // 2K, 0.022 uF
localparam s27 G_4_7    = 27'sd39426458;  // half of 4.7
localparam s27 G_AY2    = 27'sd26247209;  // half of 3.129

reg   [7:0] step = 0;

// mean of the last 1024 clocks: four sums of 256 clocks
reg  [17:0] acc1, acc2;
reg  [17:0] sum1[0:3], sum2[0:3];
wire [19:0] avg1 = 20'(sum1[0]) + 20'(sum1[1]) + 20'(sum1[2]) + 20'(sum1[3]);
wire [19:0] avg2 = 20'(sum2[0]) + 20'(sum2[1]) + 20'(sum2[2]) + 20'(sum2[3]);
always @(posedge clk) begin
	if (!stop) begin
		acc1 <= (step == 8'd255 ? 18'd0 : acc1) + 18'(ay1);
		acc2 <= (step == 8'd255 ? 18'd0 : acc2) + 18'(ay2);
		if (step == 8'd255) begin
			sum1[0] <= acc1;
			sum2[0] <= acc2;
			for (int i = 1; i < 4; i++) begin
				sum1[i] <= sum1[i - 1];
				sum2[i] <= sum2[i - 1];
			end
		end
	end
	if (reset) begin
		{acc1, acc2} <= 0;
		for (int i = 0; i < 4; i++) begin
			sum1[i] <= 0;
			sum2[i] <= 0;
		end
	end
end

s27         ma, mb;
reg signed [53:0] mp;
s27         p;
assign p = 27'(mp >>> 24);

s27 x1, x2, xd;                            // sources in volts
s27 lp1, lp1s, lp2, lpd;                   // slow parts, removed by the coupling capacitors
s27 n1, o1, nd, od;                        // filter nodes
s27 sum, mix, out, dc;
wire caps = |ay1_pb[1:0];

always @(posedge clk) begin
	if (!stop) begin
	step <= step + 1'd1;
	mp   <= ma * mb;

	// ma, mb set at step n are multiplied at n + 1; p is ready at n + 2
	case (step)
		0: begin
			x1 <= 27'((29'(avg1) * 29'd257) >> 7);    // 2056 / 1024 a step
			x2 <= 27'((29'(avg2) * 29'd257) >> 7);
			xd <= $signed({19'd0, ay2_pa}) * 27'sd9252;
		end
		// coupling capacitors
		2:  begin ma <= x1 - lp1;  mb <= K_159HZ; end
		3:  begin ma <= x1 - lp1s; mb <= K_1HZ6;  end
		4:  begin ma <= x2 - lp2;  mb <= K_1HZ6;  lp1  <= lp1  + p; end
		5:  begin ma <= od - lpd;  mb <= K_1HZ6;  lp1s <= lp1s + p; end
		6:  lp2 <= lp2 + p;
		7:  lpd <= lpd + p;
		// AY 1 low pass
		8:  begin ma <= x1 - lp1s; mb <= !caps ? A0 : ay1_pb[1:0] == 1 ? A1 : ay1_pb[1:0] == 2 ? A2 : A3; end
		9:  begin ma <= o1;        mb <= !caps ? B0 : ay1_pb[1:0] == 1 ? B1 : ay1_pb[1:0] == 2 ? B2 : B3; end
		10: begin ma <= -n1;       mb <= !caps ? 27'sd0 : ay1_pb[1:0] == 1 ? S1 : ay1_pb[1:0] == 2 ? S2 : S3;
		          sum <= caps ? n1 + p : p; end
		11: sum <= sum + p;
		12: sum <= sum + p;
		13: n1  <= sum;
		14: begin ma <= -n1;       mb <= C2; end
		// DAC low pass
		15: begin ma <= xd;        mb <= DA; end
		16: begin ma <= od;        mb <= DB; o1 <= o1 + p; end
		17: begin ma <= -nd;       mb <= DS; sum <= nd + p; end
		18: sum <= sum + p;
		19: sum <= sum + p;
		20: nd  <= sum;
		21: begin ma <= -nd;       mb <= DC; end
		// mix
		23: begin ma <= ay1_pb[5] ? 27'sd0 : -o1; mb <= G_4_7; od <= od + p; end
		25: mix <= (p <<< 1) - (ay1_pb[4] ? 27'sd0 : x1 - lp1);
		26: begin ma <= mix;       mb <= $signed({1'b0, g_ay});  end
		27: begin ma <= od - lpd;  mb <= $signed({1'b0, g_dac}); end
		28: begin ma <= x2 - lp2;  mb <= G_AY2; sum <= p; end
		29: sum <= sum + p;
		30: sum <= sum + (p <<< 1);
		31: if (raw) sum <= x1 + x2 + (xd >>> 1);
		32: begin ma <= sum - out; mb <= K_3K6; end
		34: out <= raw ? sum : out + p;
		35: begin ma <= out - dc;  mb <= K_1HZ6 <<< 2; end
		37: dc <= dc + p;
		38: sum <= mute ? 27'sd0 : out - dc;
		39: sum <= (sum - (sum >>> 2)) >>> LEVEL;
		40: audio <= (sum > 27'sd32767) ? 16'h7FFF : (sum < -27'sd32768) ? 16'h8000 : sum[15:0];
		default: ;
	endcase
	end

	if (reset) begin
		{lp1, lp1s, lp2, lpd} <= 0;
		{n1, o1, nd, od, out, dc} <= 0;
	end
end

localparam LEVEL = 7;                      // 3072 per volt: 10.7 V at full scale

endmodule
