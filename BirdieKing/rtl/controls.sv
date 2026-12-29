//============================================================================
//  Two trackballs from mice, analog sticks and directions
//
//  The board counts each trackball axis in 8 bits that wrap around: right and
//  up count up. Everything that is connected adds to the same counters.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             frame,        // one pulse per picture
	input             stop,         // paused: a mouse moves nothing
	input             upright,      // one trackball for both players: all controls work for both

	input       [3:0] dir_0,        // up, down, left, right
	input       [3:0] dir_1,
	input      [15:0] stick_0,      // {y, x}, signed, down and right are positive
	input      [15:0] stick_1,
	input      [24:0] mouse,
	input       [1:0] speed,

	output      [7:0] x0,
	output      [7:0] y0,
	output      [7:0] x1,
	output      [7:0] y1
);

reg [5:0] gain;
always @(*) case (speed)
	2'd0: gain = 6'd16;             // normal
	2'd1: gain = 6'd24;             // fast
	2'd2: gain = 6'd32;             // faster
	2'd3: gain = 6'd8;              // slow
endcase

// mouse: half a count per step at normal speed
reg               tog, started = 0, mouse_en;
reg signed [15:0] mouse_x, mouse_y;
always @(posedge clk) begin
	started  <= 1;
	tog      <= mouse[24];
	mouse_en <= started & (tog != mouse[24]) & ~stop;
	mouse_x  <= ($signed({mouse[4], mouse[15:8]})  * $signed({1'b0, gain})) >>> 1;
	mouse_y  <= ($signed({mouse[5], mouse[23:16]}) * $signed({1'b0, gain})) >>> 1;
end

wire signed [15:0] ax, ay, bx, by;
stick_speed s0 (.clk(clk), .frame(frame), .gain(gain), .dir(dir_0), .stick(stick_0), .dx(ax), .dy(ay));
stick_speed s1 (.clk(clk), .frame(frame), .gain(gain), .dir(dir_1), .stick(stick_1), .dx(bx), .dy(by));

// positions in 1/16 counts
reg [11:0] px0, py0, px1, py1;
wire signed [15:0] mx = mouse_en ? mouse_x : 16'sd0;
wire signed [15:0] my = mouse_en ? mouse_y : 16'sd0;
wire signed [15:0] jx0 = frame ? ax + (upright ? bx : 16'sd0) : 16'sd0;
wire signed [15:0] jy0 = frame ? ay + (upright ? by : 16'sd0) : 16'sd0;
wire signed [15:0] jx1 = frame ? bx + (upright ? ax : 16'sd0) : 16'sd0;
wire signed [15:0] jy1 = frame ? by + (upright ? ay : 16'sd0) : 16'sd0;
initial {px0, py0, px1, py1} = 0;
always @(posedge clk) begin
	px0 <= 12'(px0 + mx + jx0);
	py0 <= 12'(py0 + my + jy0);
	px1 <= 12'(px1 + mx + jx1);
	py1 <= 12'(py1 + my + jy1);
end
assign {x0, y0, x1, y1} = {px0[11:4], py0[11:4], px1[11:4], py1[11:4]};

endmodule


// Movement in 1/16 counts per picture. A direction starts slowly, for aiming,
// and gets to 12 counts per picture after 20 pictures. The stick gives up to 12.
module stick_speed
(
	input                    clk,
	input                    frame,
	input              [5:0] gain,
	input              [3:0] dir,
	input             [15:0] stick,
	output reg signed [15:0] dx,
	output reg signed [15:0] dy
);

reg [4:0] ramp;                         // 1/2 counts
always @(posedge clk) if (frame) begin
	if (!dir) ramp <= 5'd4;
	else if (ramp < 5'd24) ramp <= ramp + 1'd1;
end
initial ramp = 4;

function automatic signed [7:0] axis(input plus, input minus, input [7:0] pos);
	reg signed [7:0] s;
	begin
		s = $signed(pos);
		if (plus ^ minus)                   axis = plus ? $signed({3'd0, ramp}) : -$signed({3'd0, ramp});
		else if (s > 8'sd15 || s < -8'sd15) axis = 8'((s * 16'sd49) >>> 8);      // 127 becomes 24
		else                                axis = 0;
	end
endfunction

wire signed [7:0] vx = axis(dir[0], dir[1], stick[7:0]);
wire signed [7:0] vy = axis(dir[2], dir[3], stick[15:8]);       // down is positive here
always @(posedge clk) begin
	dx <= (vx * $signed({1'b0, gain})) >>> 1;
	dy <= -((vy * $signed({1'b0, gain})) >>> 1);
end

endmodule


// A coin button. Each press gives one pulse of 2 pictures, then at least 2 pictures
// nothing: the programs read the slots once per picture and give the credit when the
// coin has gone. Up to 7 presses wait for their turn, also those during a pause.
module coin_button
(
	input      clk,
	input      reset,
	input      frame,                   // one pulse per picture, none during a pause
	input      button,
	output reg pulse
);

reg       old;
reg [2:0] count;
reg [1:0] step;
wire      press = button & ~old;
wire      take  = frame & (step == 0) & |count;
always @(posedge clk) begin
	old <= button;
	if (press & ~take & ~&count) count <= count + 1'd1;
	if (take & ~press) count <= count - 1'd1;
	if (take | (frame & |step)) step <= step + 1'd1;
	if (reset) {count, step} <= 0;
	pulse <= (step == 2'd1) | (step == 2'd2);
end

endmodule
