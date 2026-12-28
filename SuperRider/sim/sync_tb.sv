// Changes H and V Position at random moments (some far apart, some in quick bursts) and measures every sync
// pulse: a whole one is 30 dots or 4 lines long, and there is one in every line and picture.
module sync_tb;
reg clk = 0; always #1 clk = ~clk;
wire ce = 1;
reg [3:0] ha = 0, va = 0; wire [8:0] h, v; wire hb, vb, hs, vs;
video_timing t(.clk(clk), .ce_pix(ce), .mame_rate(1'b0), .h_adj(ha), .v_adj(va), .h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
integer n = 0, bad_h = 0, bad_v = 0, gap_h = 0, gap_v = 0, hc = 0, vc = 0, hg = 0, vg = 0, ph = 0, pv = 0, seen = 0, wait_n, changes = 1000;
reg hs0 = 0, vs0 = 0;
always @(posedge clk) if (ce && !$isunknown(hs) && !$isunknown(vs)) begin
	hs0 <= hs; vs0 <= vs; hg = hg + 1; vg = vg + 1;
	if (hs) hc = hc + 1; if (vs) vc = vc + 1;
	if (!hs && hs0) begin ph = ph + 1; if (seen > 2 && hc != 30) bad_h = bad_h + 1; hc = 0; end
	if (!vs && vs0) begin pv = pv + 1; seen = seen + 1; if (seen > 2 && (vc < 4 * 384 - 64 || vc > 4 * 384 + 64)) bad_v = bad_v + 1; vc = 0; end
	if (hs && !hs0) begin if (seen > 2 && (hg < 384 - 32 || hg > 384 + 32)) gap_h = gap_h + 1; hg = 0; end
	if (vs && !vs0) begin if (seen > 2 && (vg < 384 * 248 || vg > 384 * 280)) gap_v = gap_v + 1; vg = 0; end
end
initial begin
	wait (seen == 3);
	repeat (changes) begin
		wait_n = $urandom_range(0, 9) == 0 ? $urandom_range(1, 200) : $urandom_range(1, 384 * 264 * 2);
		repeat (wait_n) @(posedge clk);
		if ($urandom_range(0, 1)) ha <= $urandom; if ($urandom_range(0, 1)) va <= $urandom; n = n + 1;
	end
	repeat (384 * 264 * 3) @(posedge clk);
	$display("%0d changes; hsync pulses %0d, not 30 dots %0d, missing or double %0d; vsync pulses %0d, not 4 lines %0d, missing or double %0d", n, ph, bad_h, gap_h, pv, bad_v, gap_v);
	$finish;
end
endmodule
