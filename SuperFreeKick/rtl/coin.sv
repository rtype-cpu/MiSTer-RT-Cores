//============================================================================
//  A coin button gives one coin for each press, however short or long, also
//  when it is pressed during a pause or while the game does not look
//  (it draws a new picture for up to six pictures with the interrupt off).
//  The game gets 12 pictures pressed and at least 8 pictures released.
//
//  turn: once a picture, run: the game goes on. Inputs and outputs are low when pressed.
//============================================================================

module coin
(
	input      clk, reset,
	input      turn, run,
	input      din,
	output reg dout
);
reg [1:0] s;
reg [3:0] left;
reg [4:0] t;
wire press = s == 2'b10;
wire take  = turn && run && t == 0 && left != 0;
always @(posedge clk) begin
	s <= {s[0], din};
	if (press && !take && !(&left)) left <= left + 1'd1;
	if (take && !press) left <= left - 1'd1;
	if (turn && run) begin
		if (take) begin t <= 5'd19; dout <= 0; end
		else begin
			if (t != 0) t <= t - 1'd1;
			if (t == 8) dout <= 1;
		end
	end
	if (reset) begin s <= 2'b11; left <= 0; t <= 0; dout <= 1; end
end
endmodule
