//============================================================================
//  Monkey Magic, sound board TZF-SOU
//
//  A GUESS, not the circuit: no schematic is known. The board has an SN76477
//  and discrete parts. The numbers below were measured on recordings of the
//  eight sounds: pitch, sweep, on/off rhythm, length and fading. The recordings
//  fit one circuit: a square wave, a slow oscillator that sweeps it or switches
//  it on and off, one fading curve in three lengths, and a coupling capacitor.
//
//  Port 81: bits 2-0 pick the sound (inverted), bit 7 going low starts it.
//    0  498 Hz               4  1437 Hz on and off, 83 ms
//    1  192 Hz               5  warbling, 83 ms
//    2  short chirp          6  falling, repeated every 107 ms
//    3  1989 Hz on/off 107 ms   7  one long fall
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module sound
(
	input             clk,
	input             reset,
	input             pause,
	input             pix,          // 6.144 MHz
	input       [7:0] cmd,
	output reg [15:0] audio
);

//////////////////////////// time: 768 kHz for the output, 48 kHz for all changes

reg [6:0] div;
always @(posedge clk) if(pix) div <= div + 1'd1;
wire ce_out = pix & div[2:0] == 7;
wire ce_48k = pix & div == 127;

//////////////////////////// start

reg [2:0] sel;
reg       run, old;
wire      start = old & ~cmd[7];

reg [23:0] env_t;                  // place on the fading curve
reg  [8:0] att;                    // 10 ms rise
reg [12:0] slow;                   // slow oscillator, 48 kHz steps
reg        down;
reg [27:0] half;                   // half a period in dots, 16.12

reg [23:0] env_step;
reg [12:0] slow_len, slow_on;
reg [27:0] half0;
always @(*) begin
	env_step = 24'd1314;           // 0.266 s
	slow_len = 13'd8191;
	slow_on  = 13'd8191;
	half0    = {16'd6162, 12'd0};
	case(sel)
		0: ;
		1: half0 = {16'd15983, 12'd0};
		2: begin half0 = {16'd4814, 12'd0}; env_step = 0; end
		3: begin half0 = {16'd1544, 12'h800}; env_step = 24'd1013; slow_len = 13'd5145; slow_on = 13'd2688; end
		4: begin half0 = {16'd2138, 12'd0};   env_step = 24'd1013; slow_len = 13'd3997; slow_on = 13'd2093; end
		5: begin half0 = {16'd2967, 12'd0};   env_step = 24'd411;  slow_len = 13'd1979; end
		6: begin half0 = {16'd2150, 12'd0};   env_step = 24'd411;  slow_len = 13'd5135; slow_on = 13'd2616; end
		7: begin half0 = {16'd1700, 12'd0};   env_step = 24'd411; end
	endcase
end

wire [15:0] togo  = 16'd28659 - half[27:12];
wire [21:0] creep = togo * 6'd47;                // sound 7: towards 28659 with 1.86 s
wire        slow_end = slow == slow_len;

reg fresh;
always @(posedge clk) begin
	old   <= cmd[7];
	fresh <= 0;
	if(ce_48k & run & ~pause) begin
		env_t <= env_t + env_step;
		if(&env_t[23:12]) run <= 0;
		if(att != 480) att <= att + 1'd1;
		if(slow_end) begin
			slow <= 0;
			down <= ~down;
		end
		else slow <= slow + 1'd1;
		case(sel)
			2: begin
				half <= slow < 888 ? half + 28'd1757 : half - 28'd2122;
				if(slow == 2822) run <= 0;
			end
			5: half <= down ? half - 28'd33260 : half + 28'd33260;
			6: half <= slow_end ? half0 : half + 28'd21504;
			7: half <= half + creep[21:10];
			default: ;
		endcase
	end
	if(fresh) half <= half0;
	if(start) begin
		sel   <= ~cmd[2:0];
		run   <= 1;
		fresh <= 1;
		env_t <= 0;
		att   <= 0;
		slow  <= 0;
		down  <= 0;
	end
	if(reset) begin
		run <= 0;
		old <= 1;
	end
end

//////////////////////////// square wave

reg [15:0] cnt;
reg        sq;
always @(posedge clk) begin
	if(pix & ~pause) begin
		cnt <= cnt + 1'd1;
		if(cnt >= half[27:12]) begin
			cnt <= 1;
			sq  <= ~sq;
		end
	end
	if(start) begin
		cnt <= 1;
		sq  <= 0;
	end
end

//////////////////////////// fading curve, 16 straight pieces

reg [7:0] c0, c1;
function [7:0] curve(input [4:0] i);
	case(i)
		0, 1, 2, 3: curve = 8'd255;
		4:  curve = 8'd250;
		5:  curve = 8'd236;
		6:  curve = 8'd223;
		7:  curve = 8'd212;
		8:  curve = 8'd200;
		9:  curve = 8'd186;
		10: curve = 8'd172;
		11: curve = 8'd158;
		12: curve = 8'd143;
		13: curve = 8'd119;
		14: curve = 8'd95;
		15: curve = 8'd66;
		default: curve = 8'd0;
	endcase
endfunction

reg [15:0] fade;
reg [24:0] level;
always @(posedge clk) if(ce_out) begin
	c0    <= curve({1'b0, env_t[23:20]});
	c1    <= curve({1'b0, env_t[23:20]} + 1'd1);
	fade  <= {c0, 8'd0} - (c0 - c1) * env_t[19:12];
	level <= fade * att;           // 480 * 65280 at the top
end

//////////////////////////// output through the coupling capacitor, 1.33 ms

localparam signed [27:0] ZERO = 0;
wire        [14:0] amp = level[24:10] - level[24:12];            // 22950 at the top
wire signed [27:0] x   = (run & sq & slow <= slow_on) ? -$signed({3'b000, amp, 10'd0}) : ZERO;

reg signed [27:0] y, x1;
reg signed [21:0] sum;
wire signed [27:0] y_next = y + (x - x1) - (y >>> 10);
always @(posedge clk) begin
	if(ce_out & ~pause) begin
		x1  <= x;
		y   <= y_next;
		sum <= ce_48k ? 22'sd0 : sum + (y_next >>> 10);
		if(ce_48k) audio <= sum >>> 4;
	end
	if(pause) audio <= 0;
	if(reset) begin
		y   <= 0;
		x1  <= 0;
		sum <= 0;
		audio <= 0;
	end
end

endmodule
