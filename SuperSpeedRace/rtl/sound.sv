//============================================================================
//  Super Speed Race: audio board A084-90900-C762
//
//  The analog circuit is solved step by step 192,190 times a second by one
//  multiplier. sound_prog.hex is the list of sums (written from the part values
//  of the schematic by tools/sndasm.py), sound_mc.hex the measured-by-calculation
//  table of the MC3340 gain control, sound_init.hex the voltages at the start.
//
//  A word of the program: factor * (register a - register b), added to the sum
//  if its flag is set; the last word of a sum limits it and stores it.
//  Voltages are 36 bits with 28 bits after the point.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The noise register has 17 stages and repeats after 131071 steps, from the schematics in the
// Midway manual; this differs from MAME, where it repeats after 559.
module sound
#(parameter [13:0] NOISE_DIV = 14'd7045)      // two-gate oscillator, 2.2 x 56k x 0.001 uF: 8.1 kHz
(
	input             clk,
	input             reset, run,
	input       [5:0] snd1,           // 0-3 speed, 4 high gear, 5 low gear
	input       [4:0] snd2,           // 0 boom, 1 engine off, 2 skid, 3 crash noise, 4 silence
	output reg [15:0] audio
);

localparam [8:0] STEPS = 9'd298;               // clocks a sample
localparam [5:0] R_ENG = 6'd2, R_OUT = 6'd52;     // from sndasm.py

// ---------------------------------------------------------------- noise: 17-stage shift register

