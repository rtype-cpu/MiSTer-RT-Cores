//============================================================================
//  The dial: an up/down counter of 8 bits (two 74LS169 on the board), turned
//  by a spinner, a mouse, an analog stick or left and right on a pad.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dial
(
	input             clk,
	input             frame,          // one clock a picture
	input             left, right,
	input             fast,           // held: twice the speed
	input       [1:0] pad_speed,      // 5 (as in MAME) / 7 / 10 / 3 steps a picture
	input signed [7:0] stick0, stick1,
	input       [8:0] spin0, spin1,   // [8] changes with each new value in [7:0]
	input      [24:0] mouse,
	input       [1:0] spin_sens,      // 1 / 2 / 4 / 0.5 steps a count
	input             reverse,        // spinner and mouse
	output      [7:0] count
);

reg signed [11:0] pos = 0;          // 1/16 steps
assign count = pos[11:4];

function signed [11:0] sens(input signed [8:0] d, input [1:0] s);
	case (s)
		0: sens = 12'(d <<< 4);
		1: sens = 12'(d <<< 5);
		2: sens = 12'(d <<< 6);
		3: sens = 12'(d <<< 3);
	endcase
endfunction

// The further the stick, the faster it turns; 12 of 128 in the middle do nothing
function signed [11:0] rate(input signed [7:0] s, input [7:0] top);
	reg signed [15:0] p;
	begin
		p = (s > 12 || s < -12) ? s * $signed({1'b0, top}) : 16'sd0;
		rate = p >>> 7;
	end
endfunction

reg  [7:0] top;                     // steps a picture x 16
always @(*) case (pad_speed) 0: top = 8'd80; 1: top = 8'd112; 2: top = 8'd160; 3: top = 8'd48; endcase
wire signed [11:0] pad = fast ? {3'd0, top, 1'b0} : {4'd0, top};

reg  t0 = 0, t1 = 0, tm = 0;
wire signed [8:0] s0 = $signed(spin0[7:0]), s1 = $signed(spin1[7:0]), sm = $signed({mouse[4], mouse[15:8]});
reg signed [11:0] add;
always @(*) begin
	add = 0;
	if (frame)                  add = (right & ~left ? pad : left & ~right ? -pad : 12'sd0) + rate(stick0, top) + rate(stick1, top);
	else if (spin0[8] != t0)    add = reverse ? -sens(s0, spin_sens) : sens(s0, spin_sens);
	else if (spin1[8] != t1)    add = reverse ? -sens(s1, spin_sens) : sens(s1, spin_sens);
	else if (mouse[24] != tm)   add = reverse ? -(sens(sm, spin_sens) >>> 1) : sens(sm, spin_sens) >>> 1;
end
always @(posedge clk) begin
	if (!frame) begin
		if (spin0[8] != t0) t0 <= spin0[8];
		else if (spin1[8] != t1) t1 <= spin1[8];
		else if (mouse[24] != tm) tm <= mouse[24];
	end
	pos <= pos - add;               // the counter goes down when the dial is turned right
end
endmodule
