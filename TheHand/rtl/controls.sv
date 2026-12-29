// Puts the MiSTer controls and switches on the board's three input ports.
// All inputs are low when closed.
module controls
(
	input             clk,
	input      [12:0] joy_0, joy_1,    // right, left, down, up, rock, scissors, paper, start 1, start 2, coin, pause
	input       [7:0] sw_a,            // the switches of port 6002, bits 1 and 4-7
	input       [7:0] sw_b,            // bit 0: service mode on, bit 1: sound test on
	output reg  [7:0] p1, p2, dsw
);

// The program always reads player 2 from the second port. An upright cabinet
// has one set of controls, so there each stick drives both ports.
wire        upright = ~sw_a[1];
wire [12:0] both = joy_0 | joy_1;
wire [12:0] a = upright ? both : joy_0;
wire [12:0] b = upright ? both : joy_1;

// The board was made for 4-way sticks. If a stick gives two directions at
// once, the axis that was moved last counts.
reg  [3:0] ao, bo;
reg        av, bv;                     // 1: up or down was last
always @(posedge clk) begin
	ao <= a[3:0];
	bo <= b[3:0];
	if (|(a[3:2] & ~ao[3:2])) av <= 1; else if (|(a[1:0] & ~ao[1:0])) av <= 0;
	if (|(b[3:2] & ~bo[3:2])) bv <= 1; else if (|(b[1:0] & ~bo[1:0])) bv <= 0;
end
function [3:0] four(input [3:0] d, input v);
	four = (|d[3:2] & |d[1:0]) ? (v ? {d[3:2], 2'b00} : {2'b00, d[1:0]}) : d;
endfunction

function [6:0] port(input [12:0] j);   // rock, scissors, paper, up, down, right, left
	port = {j[4], j[5], j[6], j[3], j[2], j[0], j[1]};
endfunction
wire [6:0] pa = port({a[12:4], four(ao, av)}), pb = port({b[12:4], four(bo, bv)});

always @(posedge clk) begin
	p1  <= ~{pa[6:4], sw_b[0], pa[3:0]};
	p2  <= ~{pb[6:4], sw_b[1], pb[3:0]};
	dsw <= {sw_a[7:4], ~both[8], ~both[7], sw_a[1], ~both[9]};
end

endmodule
