// Turns one press of the coin button into a coin of four pictures. The program
// takes 2 to 6 pictures as a coin and rejects a switch that is held for longer.
// SPDX-License-Identifier: GPL-3.0-or-later
module coin_pulse
(
	input      clk, reset,
	input      button,
	input      vblank,              // the program reads the switch when this rises
	input      pause,
	output reg coin
);

reg       old = 0, want = 0, vbl_old = 0, held = 0;
reg [2:0] n = 0;                    // 1-4 coin, 5-6 gap
initial coin = 0;

always @(posedge clk) begin
	old     <= button;
	vbl_old <= vblank;
	if (~vbl_old & vblank) held <= pause;      // this picture does not count
	if (vbl_old & ~vblank & ~held) begin
		if (n == 0) begin
			if (want) begin n <= 1; coin <= 1; want <= 0; end
		end
		else begin
			n <= (n == 6) ? 3'd0 : n + 1'd1;
			if (n == 4) coin <= 0;
		end
	end
	if (button & ~old & ~pause) want <= 1;
	if (reset) begin n <= 0; coin <= 0; want <= 0; end
end

endmodule