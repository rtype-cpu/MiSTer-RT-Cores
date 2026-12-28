//============================================================================
//  4-way stick out of any stick: with two directions held, the newer one counts.
//  The board expects a 4-way stick. The program takes every pair of directions as "left".
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module stick4
(
	input            clk,
	input      [3:0] in,           // up, down, left, right
	output reg [3:0] out           // never more than one
);

reg  [3:0] old = 0;
wire [3:0] fresh = in & ~old;
wire [3:0] pick  = |fresh ? fresh : |(in & out) ? (in & out) : in;

initial out = 0;
always @(posedge clk) begin
	old <= in;
	out <= pick[3] ? 4'b1000 : pick[2] ? 4'b0100 : pick[1] ? 4'b0010 : {3'b000, pick[0]};
end

endmodule
