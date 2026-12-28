//============================================================================
//  Trivia ? Whiz: asks for a save while the machine stands still, and holds it until the file is read
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module saver
(
	input      clk, reset,
	input      start,
	input      standing,       // the program does not run
	input      upload,         // the battery RAM is being read
	output reg req = 0,
	output     hold
);

reg        want = 0, asked = 0;
reg [25:0] wait_n = 0;     // 1.7 s: nobody came for it
assign hold = want | upload;
always @(posedge clk) begin
	req    <= want & standing & ~asked;
	if (start) begin want <= 1; asked <= 0; wait_n <= 0; end
	else if (want & standing) begin
		asked  <= 1;
		wait_n <= wait_n + 1'd1;
		if (upload | (&wait_n)) want <= 0;
	end
	if (reset) begin want <= 0; asked <= 0; req <= 0; end
end

endmodule
