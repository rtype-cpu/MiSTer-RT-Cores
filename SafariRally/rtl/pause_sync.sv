//============================================================================
//  Lets a pause begin and end only at the start of the blank lines
//
//  The screen goes on during a pause. A pause of whole pictures keeps the
//  program in the same place against the screen, so the game goes on exactly as
//  without the pause, and the still picture is a finished one.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pause_sync
(
	input      clk,
	input      vblank,
	input      pause_in,
	output reg pause = 0
);

reg vblank_old = 0;
always @(posedge clk) begin
	vblank_old <= vblank;
	if (vblank & ~vblank_old) pause <= pause_in;
end

endmodule
