// Marker for play with a stick: the number of the chosen card and the field around it turn to the opposite colours.
// The numbers of player 1 are in the second column of the picture memory, card n at line n x 24; those of player 2 are
// the same, turned by 180 degrees. Both programs have them at the same place. Other pages, such as the table of points,
// have no numbers there and get no marker: the writes of the program tell which of the numbers are on the screen.
reg [15:0] near = 0, far = 0;
integer n;
always @(posedge clk) begin
	if (mwr & sel_vram & ~ma[10])
		for (n = 1; n < 9; n = n + 1) begin
			if (ma[9:0] == 10'(n * 96 + 1))    near[n] <= mdo == 8'(8'h30 + n);
			if (ma[9:0] == 10'(1022 - n * 96)) far[n]  <= mdo == 8'(8'h30 + n);
		end
	if (reset) {near, far} <= 0;
end
function field(input [7:0] x, y, input [3:0] n);
	reg [7:0] first;
	begin
		first = {1'b0, n[3:0], 3'd0} * 2'd3 - 8'd4;
		field = (n != 0) && (x[7:3] == 5'd1) && (y >= first) && (y < first + 8'd16);
	end
endfunction
reg marked = 0;
always @(posedge clk) marked <= (near[mark1] & field(px, py, mark1)) | (far[mark2] & field(~px, ~py, mark2));
