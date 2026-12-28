// Marker for play with a stick: the yellow letter turns red. The letters of player 1 are at
// x 8 to 15, 16 lines for each; those of player 2 are the same, turned by 180 degrees.
function field(input [7:0] x, y, input [3:0] n);
	field = (n != 4'd15) && (x[7:3] == 5'd1) && (y[7:4] == n);
endfunction
reg marked;
always @(posedge clk) marked <= pen == 4'hD && (field(px, py, mark1) || field(~px, 8'd223 - py, mark2));
