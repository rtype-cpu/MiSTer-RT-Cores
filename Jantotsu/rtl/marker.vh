// Marker for play with a stick: the yellow field of a letter turns red. The row
// of player 1 is 7 dots high at x 16, 14 lines for each letter from line 16;
// that of player 2 is the same, turned by 180 degrees.
function field(input [7:0] x, y, input [3:0] n);
	reg [7:0] first;
	begin
		first = 8'd16 + {n, 4'd0} - {n, 1'b0};
		field = (n != 4'd15) && (x[7:3] == 5'd2) && (y >= first) && (y < first + 8'd14);
	end
endfunction
reg marked;
always @(posedge clk) marked <= field(px, py, mark1) | field(~px, ~py, mark2);
wire [3:0] mdot = (marked && dot == 4'd7) ? 4'd1 : dot;
