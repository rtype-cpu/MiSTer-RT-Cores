//============================================================================
//  Atari Video Pinball sound, figure 4-18 of the manual
//
//    Note   a clock chosen by "octave", divided by 3, by 256 - note and by 2,
//           at three volume bits (10k, 22k, 47k)
//    Bong   the 32V signal, about 246 Hz
//    Bell   the line rate / 16, 984 Hz. Its level is the charge of a 1 uF
//           capacitor that a 1M resistor empties.
//
//  Each source goes through a resistor and a capacitor to the volume control
//  (50k). The voltages of these capacitors are worked out 189,000 times a
//  second. 4096 stands for 1 V.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The loudness of bell and bong against the notes follows the resistors in the schematics
// (figure 4-18); this differs from MAME, where they are louder.
module sound
(
	input             clk,       // 48.384 MHz
	input             reset,
	input             six_mhz,
	input       [5:0] h,
	input             v32,
	input             hsync,
	input       [7:0] note,
	input       [2:0] octave,
	input       [2:0] vol,
	input             bong,
	input             bell,
	input             attract,   // amplifier off
	output reg signed [15:0] audio
);

////////////////////   NOTE   ////////////////////

reg sel;
always_comb begin
	case (octave)
		0: sel = h[5];
		1: sel = h[4];
		2: sel = h[3];
		3: sel = h[2];
		4: sel = h[1];
		5: sel = h[0];
		6: sel = six_mhz;
		7: sel = 0;
	endcase
end

reg       sel_old = 0, square = 0;
reg [1:0] third = 0;
reg [7:0] count = 0;
always @(posedge clk) begin
	sel_old <= sel;
	if (sel && !sel_old) begin
		third <= (third == 2) ? 2'd0 : third + 1'd1;
		if (third == 2) begin
			count <= (&count) ? note : count + 1'd1;
			if (&count) square <= ~square;
		end
	end
end

////////////////////   BELL   ////////////////////

reg        hs_old = 0;
reg  [3:0] bell_cnt = 0;
reg [31:0] bell_v = 0;                     // 16 fraction bits
localparam [15:0] V_BELL = 16'd18022;      // 4.4 V
localparam [15:0] V_GATE = 16'd15565;      // 3.8 V

reg  [9:0] div = 0;                        // 256 clocks per step, 4 steps
wire [2:0] st = div[2:0];
wire       busy = (div[7:3] == 0);

always @(posedge clk) begin
	div <= div + 1'd1;
	hs_old <= hsync;
	if (bell) bell_cnt <= 0;
	else if (hs_old && !hsync) bell_cnt <= bell_cnt + 1'd1;

	if (bell) bell_v <= {V_BELL, 16'd0};
	else if (&div) bell_v <= bell_v - (bell_v >> 16) - (bell_v >> 18) - (bell_v >> 19);
	if (reset) bell_v <= 0;
end
wire bell_low = bell_cnt[3];               // transistor Q17 shorts the output

////////////////////   MIXER   ////////////////////

// Sources: 0 bell, 1 bong, 2 vol 2, 3 vol 1, 4 vol 0
// Share of a source in the output: (1/R) / (sum of all 1/R), 65536 = 1.
// Step of its capacitor: 5.29 us / (R C), 2^20 = 1.
function [15:0] share(input low, input [2:0] n);
	case (n)
		0: share = low ? 16'd16946 : 16'd3779;     // 10k, or 57k when high
		1: share = low ? 16'd16946 : 16'd21538;    // 10k
		2: share = low ? 16'd16946 : 16'd21538;    // 10k
		3: share = low ? 16'd7703  : 16'd9790;    // 22k
		default: share = low ? 16'd3606 : 16'd4583; // 47k
	endcase
endfunction
function [12:0] speed(input low, input [2:0] n);
	case (n)
		0: speed = low ? 13'd2522 : 13'd442;       // 0.22 uF
		1: speed = 13'd2522;                       // 0.22 uF
		2: speed = 13'd5548;                       // 0.1 uF
		3: speed = 13'd2522;                       // 0.1 uF
		default: speed = 13'd1180;                 // 0.1 uF
	endcase
endfunction

// Twice the value, limited to 16 bits
function signed [15:0] clip(input signed [17:0] n);
	if (n > 18'sd16383) clip = 16'sd32767;
	else if (n < -18'sd16384) clip = 16'sh8000;
	else clip = {n[14:0], 1'b0};
endfunction

reg         [8:0] high = 0;                // how long the note was high in this step
reg        [15:0] src[0:4];
reg signed [35:0] cap[0:4];                // 20 fraction bits
reg signed [17:0] node = 0;
reg signed [34:0] sum = 0;
reg               low_l = 0;
initial for (int i = 0; i < 5; i++) begin cap[i] = 0; src[i] = 0; end

wire [24:0] note_v = V_GATE * high;

wire signed [16:0] d_mix = $signed({1'b0, src[st]}) - $signed(cap[st][35:20]);
wire signed [34:0] p_mix = d_mix * $signed({1'b0, share(low_l, st)});
wire signed [17:0] d_cap = $signed({2'b0, src[st]}) - $signed({{2{cap[st][35]}}, cap[st][35:20]}) - node;
wire signed [31:0] p_cap = d_cap * $signed({1'b0, speed(low_l, st)});

always @(posedge clk) begin
	high <= (div[7:0] == 8'd255) ? 9'd0 : high + {8'd0, square};
	if (div[7:0] == 8'd255) begin
		src[0] <= bell_low ? 16'd0 : bell_v[31:16];
		src[1] <= (bong && v32) ? V_GATE : 16'd0;
		src[2] <= vol[2] ? note_v[23:8] : 16'd0;
		src[3] <= vol[1] ? note_v[23:8] : 16'd0;
		src[4] <= vol[0] ? note_v[23:8] : 16'd0;
		low_l  <= bell_low;
		sum    <= 0;
	end
	else if (busy && st < 5) sum <= sum + p_mix;
	else if (div[7:0] == 8'd8) node <= sum[33:16];
	else if (div[7:0] >= 8'd16 && div[7:0] < 8'd21) cap[st] <= cap[st] + 36'(p_cap);
	else if (div[7:0] == 8'd32) audio <= (attract | reset) ? 16'sd0 : clip(node + (node >>> 2));
end

endmodule
