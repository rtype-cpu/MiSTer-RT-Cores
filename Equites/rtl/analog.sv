//============================================================================
//  Alpha Denshi sound board 59MC07: bass, bongos, cymbal, hi-hat and the
//  filters of the two D/A outputs
//
//  Source: schematic "Alpha Denshi Co. SOUND BOARD NO.59 MC 07", Rev 1.1, 2008,
//  drawn from a board by a collector.
//  Bongos, cymbal, bass envelope and filters follow the schematic; MAME does not model them.
//
//  The circuits are calculated 187500 times a second. Voltages are in units of
//  2^-26 volt. sim/analog_values.py works out the constants from the parts.
//
//  Left out: writes to C0C0 reach the cymbal through C106 (value unknown) and a
//  diode. The diode never lets C106 charge again, so only the first write after
//  power-on could be heard.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module analog59
(
	input              clk,           // 48 MHz
	input              reset,
	input              pause,

	input              gate,          // MSM5232, pin 42
	input              solo8, solo16, // MSM5232, pins 1 and 2
	input        [5:0] pc,            // 8155: volume, long bass, 16' on
	input        [7:0] bass_vol,
	output reg signed [25:0] bass,    // 2^-20 volt at the output of the music mixer

	input        [7:0] ioa, iob,      // ports of the AY-3-8910
	input              noise,         // MSM5232, pin 22
	output reg signed [25:0] drums,   // 2^-20 volt at the output of the music mixer

	input        [5:0] dac1, dac2,
	output signed [17:0] voice1, voice2   // 2^-10 of a step
);

typedef logic signed [33:0] volt;

