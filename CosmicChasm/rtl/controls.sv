//============================================================================
//  Cosmic Chasm: shaft encoder from a MiSTer spinner, mouse, stick or pad
//
//  The encoder drives an 8 bit up/down counter without an end stop. One turn
//  of the ship is 256 counts, counting up turns it clockwise. The board has
//  one set of controls; both controllers work, as the players take turns.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             pause,          // the game stands still: so do the coin pulses and the dial

	input       [1:0] right, left,    // pads 1 and 2
	input      [15:0] stick_1, stick_2, // Y, X signed
	input       [7:0] paddle_1, paddle_2,
	input       [8:0] spinner_1, spinner_2, // [8] turns over, [7:0] signed
	input      [24:0] mouse,          // [24] turns over
	input       [1:0] speed,          // normal, slow, fast, very fast
	input             reverse,

	output      [7:0] dial,

	input       [2:0] coin_in,
	output reg  [2:0] coin            // one pulse a press: the program counts 3 to 39 samples of 5 ms and can lose a press that ends just after a multiple of 0.2 s
);
// Counted in the time of the game, so a pause changes nothing: 17.5 ms, one raster picture
localparam [19:0] TICK = 20'd560520;
reg [19:0] cnt = 0;
wire tick = cnt == TICK - 1'd1 & ~pause;
always @(posedge clk) if (~pause) cnt <= tick ? 20'd0 : cnt + 1'd1;

// 6 ticks closed (88 to 105 ms), then 2 open (35 ms, the program needs 20). Presses that come meanwhile wait, up to three
reg [2:0] coin_old = 0;
reg [3:0] left_n[0:2];
reg [1:0] more[0:2];
initial begin coin = 0; for (int i = 0; i < 3; i++) begin left_n[i] = 0; more[i] = 0; end end
always @(posedge clk) begin
	coin_old <= coin_in;
	for (int i = 0; i < 3; i++) begin
		if (left_n[i] == 0 & more[i] != 0) begin
			coin[i] <= 1; left_n[i] <= 4'd8;
			if (~(coin_in[i] & ~coin_old[i])) more[i] <= more[i] - 1'd1;
		end
		else begin
			if (coin_in[i] & ~coin_old[i] & more[i] != 2'd3) more[i] <= more[i] + 1'd1;
			if (tick & left_n[i] != 0) begin left_n[i] <= left_n[i] - 1'd1; if (left_n[i] == 4'd3) coin[i] <= 0; end
		end
	end
end

function signed [12:0] scale(input signed [12:0] d, input [1:0] s);
	case (s)
		2'd0: scale = d;
		2'd1: scale = d >>> 1;
		2'd2: scale = d + (d >>> 1);
		2'd3: scale = d <<< 1;
	endcase
endfunction

// stick to one side: up to 5 counts a picture, a turn in 0.9 s; the middle is dead
function signed [12:0] tilt(input signed [7:0] x);
	reg [7:0] m;
	reg [6:0] r;
	begin
		m = x[7] ? 8'd0 - x : x;
		r = m < 8'd12 ? 7'd0 : 7'((m - 8'd12) >> 1) + 7'((m - 8'd12) >> 3) + 7'd4;
		tilt = x[7] ? -$signed({6'd0, r}) : $signed({6'd0, r});
	end
endfunction

// all in 1/16 of a count, one source a clock. What is turned during a pause does not count
reg signed [12:0] turn = 0;
reg [11:0] pos = 0;
reg  [1:0] sp_t = 0;
reg        ms_t = 0;
reg  [7:0] pd_1 = 0, pd_2 = 0;
reg  [2:0] job = 0;
reg  [5:0] hold = 0;                  // a pad starts slowly, for aiming: 1 count, after 0.3 s 4.5
wire       r = |right, l = |left;
wire signed [12:0] pad = $signed({7'd0, hold}) + 13'sd16;
wire signed [7:0] d1 = paddle_1 - pd_1, d2 = paddle_2 - pd_2;
wire signed [7:0] s1 = spinner_1[7:0], s2 = spinner_2[7:0], m1 = mouse[15:8];

reg        due = 0;                   // a tick waits for its jobs
reg        play = 0;                  // these jobs belong to a tick; during a pause they only follow the paddles
reg        ok = 0;                    // turn counts

always @(posedge clk) begin
	turn <= 0;
	ok   <= ~pause;
	if (tick) due <= 1;
	if (spinner_1[8] != sp_t[0])      begin sp_t[0] <= spinner_1[8]; turn <= {s1[7], s1, 4'd0}; end
	else if (spinner_2[8] != sp_t[1]) begin sp_t[1] <= spinner_2[8]; turn <= {s2[7], s2, 4'd0}; end
	else if (mouse[24] != ms_t)       begin ms_t <= mouse[24]; turn <= {{2{m1[7]}}, m1, 3'd0}; end
	else if (job != 0) begin
		job <= job - 1'd1;
		ok  <= play;
		case (job)
			5: if (play) begin if (r & ~l) turn <= pad; if (l & ~r) turn <= -pad; hold <= !(r ^ l) ? 6'd0 : hold > 6'd52 ? hold : hold + 6'd4; end
			4: turn <= tilt(stick_1[7:0]);
			3: turn <= tilt(stick_2[7:0]);
			2: begin pd_1 <= paddle_1; turn <= {d1[7], d1, 4'd0}; end
			1: begin pd_2 <= paddle_2; turn <= {d2[7], d2, 4'd0}; end
			default: ;
		endcase
	end
	else if (due)   begin job <= 3'd5; play <= 1; due <= tick; end
	else if (pause) begin job <= 3'd5; play <= 0; end
	if (ok) pos <= reverse ? pos - 12'(scale(turn, speed)) : pos + 12'(scale(turn, speed));
end
assign dial = pos[11:4];
endmodule
