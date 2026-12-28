// Coins, counted at the moment they are pressed and handed to the board one by one. The board only looks at the start of a press.
// A coin pressed during a pause, or while the program is busy with the one before, waits here (up to 15).
module fi_coin
(
	input  logic clk,
	input  logic rst,
	input  logic ce,          // one dot of the board, stands still during a pause
	input  logic coin,
	input  logic busy,        // the board's coin flip-flop is still set, or held clear by the program
	output logic out
);
logic        old, take;
logic  [3:0] waiting;
logic [18:0] t;               // 23 ms pressed, 23 ms released
assign take = ce && t == 0 && waiting != 0 && !busy;
assign out  = t[18];
always_ff @(posedge clk) begin
	old <= coin;
	if (coin && !old && !take && waiting != 15) waiting <= waiting + 4'd1;
	else if (take && !(coin && !old)) waiting <= waiting - 4'd1;
	if (take) t <= '1;
	else if (ce && t != 0) t <= t - 19'd1;
	if (rst) begin old <= 1; waiting <= 0; t <= 0; end
end
endmodule
