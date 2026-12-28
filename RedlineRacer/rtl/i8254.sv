//
// Interval timer 8254 as the sound program uses it: three counters in mode 2 (rate generator),
// 16 bits written and read low byte first, counter latch command.
//
module i8254
(
	input             clk, reset, ce,   // ce: clock of the counters
	input             wr, rd,           // one clk
	input       [1:0] a,
	input       [7:0] d,
	output reg  [7:0] q,
	output      [2:0] rise              // one clk when an output goes high
);
wire [7:0] cq[3];
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : c
	reg [15:0] cnt = 0, cr = 0, ol = 0;
	reg        run = 0, fresh = 0, out = 0, out_o = 0, wh = 0, rh = 0, held = 0;
	wire       cw = wr & a == 3 & d[7:6] == i;
	assign cq[i]  = held ? (rh ? ol[15:8] : ol[7:0]) : (rh ? cnt[15:8] : cnt[7:0]);
	assign rise[i] = out & ~out_o;
	always @(posedge clk) begin
		out_o <= out;
		if (ce) begin
			if (fresh) begin cnt <= cr; fresh <= 0; run <= 1; end
			else if (run) begin
				if (cnt == 1) begin cnt <= cr; out <= 1; end
				else begin cnt <= cnt - 1'd1; if (cnt == 2) out <= 0; end
			end
		end
		if (rd & a == i) begin rh <= ~rh; if (rh) held <= 0; end
		if (cw) begin
			if (d[5:4] == 0) begin if (~held) begin ol <= cnt; held <= 1; end end
			else begin run <= 0; fresh <= 0; out <= 1; wh <= 0; rh <= 0; end
		end
		if (wr & a == i) begin
			wh <= ~wh;
			if (wh) begin cr[15:8] <= d; if (~run) fresh <= 1; end else cr[7:0] <= d;
		end
		if (reset) begin run <= 0; fresh <= 0; out <= 0; out_o <= 0; wh <= 0; rh <= 0; held <= 0; end
	end
end endgenerate
always @(*) q = a == 3 ? 8'hFF : cq[a];
endmodule
