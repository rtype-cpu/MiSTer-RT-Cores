//============================================================================
//  Swinging Singles: three pictures between the board and the monitor
//
//  The board draws 64.49 pictures a second, the monitor shows 61.04. While one
//  picture is drawn and one is shown, the third is the newest complete one. The
//  monitor changes to it between two of its own pictures, so a picture is always
//  shown whole. At most one of about 19 is not shown.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ssingles_frames
(
	input            clk,
	input            ce_pix,

	input            g_hblank, g_vblank,   // the board, together with its dot
	input      [4:0] g_pen,

	input      [8:0] h,                    // the monitor's counters
	input      [7:0] v,
	input            turn,                 // added: the whole picture by 180 degrees
	output reg [4:0] pen = 0               // together with the monitor's blanking
);

localparam [17:0] SIZE = 18'd64512;                        // 288 x 224
function [17:0] base(input [1:0] n);
	base = n == 2'd0 ? 18'd0 : n == 2'd1 ? SIZE : SIZE + SIZE;
endfunction

reg   [4:0] mem [0:193535];
reg   [4:0] q = 0;
reg  [17:0] wa = 0, ra = 0;
wire        we = ce_pix & ~g_hblank & ~g_vblank;
always @(posedge clk) if (we) mem[wa] <= g_pen;
always @(posedge clk) q <= mem[ra];

reg   [1:0] wb = 0, newest = 1, rb = 1;                    // drawn, newest complete, shown
reg         vb_old = 1, turned = 0;
wire        done = ce_pix & g_vblank & ~vb_old;
wire        pick = ce_pix & h == 9'd0 & v == 8'd226;
wire  [1:0] newest_n = done ? wb : newest;
wire  [1:0] rb_n     = pick ? newest_n : rb;
always @(posedge clk) begin
	if (ce_pix) vb_old <= g_vblank;
	newest <= newest_n;
	rb     <= rb_n;
	if (done) wb <= (newest_n != 2'd0 && rb_n != 2'd0) ? 2'd0 : (newest_n != 2'd1 && rb_n != 2'd1) ? 2'd1 : 2'd2;
	if (pick) turned <= turn;

	if (ce_pix) begin
		if (g_vblank)       wa <= base(wb);
		else if (~g_hblank) wa <= wa + 1'd1;

		if (v >= 8'd224) ra <= base(rb) + (turned ? SIZE - 1'd1 : 18'd0);
		else if (h < 9'd288) ra <= turned ? ra - 1'd1 : ra + 1'd1;
		pen <= q;
	end
end

endmodule
