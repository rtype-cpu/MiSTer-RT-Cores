//============================================================================
//  Imola Grand Prix: wheel, pedal and gear lever from the MiSTer inputs
//
//  The wheel turns a disc with two sensors. The board makes a turning pattern
//  of four bits out of it (3, 6, C, 9 to the left) and interrupts the first
//  processor at each step. The pedal has two switches with four places in a
//  Gray code: 1 released, 0, 2, 3 all the way down. The gear lever has two.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
#(parameter MS = 48000)            // clocks in a millisecond
(
	input             clk,            // 48 MHz
	input             reset,
	input             on,             // 0 while the game stands still: nothing here moves then
	input             tick,           // one clock a picture, only with on
	input             coin1_in, coin2_in,
	output reg        coin1 = 0, coin2 = 0,

	input       [7:0] joy,            // 0 right, 1 left, 2 down, 3 up, 4 gas, 5 shift, 6 low gear, 7 high gear
	input      [15:0] stick_l,        // Y, X signed
	input      [15:0] stick_r,
	input       [7:0] paddle,         // 0-255
	input       [8:0] spinner,        // [8] turns over, [7:0] signed
	input      [24:0] mouse,          // [24] turns over
	input             stick_direct,   // the stick is a wheel: its place is the place of the wheel
	input       [1:0] steer_speed,    // normal, slow, fast, very fast
	input             steer_rev,

	output reg  [3:0] steer_code = 4'h3,
	output            steer_nmi,
	output reg  [1:0] pedal_code = 2'b01,
	output            gear            // 0 low, 1 high
);

// ---------------------------------------------------------------- wheel: turn still to do, in 1/64 of a step

reg        sp_t = 0, ms_t = 0;
reg  [7:0] pad_l = 8'h80, st_l = 0;
reg  [5:0] hold = 0;

function signed [15:0] scale(input signed [15:0] d, input [1:0] s);
	case (s)
		2'd0: scale = d;
		2'd1: scale = d >>> 1;
		2'd2: scale = d + (d >>> 1);
		2'd3: scale = d <<< 1;
	endcase
endfunction

