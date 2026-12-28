//============================================================================
//  INVENTED sounds. Nobody has described the real ones; the program only gives
//  the number of a sound (1-7) on three wires. Off by default in the menu.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module blockch_snd
(
	input             clk,         // 36 MHz
	input             reset,
	input             pause,
	input       [2:0] num,
	output reg signed [15:0] out
);

// number: 1 side wall, 2 brick, 3 start, 4 obstacle, 5 ceiling and new bricks, 6 paddle, 7 serve and lost ball
reg [15:0] half;                   // half period in clocks / 2
reg  [7:0] len;                    // 1/256 s
always @(*) case(num)
	1: {half, len} = {16'd18000, 8'd8};     // 500 Hz
	2: {half, len} = {16'd9000,  8'd10};    // 1000 Hz
	3: {half, len} = {16'd12000, 8'd60};    // 750 Hz
	4: {half, len} = {16'd6000,  8'd12};    // 1500 Hz
	5: {half, len} = {16'd7500,  8'd24};    // 1200 Hz
	6: {half, len} = {16'd15000, 8'd12};    // 600 Hz
	7: {half, len} = {16'd36000, 8'd70};    // 250 Hz
	default: {half, len} = 24'd0;
endcase

reg  [2:0] num_d;
reg [15:0] h_r, cnt;
reg  [7:0] left;
reg [17:0] tick;
reg        div, sq;
always @(posedge clk) begin
	num_d <= num;
	if(~pause) begin
		div  <= ~div;
		tick <= (tick == 140624) ? 18'd0 : tick + 1'd1;
		if(tick == 0 && left != 0) left <= left - 1'd1;
		if(div) begin
			cnt <= cnt + 1'd1;
			if(cnt >= h_r) begin cnt <= 1; sq <= ~sq; end
		end
	end
	if(num_d == 0 && num != 0) begin
		h_r  <= half;
		left <= len;
		cnt  <= 1;
		sq   <= 0;
	end
	if(reset) left <= 0;
	out <= (left == 0 || pause) ? 16'sd0 : sq ? 16'sd5000 : -16'sd5000;
end
initial {left, cnt, h_r, tick, div, sq, num_d} = 0;

endmodule
