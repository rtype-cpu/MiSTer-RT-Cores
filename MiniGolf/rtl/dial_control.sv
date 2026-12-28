//============================================================================
//  Dial from a stick, a spinner or a mouse, plunger from an analog stick
//
//  One step of the dial turns the aim by 1/64 of a circle. It is 64 counts of
//  "pos" (two light barriers, four states). Digital stick: a short push gives one
//  step, holding it repeats, slow at first. Analog stick: speed follows the way.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dial_control #(parameter MS = 48384)   // clocks per millisecond
(
	input              clk,
	input              reset,
	input              pause,

	input              left,
	input              right,
	input signed [7:0] ana_x,
	input              spin_strobe,
	input signed [7:0] spin,        // counts since the last one
	input        [1:0] spin_div,    // counts per step: 1, 2, 4, 8
	input              reverse,
	input              dial_rd,     // the program reads the light barriers
	output reg   [7:0] pos,

	input              ana_on,      // plunger with the analog stick
	input signed [7:0] ana_y,       // down is positive
	output reg         fire,
	output reg  [21:0] hold
);

reg [15:0] div = 0;
wire ms = (div == MS - 1) && !pause;
always @(posedge clk) if (!pause) div <= ms ? 16'd0 : div + 1'd1;

wire signed [1:0] dir = (left ^ right) ? (right ? 2'sd1 : -2'sd1) : 2'sd0;
wire [7:0] ax = ana_x[7] ? -ana_x : ana_x;
wire       a_use = (ax > 8'd24);

// Quarter steps still to be made. The program looks at the first light barrier in
// a loop and then at the second; while it draws or works on an interrupt it is away
// for some milliseconds. So a quarter follows when it has read the dial 4 times.
// If it doesn't, the dial is not in use (the ball rolls) and the rest is dropped.
reg signed [11:0] todo = 0;
reg  [2:0] part = 0;                 // rest of the spinner counts
reg signed [1:0] dir_old = 0;
reg  [8:0] wait_ms = 0;
reg  [5:0] reps = 0;
reg [15:0] acc = 0;
reg  [2:0] reads = 0;
reg  [4:0] age = 0;
wire signed [10:0] sp_sum = $signed({{3{spin[7]}}, spin}) + $signed({8'd0, part});

reg signed [11:0] add;
always_comb begin
	add = 0;
	if (ms) begin
		if (dir != 0) begin if (dir != dir_old || wait_ms == 0) add = dir[1] ? -12'sd4 : 12'sd4; end
		else if (a_use && acc[15:0] >= 16'd6000) add = ana_x[7] ? -12'sd4 : 12'sd4;
	end
	else if (spin_strobe && !pause) case (spin_div)
		0: add = 12'($signed(spin)) <<< 2;
		1: add = 12'(sp_sum >>> 1) <<< 2;
		2: add = 12'(sp_sum >>> 2) <<< 2;
		3: add = 12'(sp_sum >>> 3) <<< 2;
	endcase
end

wire signed [11:0] todo_n = todo + add;
wire late = (age == 5'd31);
wire step = ms && todo != 0 && ((reads[2] && age != 0) || late);
always @(posedge clk) begin
	if (step) begin reads <= 0; age <= 0; end
	else begin
		if (dial_rd && !reads[2]) reads <= reads + 1'd1;
		if (ms && !late) age <= age + 1'd1;
	end
	if (ms) begin
		dir_old <= dir;
		if (dir == 0) begin reps <= 0; wait_ms <= 0; end
		else if (dir != dir_old) begin reps <= 0; wait_ms <= 9'd250; end
		else if (wait_ms == 0) begin wait_ms <= (reps < 6) ? 9'd90 : (reps < 16) ? 9'd50 : 9'd25; if (~&reps) reps <= reps + 1'd1; end
		else wait_ms <= wait_ms - 1'd1;
		// full way: 127 a millisecond, a step of 6000 = 47 ms
		if (!a_use) acc <= 16'd6000; else acc <= (acc >= 16'd6000 && dir == 0) ? 16'd0 : acc + {8'd0, ax};
	end
	if (spin_strobe && !pause) case (spin_div)
		0: part <= 0;
		1: part <= {2'd0, sp_sum[0]};
		2: part <= {1'd0, sp_sum[1:0]};
		3: part <= sp_sum[2:0];
	endcase
	// a fast spin is cut off at two turns
	todo <= ((todo_n > 12'sd512) ? 12'sd512 : (todo_n < -12'sd512) ? -12'sd512 : todo_n) - (step ? (todo[11] ? -12'sd1 : 12'sd1) : 12'sd0);
	if (step && late && !reads[2]) todo <= 0;
	if (step) pos <= (todo[11] ^ reverse) ? pos - 8'd16 : pos + 8'd16;
	if (reset) begin todo <= 0; part <= 0; pos <= 0; reps <= 0; end
end

// Analog plunger: pull the stick down and let it go. The strongest pull of the
// last 64 ms counts, as the stick needs some time to come back.
wire [6:0] y = (ana_on && !ana_y[7]) ? ana_y[6:0] : 7'd0;
// Time on the button that gives the same strength. The program counts in a loop of
// 13 cycles, 1792 less the count is the strength; this makes it follow the stick
// evenly, up to 92 % of the possible.
reg [21:0] same[0:127];
integer k;
initial for (k = 0; k < 128; k = k + 1) same[k] = 263785846 / (1792 - 13 * k);

reg  [6:0] peak[4];
reg  [3:0] t16 = 0;
reg        pulled = 0;
wire [6:0] p01 = (peak[0] > peak[1]) ? peak[0] : peak[1];
wire [6:0] p23 = (peak[2] > peak[3]) ? peak[2] : peak[3];
wire [6:0] pm  = (p01 > p23) ? p01 : p23;
always @(posedge clk) begin
	fire <= 0;
	if (ms) begin
		t16 <= t16 + 1'd1;
		if (t16 == 0) begin peak[0] <= y; peak[1] <= peak[0]; peak[2] <= peak[1]; peak[3] <= peak[2]; end
		else if (y > peak[0]) peak[0] <= y;
		if (y > 7'd40) pulled <= 1;
		else if (y < 7'd16 && pulled) begin
			pulled <= 0; fire <= 1;
			hold <= same[pm];
		end
	end
	if (reset | ~ana_on) pulled <= 0;
end

endmodule
