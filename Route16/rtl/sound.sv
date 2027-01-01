//============================================================================
//  Sound of the TVX board: AY-3-8910, SN76477, speech DAC and their filters
//
//  Filters from the Stratovox schematics (LS-GAME 1 and 3). The volume of the
//  three parts against each other was set with knobs; here it is close to MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Speech and explosion go through the filters in the Stratovox schematics (LS-GAME 1 and 3);
// MAME does not model the one for the speech.
module sound #(parameter DIV = 8)
(
	input                    clk,        // 40 MHz
	input                    reset, pause,
	input              [3:0] la, lb, lc,
	input              [6:0] sn_ctl,
	input              [7:0] dac,
	output reg signed [15:0] audio
);

// 48 kHz
reg [12:0] acc = 0;
reg        tick = 0;
wire [12:0] acc_n = acc + 13'(48 / DIV);          // 6 / 5000 = 48000 / 40000000
always @(posedge clk) begin
	tick <= acc_n >= 13'd5000;
	acc  <= (acc_n >= 13'd5000) ? acc_n - 13'd5000 : acc_n;
end

// level of one channel of the AY-3-8910
function automatic [7:0] lev(input [3:0] x);
	case (x)
		0: lev = 0;   1: lev = 3;   2: lev = 5;   3: lev = 7;   4: lev = 11;  5: lev = 16;  6: lev = 22;  7: lev = 35;
		8: lev = 43;  9: lev = 67;  10: lev = 90; 11: lev = 115; 12: lev = 145; 13: lev = 175; 14: lev = 216; 15: lev = 255;
	endcase
endfunction

// average over one tick
reg  [9:0] ay_now;
reg [19:0] ay_sum = 0, ay_avg = 0;
always @(posedge clk) begin
	ay_now <= lev(la) + lev(lb) + lev(lc);
	ay_sum <= tick ? {10'd0, ay_now} : ay_sum + ay_now;
	if (tick) ay_avg <= ay_sum;
end
reg [31:0] ay_mul;
always @(posedge clk) ay_mul <= ay_avg * 13'(4010 * 8 / DIV);       // 13000 for one channel
wire signed [19:0] ay_s = $signed({4'd0, ay_mul[31:16]});

wire signed [15:0] sn_out;
sn76477 sn(.clk(clk), .reset(reset), .tick(tick & ~pause), .ctl(sn_ctl), .sound(sn_out));

// one RC low pass, k / 256 of the difference for each tick; 6 bits below the point
function automatic signed [25:0] rc(input signed [25:0] y, x, input [7:0] k);
	reg signed [35:0] p;
	begin p = (x - y) * $signed({1'b0, k}); rc = y + 26'(p >>> 8); end
endfunction

wire signed [25:0] sn_x  = sn_out * $signed(7'd50);                               // 50/64 of it
wire signed [25:0] dac_x = $signed({1'b0, dac ^ 8'h80}) * $signed(8'd102) * $signed(8'd64);

reg signed [25:0] sn_f = 0, sp_1 = 26'sd835584, sp_2 = 26'sd835584;
reg signed [28:0] slow = 29'sd6684672;                                                        // 9 bits below the point
reg signed [19:0] mix  = 0;
wire signed [19:0] ac  = mix - 20'(slow >>> 9);
always @(posedge clk) begin
	if (tick) begin
		sn_f <= rc(sn_f, sn_x, 8'd69);                       // 10K, 10K, 0.01uF: 2.4 kHz
		sp_1 <= rc(sp_1, dac_x, 8'd31);                      // LM3900 filter: 990 Hz and 6.6 kHz
		sp_2 <= rc(sp_2, sp_1, 8'd148);
		mix  <= ay_s + 20'(sn_f >>> 6) + 20'(sp_2 >>> 6);
		slow <= slow + ac;                                   // capacitors to the amplifier: 15 Hz
		audio <= (ac > 20'sd32767) ? 16'sd32767 : (ac < -20'sd32768) ? 16'sh8000 : 16'(ac);
	end
	if (reset) begin sn_f <= 0; sp_1 <= 26'sd835584; sp_2 <= 26'sd835584; end
end

endmodule