function automatic volt times(input volt a, input [17:0] k, input [4:0] s);      // a * k / 2^s
	logic signed [52:0] p;
	p = a * $signed({1'b0, k});
	return volt'(p >>> s);
endfunction

reg [7:0] div;
wire      tick = (div == 0) & ~pause;
always @(posedge clk) div <= reset ? 8'd0 : div + 1'd1;

localparam volt TOP = 34'sd147639501;            // 2.2 V reach the switching transistors

// ---------------------------------------------------------------- bass
// GATE goes through a transistor, so its falling edge starts a 74LS123 (47K,
// 4.7 uF: 82 ms). 0.47 uF is charged at once and empties through 660K. PC4 adds
// a second 0.47 uF. The two solo outputs short the envelope to ground.

reg        gate_old;
reg [13:0] shot_b;
volt       env_b, fall_b;
wire       bass_on = ~(solo8 | (solo16 & pc[5]));
reg signed [45:0] bass_p;
wire       [11:0] bass_gain = {1'b0, bass_vol, 3'b0} + bass_vol + bass_vol;
always @(posedge clk) begin
	gate_old <= gate;
	fall_b   <= times(env_b, pc[4] ? 18'd577 : 18'd1154, 5'd26);
	bass_p   <= (bass_on ? env_b : 34'sd0) * $signed({1'b0, bass_gain});
	bass     <= 26'(bass_p >>> 19);               // 0.287 at full volume, 2^-26 to 2^-20 V
	if (reset) begin shot_b <= 0; env_b <= 0; end
	else begin
		if (tick && shot_b != 0) shot_b <= shot_b - 1'd1;
		if (gate_old & ~gate)    shot_b <= 14'd15325;
		if (shot_b != 0)         env_b <= TOP;
		else if (tick)           env_b <= env_b - fall_b;
	end
end

// ---------------------------------------------------------------- envelopes of cymbal and hi-hat
// Port B bit 3: after the 3.8 ms of a 74LS123, 22K charge 0.47 uF as long as the
// bit is set, then 220K empty it. Port B bit 2: 47K and 660K.

reg        b3_old;
reg  [9:0] shot_c;
volt       env_c, step_c, env_h, step_h;
wire       charge_c = b3_old & iob[3] & (shot_c == 0);
always @(posedge clk) begin
	step_c <= charge_c ? times(TOP - env_c, 18'd34606, 5'd26) : times(-env_c, 18'd3461, 5'd26);
	step_h <= iob[2]   ? times(TOP - env_h, 18'd16201, 5'd26) : times(-env_h, 18'd1154, 5'd26);
	if (reset) begin b3_old <= 0; shot_c <= 0; env_c <= 0; env_h <= 0; end
	else if (tick) begin
		b3_old <= iob[3];
		if (iob[3] & ~b3_old) shot_c <= 10'd717;
		else if (shot_c != 0) shot_c <= shot_c - 1'd1;
		env_c <= env_c + step_c;
		env_h <= env_h + step_h;
	end
end

// ---------------------------------------------------------------- bongos and cymbal
// Four op amp resonators. Both edges of a port bit hit a bongo through 2200 pF.
// The cymbal is hit by the noise, which switches its envelope to ground:
// 0.01 uF in series, 1.32K at the input, 10K more while the switch is open.

reg signed [33:0] x[0:3], y[0:3];
reg  [2:0] n;                         // 4 = done
reg  [2:0] st;
reg  [7:0] ioa_old;
reg        iob7_old;
reg  [2:0] pend, sign;
volt       pass, hold, over, dx, dy, lx, ly, xn, kick;
reg [17:0] turn, loss;
localparam volt CLIP = 34'sd107374182;           // the cymbal's op amp has 1.6 V to each side

always @(*) case (n[1:0])
	2'd0: begin turn = 18'd4421; loss = 18'd35782; end      // 503 Hz, 10 ms
	2'd1: begin turn = 18'd1954; loss = 18'd10845; end      // 222 Hz, 33 ms
	2'd2: begin turn = 18'd943;  loss = 18'd3579;  end      // 107 Hz, 100 ms
	2'd3: begin turn = 18'd8719; loss = 18'd63883; end      // 992 Hz, 5.6 ms
endcase

always @(posedge clk) begin
	over <= (noise ? 34'sd0 : env_c) - hold;
	xn   <= x[n[1:0]];
	dx   <= times(y[n[1:0]], turn, 5'd18);
	dy   <= times(x[n[1:0]], turn, 5'd18);
	lx   <= times(x[n[1:0]], loss, 5'd26);
	ly   <= times(y[n[1:0]], loss, 5'd26);
	kick <= (n[1:0] == 3) ? times(pass, 18'd76116, 5'd16)
	      : !pend[n[1:0]] ? 34'sd0
	      : (n[1:0] == 0) ? (sign[0] ? 34'sd153008210 : -34'sd153008210)        // 2.28 V
	      : (n[1:0] == 1) ? (sign[1] ? 34'sd98650030  : -34'sd98650030)         // 1.47 V
	      :                 (sign[2] ? 34'sd69122130  : -34'sd69122130);        // 1.03 V

	if (reset) begin
		x[0] <= 0; x[1] <= 0; x[2] <= 0; x[3] <= 0; y[0] <= 0; y[1] <= 0; y[2] <= 0; y[3] <= 0;
		n <= 4; st <= 0; pend <= 0; sign <= 0; hold <= 0; pass <= 0;
		ioa_old <= ioa; iob7_old <= iob[7];
	end
	else if (tick) begin
		n  <= 0;
		st <= 0;
		pend <= {iob[7] ^ iob7_old, ioa[3] ^ ioa_old[3], ioa[7] ^ ioa_old[7]};
		sign <= {iob[7], ioa[3], ioa[7]};
		ioa_old <= ioa; iob7_old <= iob[7];
		pass <= noise ? over : times(over, 18'd30568, 5'd18);
		hold <= hold + times(over, noise ? 18'd87132 : 18'd12064, 5'd18);
	end
	else if (!n[2]) begin
		st <= st + 1'd1;
		case (st)
			3: x[n[1:0]] <= xn + dx - lx + kick;
			5: if (n[1:0] == 3) begin
				if (xn > CLIP)       x[3] <= CLIP;
				else if (xn < -CLIP) x[3] <= -CLIP;
			end
			7: begin y[n[1:0]] <= y[n[1:0]] - dy - ly; n <= n + 1'd1; end
			default:;
		endcase
	end
end

// ---------------------------------------------------------------- hi-hat
// The noise switches the envelope, port B bit 6 = 0 holds it down. Then 5600 pF,
// 33 mH to ground and 5600 pF again. The source is taken as 5K, between the
// 10K of the open and the 0 ohm of the closed switch.

volt  c1, c2, il, va, va_p, hat_src, hat_low, hat;
volt  i1, i2;
always @(posedge clk) begin
	hat_src <= (noise | ~iob[6]) ? 34'sd0 : env_h;
	// in volts for 1K: va = ((src - c1) / 5 + c2 / 13.2 - il) * 3.626
	va_p <= times(hat_src - c1, 18'd190128, 5'd18) + times(c2, 18'd72018, 5'd18) - times(il, 18'd237660, 5'd16);
	va   <= va_p;
	i1   <= times(hat_src - c1 - va, 18'd52429, 5'd18);
	i2   <= times(va - c2, 18'd19859, 5'd18);
	if (reset) begin c1 <= 0; c2 <= 0; il <= 0; hat_low <= 0; hat <= 0; end
	else if (tick) begin
		c1 <= c1 + times(i1, 18'd249661, 5'd18);              // 5.33 us / 5600 pF / 1K
		c2 <= c2 + times(i2, 18'd249661, 5'd18);
		hat     <= va - c2 - hat_low;                         // 0.01 uF, 4.7K
		hat_low <= hat_low + times(va - c2 - hat_low, 18'd28121, 5'd18);
	end
	else if (div == 128 && !pause) il <= il + times(va, 18'd42367, 5'd18);      // 5.33 us * 1K / 33 mH
end

// ---------------------------------------------------------------- mix of the drums
// 4066 switches with 22K and 39K, 47K and 104K, then a gain of 0.47

function automatic [17:0] bongo_vol(input [1:0] v);
	case (v)
		2'd1: return 18'd56099;
		2'd2: return 18'd86246;
		2'd3: return 18'd115606;
		default: return 18'd0;
	endcase
endfunction
volt mb1, mb2, mb3, mcy, cym_sum;
always @(posedge clk) begin
	cym_sum <= (x[3] + pass > CLIP) ? CLIP : (x[3] + pass < -CLIP) ? -CLIP : x[3] + pass;
	mb1   <= times(x[0], bongo_vol(ioa[5:4]), 5'd24);
	mb2   <= times(x[1], bongo_vol(ioa[1:0]), 5'd24);
	mb3   <= times(x[2], bongo_vol(iob[5:4]), 5'd24);
	mcy   <= times(cym_sum, (iob[1:0] == 3) ? 18'd73138 : iob[1] ? 18'd52429 : iob[0] ? 18'd24904 : 18'd0, 5'd24);
	drums <= 26'(mb1 + mb2 + mb3 + mcy + (hat >>> 6));
end

// ---------------------------------------------------------------- D/A outputs
// Three poles each, and four more for the first one. All resistors are 10K.

dac_filter #(.LONG(1)) filter1 (.*, .in(dac1), .out(voice1));
dac_filter #(.LONG(0)) filter2 (.*, .in(dac2), .out(voice2));

endmodule

module dac_filter #(parameter LONG = 0)
(
	input               clk, reset, tick,
	input         [5:0] in,
	output signed [17:0] out
);
	typedef logic signed [27:0] lvl;                          // 2^-20 of a step
	function automatic lvl k(input lvl a, input [17:0] c);
		logic signed [46:0] p;
		p = a * $signed({1'b0, c});
		return lvl'(p >>> 18);
	endfunction
	lvl a, b, c, d, e, f, g;
	lvl da, db, dc, dd, de, df, dg;
	lvl s;
	assign s = {2'b00, in, 20'd0};
	always @(posedge clk) begin
		da <= k(s - a, 18'd13981) - k(a - b, 18'd13981);                 // 0.01 uF
		dc <= k(b - c, 18'd42367);                                       // 3300 pF
		db <= k(a - b, 18'd9321) - k(b - c, 18'd9321) + dc;              // 0.015 uF to the output
		de <= k(d - e, 18'd63550);                                       // 2200 pF
		dd <= k(c - d, 18'd6355) - k(d - e, 18'd6355) + de;              // 0.022 uF
		dg <= k(f - g, 18'd24966);                                       // 5600 pF
		df <= k(e - f, 18'd13981) - k(f - g, 18'd13981) + dg;            // 0.01 uF
		if (reset) begin a <= 0; b <= 0; c <= 0; d <= 0; e <= 0; f <= 0; g <= 0; end
		else if (tick) begin
			a <= a + da; b <= b + db; c <= c + dc;
			d <= d + dd; e <= e + de; f <= f + df; g <= g + dg;
		end
	end
	assign out = LONG ? 18'(g >>> 10) : 18'(c >>> 10);
endmodule