wire signed  [7:0] sx  = stick_l[7:0];
wire         [7:0] mag = sx[7] ? 8'd0 - sx : sx;
wire               dead = (mag < 8'd12);
// the stick held to one side, up to 2.5 steps a picture
wire signed [15:0] st_rate = dead ? 16'sd0 : ({{8{sx[7]}}, sx} + {{10{sx[7]}}, sx[7:2]});
// pad: starts slowly, so that a tap moves the car a little
wire signed [15:0] pad_rate = 16'sd44 + {8'd0, hold, 2'b00};
wire signed [15:0] sp_d = {{8{spinner[7]}}, spinner[7:0]};
wire signed [15:0] ms_d = {{7{mouse[4]}}, mouse[4], mouse[15:8]};
wire signed [15:0] pd_d = {8'd0, paddle} - {8'd0, pad_l};
wire signed [15:0] sd_d = {{8{sx[7]}}, sx} - {{8{st_l[7]}}, st_l};

reg signed [15:0] turn;
reg               rated;            // a speed, not a distance: little is left over when it ends
always @(*) begin
	turn = 0; rated = 0;
	if      (!on) turn = 0;
	else if (spinner[8] != sp_t)  turn = scale(sp_d <<< 5, steer_speed);     // two counts a step
	else if (mouse[24] != ms_t)   turn = scale(ms_d <<< 4, steer_speed);
	else if (tick) begin
		if      (joy[0] & ~joy[1]) begin turn = scale( pad_rate, steer_speed); rated = 1; end
		else if (joy[1] & ~joy[0]) begin turn = scale(-pad_rate, steer_speed); rated = 1; end
		else if (paddle != pad_l)  turn = scale((pd_d <<< 5) + (pd_d <<< 3), steer_speed);
		else if (stick_direct)     turn = scale((sd_d <<< 5) + (sd_d <<< 3), steer_speed);
		else                       begin turn = scale(st_rate, steer_speed); rated = 1; end
	end
end

// 1 ms between two steps: closer ones could disturb the transfer of data between the processors
reg         [15:0] ms_cnt = 0;
wire               ms = on && (ms_cnt == MS[15:0] - 16'd1);
reg signed  [15:0] todo = 0;
wire               go_r = ms && (todo >=  16'sd64);
wire               go_l = ms && (todo <= -16'sd64);
wire signed [15:0] turn_r = steer_rev ? -turn : turn;
wire signed [15:0] todo_n = todo + turn_r - (go_r ? 16'sd64 : go_l ? -16'sd64 : 16'sd0);
wire signed [15:0] most   = (rated && turn != 0) ? 16'sd383 : 16'sd8191;
reg          [6:0] nmi_cnt = 0;
assign             steer_nmi = (nmi_cnt != 0);

always @(posedge clk) begin
	if (spinner[8] != sp_t)     sp_t <= spinner[8];
	else if (mouse[24] != ms_t) ms_t <= mouse[24];
	else if (tick) begin
		pad_l <= paddle;
		st_l  <= stick_l[7:0];
		hold  <= !(joy[0] ^ joy[1]) ? 6'd0 : (hold > 6'd23) ? hold : hold + 6'd2;
	end
	if (on) ms_cnt <= ms ? 16'd0 : ms_cnt + 1'd1;
	if (on) todo <= (todo_n > most) ? most : (todo_n < -most) ? -most : todo_n;
	if (on && nmi_cnt != 0) nmi_cnt <= nmi_cnt - 1'd1;
	if (go_l) steer_code <= {steer_code[2:0], steer_code[3]};
	if (go_r) steer_code <= {steer_code[0], steer_code[3:1]};
	if (go_l | go_r) nmi_cnt <= 7'd127;
	if (reset) begin todo <= 0; nmi_cnt <= 0; end
end

// ---------------------------------------------------------------- pedal

// analog: either stick pushed up
wire [7:0] up_l = stick_l[15] ? 8'd0 - stick_l[15:8] : 8'd0;
wire [7:0] up_r = stick_r[15] ? 8'd0 - stick_r[15:8] : 8'd0;
wire [7:0] up   = (up_l > up_r) ? up_l : up_r;                 // 0-128
wire [1:0] want = (joy[4] | joy[3] | up >= 8'd88) ? 2'd3 : (up >= 8'd56) ? 2'd2 : (up >= 8'd24) ? 2'd1 : 2'd0;
reg  [1:0] place = 0;
always @(posedge clk) begin
	if (reset) place <= 0;
	else if (tick) begin
		if      (place < want) place <= place + 1'd1;
		else if (place > want) place <= place - 1'd1;
	end
	case (place)
		2'd0: pedal_code <= 2'b01;
		2'd1: pedal_code <= 2'b00;
		2'd2: pedal_code <= 2'b10;
		2'd3: pedal_code <= 2'b11;
	endcase
end

// ---------------------------------------------------------------- gear lever

reg high = 1, shift_old = 0;
always @(posedge clk) begin
	if (on) begin
		shift_old <= joy[5];
		if (joy[5] & ~shift_old) high <= ~high;
		if (joy[6]) high <= 0;
		if (joy[7]) high <= 1;
	end
	if (reset) high <= 1;
end
assign gear = high;

// ---------------------------------------------------------------- coins

// The program looks at the switches once a picture, now and then less often. A short press lasts 8 pictures (0.13 s),
// and a press that ends or happens in a pause is not lost
reg        c1_old = 0, c2_old = 0;
reg  [3:0] c1_cnt = 0, c2_cnt = 0;
always @(posedge clk) begin
	c1_old <= coin1_in;
	c2_old <= coin2_in;
	if (tick) begin
		coin1 <= coin1_in | (c1_cnt != 0);
		coin2 <= coin2_in | (c2_cnt != 0);
		if (c1_cnt != 0) c1_cnt <= c1_cnt - 1'd1;
		if (c2_cnt != 0) c2_cnt <= c2_cnt - 1'd1;
	end
	if (coin1_in & ~c1_old) c1_cnt <= 4'd8;
	if (coin2_in & ~c2_old) c2_cnt <= 4'd8;
	if (reset) {coin1, coin2, c1_cnt, c2_cnt} <= 0;
end

endmodule
