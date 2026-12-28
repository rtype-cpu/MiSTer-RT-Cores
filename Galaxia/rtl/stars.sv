//============================================================================
//  Star field. A 17 bit shift register makes 480 half dots per line; a star
//  is where 9 of its bits have one value. The field moves half a dot per
//  screen. The pattern is the one MAME uses, no real board was measured.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module stars
(
	input            clk,
	input            reset,
	input            line_prep,    // one clk: get line y ready
	input      [8:0] y,
	input      [8:0] scroll,       // 0-479

	input      [7:0] x,
	output reg       star,         // one clk after x
	output reg [5:0] color
);

function [16:0] next(input [16:0] g);
	next = {g[15:0], ~g[16] ^ g[4]};
endfunction

// Where each line starts is noted once after reset.
reg  [16:0] start[0:511];
reg  [16:0] gen, start_q;
reg   [8:0] fill_y, half;
reg         filling;
always @(posedge clk) start_q <= start[y];
always @(posedge clk) if (filling && half == 0) start[fill_y] <= gen;

reg   [6:0] line[0:255];
reg         line_we;
reg   [7:0] line_a;
reg   [6:0] line_d, line_q;
always @(posedge clk) begin
	if (line_we) line[line_a] <= line_d;
	{star, color} <= line[x];
end

reg   [8:0] pos;
reg   [1:0] phase;                 // 0 idle, 1 clear, 2 draw
wire [16:0] g1 = next(gen);
always @(posedge clk) begin
	line_we <= 0;
	if (reset) begin
		filling <= 1; fill_y <= 0; half <= 0; gen <= 0; phase <= 0;
	end
	else if (filling) begin
		gen <= g1;
		half <= half + 9'd1;
		if (half == 9'd479) begin
			half <= 0;
			fill_y <= fill_y + 9'd1;
			if (fill_y == 9'd271) filling <= 0;
		end
	end
	else if (line_prep) begin phase <= 1; half <= 0; end
	else if (phase == 1) begin
		line_we <= 1; line_a <= half[7:0]; line_d <= 0;
		half <= half + 9'd1;
		if (half == 9'd239) begin phase <= 2; half <= 0; gen <= start_q; pos <= scroll; end
	end
	else if (phase == 2) begin
		gen <= g1;
		line_we <= (g1[16] == 0) && (&g1[7:1]);
		line_a  <= pos[8:1];
		line_d  <= {1'b1, g1[13:8]};
		pos <= (pos == 9'd479) ? 9'd0 : pos + 9'd1;
		half <= half + 9'd1;
		if (half == 9'd479) phase <= 0;
	end
end

endmodule
