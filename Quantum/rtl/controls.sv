//============================================================================
//  Quantum: mouse or trackball, analog stick and pad to the board's inputs
//
//  The board counts the steps of the ball in two 4 bit counters. The game
//  reads them 246 times a second and takes a difference of 8 or more for a
//  movement the other way, so the steps are spread: at most 6 for each reading.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter FAST = 0)     // simulation: 1 is a quarter of the clocks
(
	input             clk,
	input      [31:0] joy1, joy2,       // right, left, down, up, start 1, start 2, coin, right coin, aux coin, self test, pause
	input      [15:0] ana1, ana2,       // y, x: -127..127
	input      [24:0] mouse,            // PS/2 packet, bit 24 changes with each
	input       [1:0] ball_speed,       // normal, slow, fast, fastest: 1/4, 1/8, 1/2, 1 step for a count of the mouse
	input       [1:0] pad_speed,        // normal, slow, fast, fastest
	input             test_sw,
	input             held,             // the game stands: the ball doesn't move, coins wait

	output reg  [3:0] track_h = 0, track_v = 0,
	output      [5:0] sys_n,
	output            pause
);

wire [31:0] any = joy1 | joy2;

wire [31:0] stick = any;                        // one ball on the board: both pads move it

//////////////////   buttons   //////////////////

reg test_on = 0, test_old = 0;
always @(posedge clk) begin
	test_old <= any[9];
	if (any[9] & ~test_old) test_on <= ~test_on;
end
assign pause = any[10];
// self test, left coin, right coin, start 2, start 1, aux coin
wire [2:0] coin;
assign sys_n = ~{test_on | test_sw, coin[0], coin[1], any[5], any[4], coin[2]};

reg [14:0] tick_cnt = 0;                        // 1477 Hz
wire       tick = &tick_cnt[12:0] && (FAST || &tick_cnt[14:13]) && !held;
always @(posedge clk) if (!held) tick_cnt <= tick_cnt + 1'd1;

// Each press of a coin button is one coin for the program: at least 43 ms on, at least 43 ms off.
// Presses that come faster, or during a pause, wait
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : slot
	reg       old = 0, on = 0;
	reg [3:0] waiting = 0;
	reg [5:0] cnt = 0;
	wire      press = any[6 + g] & ~old;
	wire      take  = tick && !on && cnt == 0 && waiting != 0;
	always @(posedge clk) begin
		old <= any[6 + g];
		if (press & ~take & ~&waiting) waiting <= waiting + 1'd1;
		if (take & ~press) waiting <= waiting - 1'd1;
		if (take) begin on <= 1; cnt <= 63; end
		else if (tick && cnt != 0) cnt <= cnt - 1'd1;
		else if (tick && on && (!any[6 + g] || waiting != 0)) begin on <= 0; cnt <= 63; end
	end
	assign coin[g] = on;
end endgenerate

//////////////////   movement   //////////////////

// analog sticks: a dead zone of 12
wire signed [7:0] ax = ana1[7:0]  != 0 ? ana1[7:0]  : ana2[7:0];
wire signed [7:0] ay = ana1[15:8] != 0 ? ana1[15:8] : ana2[15:8];
function signed [8:0] dead(input signed [7:0] v);
	dead = v > 12 ? v - 9'sd12 : v < -12 ? v + 9'sd12 : 9'sd0;
endfunction

// pad: starts slow for exact moves and reaches full speed after a quarter of a second
reg  [8:0] ramp = 0;
wire       dir  = |stick[3:0];
always @(posedge clk) if (tick) ramp <= !dir ? 9'd64 : (ramp < 256) ? ramp + 1'd1 : ramp;
wire [6:0] ps = ramp[8:2];                      // 16..64

function signed [9:0] scaled(input signed [9:0] v, input [1:0] sp);
	case (sp)
		0: scaled = v - (v >>> 2);              // pad: 280 steps a second; the screen is 183 x 283 steps
		1: scaled = v >>> 1;
		2: scaled = v;
		3: scaled = v <<< 1;
	endcase
endfunction
wire signed [9:0] pad_h = stick[0] ? $signed({3'b0, ps}) : stick[1] ? -$signed({3'b0, ps}) : 10'sd0;
wire signed [9:0] pad_v = stick[3] ? $signed({3'b0, ps}) : stick[2] ? -$signed({3'b0, ps}) : 10'sd0;
wire signed [8:0] dx = dead(ax);
wire signed [8:0] dy = dead(ay);
wire signed [9:0] ana_h = dx - (dx >>> 2);
wire signed [9:0] ana_v = (dy >>> 2) - dy;
wire signed [9:0] spd_h = scaled(dir ? pad_h : ana_h, pad_speed);
wire signed [9:0] spd_v = scaled(dir ? pad_v : ana_v, pad_speed);

// steps still to do, 8 bits after the point
reg  signed [17:0] todo_h = 0, todo_v = 0;
reg                m_old = 0, m_new = 0;
wire signed [17:0] mx = $signed({mouse[4], mouse[15:8], 9'd0});
wire signed [17:0] my = $signed({mouse[5], mouse[23:16], 9'd0});

function signed [17:0] mscaled(input signed [17:0] v, input [1:0] sp);
	mscaled = sp == 0 ? v >>> 3 : sp == 1 ? v >>> 4 : sp == 2 ? v >>> 2 : v >>> 1;
endfunction
function signed [17:0] sat(input signed [18:0] v);
	sat = v > 40000 ? 18'sd40000 : v < -40000 ? -18'sd40000 : v[17:0];
endfunction

always @(posedge clk) begin
	m_old <= mouse[24];
	if (m_old != mouse[24] && !held) m_new <= 1;
	if (tick) begin
		if (todo_h >= 256)       begin track_h <= track_h + 1'd1; todo_h <= sat(todo_h - 256 + spd_h); end
		else if (todo_h <= -256) begin track_h <= track_h - 1'd1; todo_h <= sat(todo_h + 256 + spd_h); end
		else todo_h <= sat(todo_h + spd_h);
		if (todo_v >= 256)       begin track_v <= track_v + 1'd1; todo_v <= sat(todo_v - 256 + spd_v); end
		else if (todo_v <= -256) begin track_v <= track_v - 1'd1; todo_v <= sat(todo_v + 256 + spd_v); end
		else todo_v <= sat(todo_v + spd_v);
	end
	else if (m_new) begin
		m_new  <= 0;
		todo_h <= sat(todo_h + mscaled(mx, ball_speed));
		todo_v <= sat(todo_v + mscaled(my, ball_speed));
	end
end

endmodule
