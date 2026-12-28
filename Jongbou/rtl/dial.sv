//============================================================================
//  One dial: a counter of 4 bits, turned by a spinner, a mouse, a paddle, an
//  analog stick or left and right on a pad.
//
//  The game looks at the counter 442 times a second and moves the bat by the
//  difference, one step a dot, but takes only 8 steps from 4 looks. Turns are
//  therefore handed over at no more than 800 steps a second, so that none is lost.
//  Stick and paddle are followed: their way from end to end is a little more
//  than that of the bat.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dial
(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,
	input             frame,          // one clock a picture

	input             left, right,
	input       [1:0] pad_speed,      // 4 / 6 / 8 / 3 steps a picture
	input signed [7:0] stick,
	input       [7:0] pot,            // 0-255
	input       [8:0] spin,           // [8] changes with each new value in [7:0]
	input      [24:0] mouse,
	input       [1:0] spin_sens,      // 1 / 2 / 4 / 0.5 steps a count
	input             reverse,        // spinner and mouse

	output reg  [3:0] count = 0
);

reg signed [13:0] todo = 0;         // steps still to hand over, 1/16

function signed [13:0] sens(input signed [8:0] d, input [1:0] s);
	case (s)
		0: sens = 14'(d) <<< 4;
		1: sens = 14'(d) <<< 5;
		2: sens = 14'(d) <<< 6;
		3: sens = 14'(d) <<< 3;
	endcase
endfunction

reg  signed [13:0] pad;
always @(*) case (pad_speed) 0: pad = 14'sd64; 1: pad = 14'sd96; 2: pad = 14'sd128; 3: pad = 14'sd48; endcase

wire  [7:0] st = {~stick[7], stick[6:0]};           // 0-255
reg   [7:0] st_l = 8'h80, pot_l = 0;                // where they were last followed to
wire signed [8:0] st_d = $signed({1'b0, st}) - $signed({1'b0, st_l});
wire signed [8:0] pt_d = $signed({1'b0, pot}) - $signed({1'b0, pot_l});
wire signed [8:0] sp_d = $signed({spin[7], spin[7:0]});
wire signed [8:0] ms_d = $signed({mouse[4], mouse[15:8]});
wire signed [13:0] sp_s = sens(sp_d, spin_sens), ms_s = sens(ms_d, spin_sens) >>> 1;

reg  sp_t = 0, ms_t = 0;
reg signed [13:0] add;
wire st_go = (st_d >= 3) || (st_d <= -3), pt_go = (pt_d >= 2) || (pt_d <= -2);
wire sp_go = (spin[8] != sp_t), ms_go = (mouse[24] != ms_t);
always @(*) begin
	add = 0;
	if (frame)      add = (right & ~left) ? pad : (left & ~right) ? -pad : 14'sd0;
	else if (sp_go) add = reverse ? -sp_s : sp_s;
	else if (ms_go) add = reverse ? -ms_s : ms_s;
	else if (st_go) add = 14'(st_d * 9'sd13);       // 207 steps from end to end
	else if (pt_go) add = 14'(pt_d * 9'sd13);
end

reg [15:0] div = 0;
wire       slot = (div == 16'd59999);
wire signed [13:0] give = (slot && ~pause) ? ((todo >= 16) ? 14'sd16 : (todo <= -16) ? -14'sd16 : 14'sd0) : 14'sd0;
wire signed [14:0] sum  = 15'(todo) + 15'(add) - 15'(give);
always @(posedge clk) begin
	div  <= slot ? 16'd0 : div + 1'd1;
	todo <= (sum > 15'sd4000) ? 14'sd4000 : (sum < -15'sd4000) ? -14'sd4000 : sum[13:0];
	if (give > 0) count <= count + 1'd1;
	if (give < 0) count <= count - 1'd1;
	if (~frame) begin
		if (sp_go) sp_t <= spin[8];
		else if (ms_go) ms_t <= mouse[24];
		else if (st_go) st_l <= st;
		else if (pt_go) pot_l <= pot;
	end
	if (reset | pause) begin
		todo <= 0; sp_t <= spin[8]; ms_t <= mouse[24];
		if (reset) begin st_l <= st; pot_l <= pot; end
	end
end

endmodule
