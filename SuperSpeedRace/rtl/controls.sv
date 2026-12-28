//============================================================================
//  Super Speed Race: wheel, pedal and gear lever from a MiSTer controller
//
//  The wheel turns an encoder of 64 positions without an end stop, and the
//  program only looks at how far it turned. The pedal turns another encoder
//  over positions 2 (up) to 31. Both send a code in which one bit changes.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             tick,           // one clock a picture

	input      [31:0] joy,            // 0 right, 1 left, 2 down, 3 up, 4 gas, 5 shift, 6 low gear, 7 high gear
	input      [15:0] stick_l,        // Y, X signed
	input      [15:0] stick_r,
	input       [7:0] paddle,         // 0-255
	input       [8:0] spinner,        // [8] turns over, [7:0] signed
	input      [24:0] mouse,          // [24] turns over
	input             stick_direct,   // the stick is a wheel: its place is the place of the wheel
	input       [1:0] steer_speed,    // normal, slow, fast, very fast
	input             steer_rev,
	input             start_high,     // gear after a reset

	output      [5:0] wheel_code,
	output      [4:0] pedal_code,
	output            gear            // 0 low, 1 high
);

// ---------------------------------------------------------------- wheel, in 1/64 of a position

reg [11:0] wheel = 0;
reg        sp_t = 0, ms_t = 0;
reg  [7:0] pad_l = 0, st_l = 0;
reg  [5:0] hold = 0;

function signed [11:0] scale(input signed [11:0] d, input [1:0] s);
	case (s)
		2'd0: scale = d;
		2'd1: scale = d >>> 1;
		2'd2: scale = d + (d >>> 1);
		2'd3: scale = d <<< 1;
	endcase
endfunction

wire signed [7:0] sx  = stick_l[7:0];
wire        [7:0] mag = sx[7] ? 8'd0 - sx : sx;
wire              dead = (mag < 8'd12);
// stick to one side: up to 3 positions a picture, which is what the car can use
wire signed [11:0] st_rate = dead ? 12'sd0 : ({{4{sx[7]}}, sx} + {{5{sx[7]}}, sx[7:1]});
// pad: starts slowly, so that a tap moves the car a little
wire signed [11:0] pad_rate = 12'sd32 + {4'd0, hold, 2'b00};
wire signed [11:0] sp_d = {{4{spinner[7]}}, spinner[7:0]};
wire signed [11:0] ms_d = {{3{mouse[4]}}, mouse[4], mouse[15:8]};
wire signed [11:0] pd_d = {{4{1'b0}}, paddle} - {4'd0, pad_l};
wire signed [11:0] sd_d = {{4{sx[7]}}, sx} - {{4{st_l[7]}}, st_l};

reg signed [11:0] turn;
always @(*) begin
	turn = 0;
	if      (spinner[8] != sp_t)  turn = scale(sp_d <<< 5, steer_speed);     // two counts a position
	else if (mouse[24] != ms_t)   turn = scale(ms_d <<< 4, steer_speed);
	else if (tick) begin
		if      (joy[0] & ~joy[1]) turn = scale( pad_rate, steer_speed);
		else if (joy[1] & ~joy[0]) turn = scale(-pad_rate, steer_speed);
		else if (paddle != pad_l)  turn = scale(pd_d <<< 4, steer_speed);
		else if (stick_direct)     turn = scale(sd_d <<< 4, steer_speed);
		else                       turn = scale(st_rate, steer_speed);
	end
end

always @(posedge clk) begin
	if (spinner[8] != sp_t)     sp_t <= spinner[8];
	else if (mouse[24] != ms_t) ms_t <= mouse[24];
	else if (tick) begin
		pad_l <= paddle;
		st_l  <= stick_l[7:0];
		hold  <= !(joy[0] ^ joy[1]) ? 6'd0 : (hold > 6'd28) ? hold : hold + 6'd4;
	end
	wheel <= steer_rev ? wheel - turn : wheel + turn;
end

// ---------------------------------------------------------------- pedal, 0 to 29 in 1/16

// analog: either stick pushed up
wire [7:0] up_l = stick_l[15] ? 8'd0 - stick_l[15:8] : 8'd0;
wire [7:0] up_r = stick_r[15] ? 8'd0 - stick_r[15:8] : 8'd0;
wire [7:0] up   = (up_l > up_r) ? up_l : up_r;                 // 0-128
wire [7:0] up_d = (up < 8'd10) ? 8'd0 : up - 8'd10;            // 0-118
wire [9:0] target = (joy[4] | joy[3]) ? 10'd464 : ({up_d, 2'b00} > 10'd464) ? 10'd464 : {up_d, 2'b00};
reg  [9:0] pedal = 0;
always @(posedge clk) begin
	if (reset) pedal <= 0;
	else if (tick) begin
		// a foot needs a moment too: 10 pictures down, 7 up
		if      (pedal < target) pedal <= (target - pedal > 10'd46) ? pedal + 10'd46 : target;
		else if (pedal > target) pedal <= (pedal - target > 10'd66) ? pedal - 10'd66 : target;
	end
end

// ---------------------------------------------------------------- gear lever

reg high = 0, shift_old = 0;
always @(posedge clk) begin
	shift_old <= joy[5];
	if (joy[5] & ~shift_old) high <= ~high;
	if (joy[6]) high <= 0;
	if (joy[7]) high <= 1;
	if (reset) high <= start_high;
end
assign gear = high;

// ---------------------------------------------------------------- encoder discs

// position to code: a Gray code (each bit is this bit and the next one) read through inverting sensors
wire [5:0] wp = wheel[11:6];
wire [4:0] pp = pedal[8:4] + 5'd2;
assign wheel_code = ~(wp ^ {1'b0, wp[5:1]});
wire [5:0] p6 = {1'b0, pp};
wire [5:0] pg = ~(p6 ^ {1'b0, p6[5:1]});
assign pedal_code = pg[4:0];

endmodule