reg [13:0] ndiv = 0;
reg [16:0] sr = '1;
always @(posedge clk) if (run) begin
	ndiv <= (ndiv == NOISE_DIV - 1'd1) ? 14'd0 : ndiv + 1'd1;
	if (ndiv == 0) sr <= {sr[15:0], sr[16] ^ sr[4]};
end

// ---------------------------------------------------------------- program

(* ramstyle = "M10K" *) reg [63:0] prog[0:511];
initial $readmemh("rtl/sound_prog.hex", prog);
reg [35:0] init[0:63];
initial $readmemh("rtl/sound_init.hex", init);

reg  [8:0] beat = 0, pc = 9'd511;              // beat stops in a pause, the sums of a sample are finished
reg        going = 0;
reg [63:0] word;
always @(posedge clk) begin
	word <= prog[pc];
	if (run) beat <= (beat == STEPS - 1'd1) ? 9'd0 : beat + 1'd1;
	if (run && beat == 0) pc <= 0; else if (pc != 9'd511) pc <= pc + 1'd1;
	going <= ~reset & (pc != 9'd511);
	if (reset) begin beat <= 0; pc <= 9'd511; end
end

wire        i_lut, i_first, i_last, i_flag;
wire  [1:0] i_clamp;
wire  [5:0] i_dst, i_sh, i_a, i_b;
wire  [6:0] i_wc, i_tc;
wire [17:0] i_m;
assign {i_lut, i_first, i_last, i_flag, i_clamp, i_dst, i_wc, i_tc, i_sh, i_m, i_a, i_b} = word[61:0];

// ---------------------------------------------------------------- registers and flags

(* ramstyle = "MLAB, no_rw_check" *) reg [35:0] ra[0:63];
(* ramstyle = "MLAB, no_rw_check" *) reg [35:0] rb[0:63];
reg [63:0] flags = 64'd1;
reg [35:0] eng = 0;
reg  [5:0] init_a = 0;

wire tc_ok = flags[i_tc[5:0]] ^ i_tc[6];
wire wc_ok = flags[i_wc[5:0]] ^ i_wc[6];

reg signed [35:0] a1, b1;
reg signed [36:0] d2;
reg signed [17:0] m1, m2;
reg signed [54:0] p3, p4;
reg signed [39:0] t5, acc;
reg  [5:0] sh1, sh2, sh3, sh4, dst1, dst2, dst3, dst4, dst5, dst6;
reg  [5:0] c1, c2, c3, c4, c5, c6;            // first, write, flag, clamp, used
reg        lut1;

wire signed [54:0] sh_out = p4 >>> (6'd9 + sh4);

// the limits of an amplifier on 5 V (0.03 to 4.5) and on 12 V (0 to 11.5)
wire signed [39:0] lo = c6[2] ? 40'sd8053064 : 40'sd0;
wire signed [39:0] hi = c6[2] ? 40'sd1207959552 : 40'sd3087007744;
wire signed [39:0] sum = (|c6[3:2] && acc < lo) ? lo : (|c6[3:2] && acc > hi) ? hi : acc;
wire               we = reset | (c6[5] & ~c6[4]);
wire         [5:0] wa = reset ? init_a : dst6;
wire        [35:0] wd = reset ? init[init_a] : sum[35:0];

always @(posedge clk) begin
	init_a <= init_a + 1'd1;
	// 1: registers
	a1 <= (i_a == R_ENG) ? eng : ra[i_a];
	b1 <= rb[i_b];
	m1 <= i_m; sh1 <= i_sh; dst1 <= i_dst; lut1 <= i_lut & going;
	c1 <= {i_last & wc_ok & going, i_flag, i_clamp, i_first, tc_ok};
	// 2: difference
	d2 <= a1 - b1; m2 <= c1[0] ? m1 : 18'sd0; sh2 <= sh1; dst2 <= dst1; c2 <= c1;
	// 3, 4: product
	p3 <= d2 * m2; sh3 <= sh2; dst3 <= dst2; c3 <= c2;
	p4 <= p3;      sh4 <= sh3; dst4 <= dst3; c4 <= c3;
	// 5: shift
	t5 <= sh_out[39:0]; dst5 <= dst4; c5 <= c4;
	// 6: sum
	acc <= c5[1] ? t5 : acc + t5; dst6 <= dst5; c6 <= c5;
	// 7: store
	if (we) begin ra[wa] <= wd; rb[wa] <= wd; end
	if (c6[5] & c6[4]) flags[dst6] <= (acc > 0);
	if (pc == 0) flags[12:0] <= {sr[12], snd2[4], snd2[3], snd2[2], snd2[1], snd2[0], snd1[5:0], 1'b1};
	if (c6[5] & ~c6[4] & (dst6 == R_OUT)) audio <= level[15:0];
	if (reset) begin flags <= 64'd1; audio <= 0; end
end

// ---------------------------------------------------------------- output, 1 V = 4000

wire signed [39:0] full = acc >>> 16;          // 1 V = 4096
wire signed [15:0] level = (full > 40'sd32767) ? 16'sh7FFF : (full < -40'sd32768) ? 16'sh8000 : full[15:0];

// ---------------------------------------------------------------- MC3340: table with interpolation

(* ramstyle = "M10K" *) reg [15:0] mc[0:2047];
initial $readmemh("rtl/sound_mc.hex", mc);
wire signed [35:0] vi_u = a1 + 36'sd402653184;                  // + 1.5 V, 1/32 V a column
wire signed [39:0] vc_u = {{1{b1[35]}}, b1, 3'b0} + {{3{b1[35]}}, b1, 1'b0};   // 0.1 V a row
reg  [5:0] col;
reg  [4:0] row;
reg  [7:0] fc, fr;
reg  [3:0] ls = 0;
reg [10:0] la;
reg [15:0] lq;
reg [16:0] lw, lw2;
reg [32:0] lp, ls_sum;
wire [8:0] wc = (la[0] ^ col[0]) ? {1'b0, fc} : 9'd256 - fc;
wire [8:0] wr = (la[6] ^ row[0]) ? {1'b0, fr} : 9'd256 - fr;
always @(posedge clk) begin
	lq <= mc[la]; lw <= wc * wr;
	lp <= lq * lw;
	if (lut1) begin
		{col, fc} <= vi_u[35] ? 14'd0 : (vi_u >= 36'sd528482304) ? {6'd62, 8'd255} : vi_u[28:15];
		{row, fr} <= vc_u[39] ? 13'd0 : (vc_u >= 40'sd8321499136) ? {5'd30, 8'd255} : vc_u[32:20];
		ls <= 4'd1;
	end
	else if (ls != 0) begin
		ls <= ls + 1'd1;
		case (ls)
			4'd1: la <= {row, col};
			4'd2: la <= {row, col + 1'd1};
			4'd3: la <= {row + 1'd1, col};
			4'd4: begin la <= {row + 1'd1, col + 1'd1}; ls_sum <= lp; end
			4'd5, 4'd6, 4'd7: ls_sum <= ls_sum + lp;
			4'd8: begin eng <= {4'd0, ls_sum[32:1]}; ls <= 0; end
			default: ls <= 0;
		endcase
	end
end

endmodule
