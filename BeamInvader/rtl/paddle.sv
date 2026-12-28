//============================================================================
//  One paddle knob, position 0 (left) to 255 (right), from a spinner, mouse,
//  real paddle, analog stick or pad. The control moved last sets the position.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module paddle
(
	input            clk,
	input            reset,
	input            frame,        // one clock a picture

	input            left,
	input            right,
	input      [2:0] game,         // the ship of CTA Invader moves half as fast, that of World Invader twice as fast
	input      [1:0] pad_speed,    // 1 / 0.5 / 1.5 / 2 times the speed of the ship

	input      [8:0] spinner,      // [8] toggles, [7:0] signed
	input     [24:0] mouse,        // [24] toggles, X = {[4],[15:8]}
	input      [1:0] spin_sens,    // 1 / 2 / 4 / 0.5 steps a count
	input            spin_rev,

	input      [7:0] stick,        // signed
	input      [7:0] pot,          // 0-255

	output reg [7:0] pos
);

localparam signed [15:0] TOP = 16'sd255 * 16'sd16;

reg signed [15:0] p;              // 1/16 steps
reg               spin_t, mouse_t;
reg         [7:0] stick_l, pot_l;

function [7:0] gap(input [7:0] a, input [7:0] b);
	gap = (a > b) ? a - b : b - a;
endfunction

wire [7:0] stick_u = {~stick[7], stick[6:0]};     // 0-255, middle 128
wire signed [15:0] sp_d = spinner[7:0] == 0 ? 16'sd0 : {{8{spinner[7]}}, spinner[7:0]};
wire signed [15:0] ms_d = {{7{mouse[4]}}, mouse[4], mouse[15:8]};

function signed [15:0] sens(input signed [15:0] d, input [1:0] s);
	case(s)
		0: sens = d <<< 4;
		1: sens = d <<< 5;
		2: sens = d <<< 6;
		3: sens = d <<< 3;
	endcase
endfunction

wire signed [15:0] sp_m = sens(sp_d, spin_sens);
wire signed [15:0] ms_m = sens(ms_d, spin_sens) >>> 1;
wire        [15:0] stick_p = stick_u * 9'd256;    // 1/256 steps
wire        [15:0] pot_p   = pot     * 9'd256;

reg signed [15:0] step;
always @(*) case(pad_speed)
	0: step = 16'sd43;      // 2.7 steps, 2 pixels
	1: step = 16'sd22;
	2: step = 16'sd64;
	3: step = 16'sd86;
endcase

wire signed [15:0] step_g = (game == 3'd2) ? step >>> 1 : (game == 3'd4) ? step <<< 1 : step;

reg signed [15:0] n;
always @(*) begin
	n = p;
	if(spinner[8] != spin_t)       n = spin_rev ? p - sp_m : p + sp_m;
	else if(mouse[24] != mouse_t)  n = spin_rev ? p - ms_m : p + ms_m;
	else if(gap(stick_u, stick_l) >= 3) n = {4'd0, stick_p[15:4]};
	else if(gap(pot, pot_l) >= 2)       n = {4'd0, pot_p[15:4]};
	else if(frame & (left ^ right)) n = right ? p + step_g : p - step_g;
end

always @(posedge clk) begin
	if(reset) begin
		p       <= TOP / 2;
		pos     <= 8'd128;
		spin_t  <= spinner[8];
		mouse_t <= mouse[24];
		stick_l <= stick_u;
		pot_l   <= pot;
	end
	else begin
		if(spinner[8] != spin_t)      spin_t  <= spinner[8];
		else if(mouse[24] != mouse_t) mouse_t <= mouse[24];
		else if(gap(stick_u, stick_l) >= 3) stick_l <= stick_u;
		else if(gap(pot, pot_l) >= 2)       pot_l   <= pot;

		p <= (n < 0) ? 16'sd0 : (n > TOP) ? TOP : n;
		if(frame) pos <= p[11:4];
	end
end

endmodule
