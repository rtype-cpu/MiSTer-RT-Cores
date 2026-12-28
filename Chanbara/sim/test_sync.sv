// Moves the picture 1,000 times at random moments. Every sync pulse has to stay whole.
//   build: verilator --binary --timing -Wno-fatal test_sync.sv ../rtl/video_timing.sv --top-module test_sync
module test_sync;
logic clk = 0; always #1 clk = ~clk;
logic [2:0] div = 0; always @(posedge clk) div <= div + 1'd1;
wire ce = &div;
wire [8:0] h, v;
logic [3:0] ha = 0, va = 0; wire hs, vs, hb, vb;
video_timing dut(.clk(clk), .ce_pix(ce), .h_adj(ha), .v_adj(va), .h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
int dot = 0, hr = -1, vr = -1, hn = 0, vn = 0, bad_h = 0, bad_v = 0, gap_h = 0, gap_v = 0, moves = 0, wait_n = 1000;
bit h0 = 0, v0 = 0;
always @(posedge clk) begin
	if (ce) begin
		dot++; h0 <= hs; v0 <= vs;
		if (hs & ~h0) begin if (hr >= 0 && (dot - hr < 384 - 32 || dot - hr > 384 + 32)) gap_h++; hr = dot; hn++; end
		if (~hs & h0 && dot - hr != 32) bad_h++;
		if (vs & ~v0) begin if (vr >= 0 && (dot - vr < 384 * 256 || dot - vr > 384 * 288)) gap_v++; vr = dot; vn++; end
		if (~vs & v0 && dot - vr != 4 * 384) bad_v++;
	end
	wait_n--;
	if (wait_n == 0) begin ha <= $urandom; va <= $urandom; moves++; wait_n = $urandom_range(1, 2 * 8 * 384 * 272); end
	if (moves == 1000) begin
		$display("%0d moves, %0d line pulses: %0d not whole, %0d at a wrong distance; %0d picture pulses: %0d not whole, %0d at a wrong distance", moves, hn, bad_h, gap_h, vn, bad_v, gap_v);
		$finish;
	end
end
endmodule
