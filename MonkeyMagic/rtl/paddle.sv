//============================================================================
//  One paddle knob, position LO (left) to HI (right), from a spinner, mouse,
//  real paddle, analog stick or pad. The control moved last sets the position.
//  LO and HI are the values at which the program stops the racket; turning further
//  would only wind up slack.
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
	input      [1:0] pad_speed,    // 4 / 2 / 6 / 8 steps a picture

	input      [8:0] spinner,      // [8] toggles, [7:0] signed
	input     [24:0] mouse,        // [24] toggles, X = {[4],[15:8]}
	input      [1:0] spin_sens,    // 1 / 2 / 4 / 0.5 steps a count
	input            spin_rev,

	input      [7:0] stick,        // signed
	input      [7:0] pot,          // 0-255

	output reg [7:0] pos
);

localparam [7:0] LO = 8'h10, HI = 8'hE0;
localparam [7:0] SPAN = HI - LO + 1'd1;
localparam signed [15:0] BOT = LO * 16'sd16;
localparam signed [15:0] TOP = HI * 16'sd16;
localparam signed [15:0] MID = (BOT + TOP) / 2;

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
wire        [15:0] stick_p = stick_u * SPAN;    // 1/256 steps
wire        [15:0] pot_p   = pot     * SPAN;

reg signed [15:0] step;
always @(*) case(pad_speed)
	0: step = 16'sd64;
	1: step = 16'sd32;
	2: step = 16'sd96;
	3: step = 16'sd128;
endcase

reg signed [15:0] n;
always @(*) begin
	n = p;
	if(spinner[8] != spin_t)       n = spin_rev ? p - sp_m : p + sp_m;
	else if(mouse[24] != mouse_t)  n = spin_rev ? p - ms_m : p + ms_m;
	else if(gap(stick_u, stick_l) >= 3) n = BOT + $signed({4'd0, stick_p[15:4]});
	else if(gap(pot, pot_l) >= 2)       n = BOT + $signed({4'd0, pot_p[15:4]});
	else if(frame & (left ^ right)) n = right ? p + step : p - step;
end

always @(posedge clk) begin
	if(reset) begin
		p       <= MID;
		pos     <= MID[11:4];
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

		p <= (n < BOT) ? BOT : (n > TOP) ? TOP : n;
		if(frame) pos <= p[11:4];
	end
end

endmodule
