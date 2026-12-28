//============================================================================
//  Lets every coin count, also one that comes while the board stands still
//
//  Each press is remembered and handed to the board as soon as it runs. A
//  coin that comes while the board runs is passed on as it is, but for at least
//  4 screens. The games miss coins that follow each other too fast, so coins
//  that had to wait are 13 screens long and 26 screens apart.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module coin_queue
(
	input      clk,
	input      reset,
	input      screen,       // once per screen while the board runs
	input      run,
	input      coin,
	output reg out = 0
);

reg       old = 0, late = 0;
reg [5:0] waiting = 0;
reg [4:0] since = 5'd31;      // screens since the last change of out
wire      add  = coin & ~old;
wire      take = ~out & run & (waiting != 0) & (since >= (late ? 5'd27 : 5'd5));
wire      drop =  out & run & (~coin | (waiting != 0)) & (since >= (late ? 5'd14 : 5'd5));

always @(posedge clk) begin
	old <= coin;
	if (add && !take && ~&waiting) waiting <= waiting + 1'd1;
	if (take && !add)              waiting <= waiting - 1'd1;

	if (add && (!run || out || waiting != 0))                late <= 1;
	else if (!out && waiting == 0 && !add && since >= 5'd27) late <= 0;

	if (screen && ~&since) since <= since + 1'd1;
	if (take || drop) begin
		out   <= take;
		since <= 0;
	end

	if (reset) begin
		out     <= 0;
		waiting <= 0;
		late    <= 0;
		since   <= 5'd31;
	end
end

endmodule
