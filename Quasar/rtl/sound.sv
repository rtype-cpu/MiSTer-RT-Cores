//============================================================================
//  Quasar sound board, from the circuit diagram in the manual (page 19)
//
//  An 8035 with a DAC, a 555 whose pitch falls while C30 runs empty ("suono
//  invader", the enemy shot) and the tone of the first object chip meet at
//  one point and go to the amplifier. The point is calculated from the parts:
//
//    DAC    LM1408, 3.3K, 5.6K, C35 0.1u to ground, C36 0.1u
//    555    100K, C33 0.1u
//    tone   47K, C37 0.1u
//    bias   2 x 47K
//
//  The filter after it (19 kHz) and the amplifier are left out.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The 555 that makes the sound of the enemy's shot is in the schematics in the manual; MAME
// does not model it.
//
// Only the tone of the first 2636 goes to the amplifier, from the schematics in the manual;
// this differs from MAME, which plays all three.
module sound
(
	input             clk,         // 57.27 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [10:0] rom_addr,
	input       [7:0] rom_data,

	input       [4:0] cmd,         // 3-0 to the 8035, 4 starts the 555
	input       [3:0] sw,          // sound switches, 1 = off (open)
	input             tone,        // sound output of the first object chip

	output reg [15:0] audio
);

// ---------------------------------------------------------------- 8035, 6 MHz / 15 = 400 kHz = clk * 22 / 3150

reg [11:0] acc = 0;
reg        ce = 0;
always @(posedge clk) begin
	ce <= 0;
	if (!pause) begin
		if (acc >= 12'd3150 - 12'd22) begin acc <= acc - (12'd3150 - 12'd22); ce <= 1; end
		else acc <= acc + 12'd22;
	end
end

wire [11:0] pa;
wire  [7:0] rom_q, xa, xd, dac, p2;
wire        xw;
dpram #(11) rom
(
	.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(),
	.b_addr(pa[10:0]), .b_dout(rom_q)
);

wire [7:0] ram_q;
dpram #(7) ram
(
	.clk(clk), .a_addr(xa[6:0]), .a_din(xd), .a_we(xw & ~xa[7]), .a_dout(ram_q),
	.b_addr(7'd0), .b_dout()
);

mcs48 cpu
(
	.clk(clk), .reset(reset), .ce(ce),
	.rom_addr(pa), .rom_data(rom_q),
	.x_addr(xa), .x_dout(xd), .x_din(xa[7] ? {2'b00, sw[3], sw[2], cmd[3:0]} : ram_q), .x_wr(xw),
	.p1_in(8'hFF), .p2_in(8'hFF), .p1(dac), .p2(p2),
	.t0(1'b1), .t1(cmd[3:0] == 4'd0), .int_n(sw[0])
);

// ---------------------------------------------------------------- the analogue part
//
// One pass of 64 clk is 1.1175 us. Voltages: 1 V = 2^22. Factors: time / RC * 2^26.

localparam signed [18:0]
	K_DAC   = 19'd84263,           // 8.9K, 0.1u
	K_BIAS  = 19'd31912,           // 23.5K, 0.1u
	K_TONE  = 19'd15956,           // 47K, 0.1u
	K_555   = 19'd7500,            // 100K, 0.1u
	K_CHG   = 19'd116816,          // 82K + 560K, 1n
	K_DIS   = 19'd133915,          // 560K, 1n
	K_C30   = 19'd4085,            // 100K, 47u, once in 256 passes
	K_C30D  = 19'd4982,            // 82K, 47u, the same, while pin 7 is low
	K_C30C  = 19'd636;             // 642K, 47u
localparam signed [31:0]
	V5     = 32'sd20971520,
	V_LOW  = 32'sd6990507,         // 1/3 of 5 V
	V_HIGH = 32'sd13981013,        // 2/3
	V_C30  = 32'sd47185920,        // 12 V less one diode
	V_TONE = 32'sd16777216,        // 4 V
	V_OUT  = 32'sd15099494;        // 3.6 V

reg signed [31:0] vd, v36, v37, v33;     // C35, C36, C37, C33
reg signed [31:0] vc, vs;                // C31, C30
reg               out;                   // the 555's output; pin 7 is low while it is low

wire               on    = cmd[4];
wire signed [31:0] n     = vd - v36;
wire signed [31:0] v_dac = V5 - (({24'd0, dac} * 32'd20971520) >> 8);

reg         [5:0] step = 0;
reg         [7:0] pass = 0;
reg signed [31:0] x;
reg signed [18:0] k;
reg signed [31:0] y;
reg signed [31:0] i_bias, i_tone, i_555;
wire signed [50:0] prod = x * k;
always @(posedge clk) begin
	step <= step + 6'd1;
	y <= 32'(prod >>> 26);
	case (step)
		// currents, as volts per pass into 0.1u
		0: begin x <= n;                                    k <= K_BIAS; end
		2: i_bias <= y;
		3: begin x <= (tone & ~pause ? V_TONE : 32'sd0) - v37 - n; k <= K_TONE; end
		5: i_tone <= y;
		6: begin x <= (out ? V_OUT : 32'sd0) - v33 - n;     k <= K_555; end
		8: i_555 <= y;
		9: begin x <= v_dac - vd;                           k <= K_DAC; end
		11: begin
			vd  <= vd + y - (i_bias - i_tone - i_555);
			v36 <= v36 + (i_bias - i_tone - i_555);
			v37 <= v37 + i_tone;
			v33 <= v33 + i_555;
		end

		// the 555
		12: if (out) begin x <= vs - vc; k <= K_CHG; end else begin x <= -vc; k <= K_DIS; end
		14: if (!pause) begin
			vc <= vc + y;
			if (!on) out <= 0;
			else if (vc >= V_HIGH) out <= 0;
			else if (vc <= V_LOW)  out <= 1;
		end

		// C30: full while the 555 is off, then it runs empty
		15: begin x <= -vs; k <= K_C30; end
		17: if (pass == 0 && on && !pause) vs <= vs + y;
		18: if (out) begin x <= vc - vs; k <= K_C30C; end else begin x <= -vs; k <= K_C30D; end
		20: begin
			if (pass == 0 && on && !pause) vs <= vs + y;
			if (!on) vs <= vs + ((V_C30 - vs) >>> 13);
			if (!pause) pass <= pass + 8'd1;
		end
		21: audio <= (n > 32'sd8388607) ? 16'h7FFF : (n < -32'sd8388607) ? 16'h8001 : n[23:8];
		default: ;
	endcase
	if (reset) begin
		vd <= V5; v36 <= V5; v37 <= 0; v33 <= 0; vc <= 0; vs <= V_C30; out <= 0; step <= 0; pass <= 0;
	end
end

endmodule
