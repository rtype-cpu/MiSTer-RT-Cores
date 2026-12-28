//============================================================================
//  The dial of one player, turned by a spinner, a mouse, a paddle, an analog
//  stick or left and right on a pad.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dial
(
	input             clk,
	input             frame,          // one clock a picture
	input             left, right,
	input             fast,           // held: twice the speed
	input       [1:0] pad_speed,      // 4 / 6 / 8 / 2 steps a picture
	input signed [7:0] stick,
	input       [7:0] paddle,
	input       [8:0] spin,           // [8] changes with each new value in [7:0]
	input      [24:0] mouse,
	input       [1:0] spin_speed,     // 1 / 2 / 4 / 0.5 steps a count
	input             reverse,        // spinner, mouse and paddle
	output      [7:0] count
);

reg signed [11:0] pos = 0;          // 1/16 steps
assign count = pos[11:4];

function signed [11:0] scale(input signed [8:0] d, input [1:0] s);
	case (s)
		0: scale = 12'(d <<< 4);
		1: scale = 12'(d <<< 5);
		2: scale = 12'(d <<< 6);
		3: scale = 12'(d <<< 3);
	endcase
endfunction

reg  [7:0] top;                     // steps a picture x 16
always @(*) case (pad_speed) 0: top = 8'd64; 1: top = 8'd96; 2: top = 8'd128; 3: top = 8'd32; endcase
wire signed [11:0] pad = fast ? {3'd0, top, 1'b0} : {4'd0, top};

// The further the stick, the faster it turns; 12 of 128 in the middle do nothing
wire signed [16:0] prod = (stick > 12 || stick < -12) ? stick * $signed({1'b0, top}) : 17'sd0;
wire signed [11:0] rate = 12'(prod >>> 7);

reg        t0 = 0, tm = 0;
reg  [7:0] pdl = 0;
wire signed [11:0] ds = scale($signed({spin[7], spin[7:0]}), spin_speed);
wire signed [11:0] dm = scale($signed({mouse[4], mouse[15:8]}), spin_speed) >>> 1;
wire signed [11:0] dp = scale($signed({1'b0, paddle}) - $signed({1'b0, pdl}), 2'd0);
reg signed [11:0] add;
always @(posedge clk) begin
	add <= 0;
	if (frame) add <= (right & ~left ? pad : left & ~right ? -pad : 12'sd0) + rate;
	else if (spin[8] != t0)   begin t0 <= spin[8];   add <= reverse ? -ds : ds; end
	else if (mouse[24] != tm) begin tm <= mouse[24]; add <= reverse ? -dm : dm; end
	else if (paddle != pdl)   begin pdl <= paddle;   add <= reverse ? -dp : dp; end
	pos <= pos + add;
end
endmodule
