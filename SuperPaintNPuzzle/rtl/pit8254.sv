//
// 8254 timer as this board uses it: three counters in mode 3 (square wave), low byte first, then high byte,
// gates always open. Reading a counter gives its present value.
//
module pit8254
(
	input            clk,
	input            ce,
	input            reset,
	input            tick,        // clock of the counters
	input            sel,         // one clock for each access
	input            we,
	input      [1:0] a,
	input      [7:0] din,
	output reg [7:0] dout,
	output     [2:0] out
);
wire [15:0] cnt[3];
reg   [2:0] rhi = 0;
always @* dout = a == 3 ? 8'hFF : rhi[a] ? cnt[a][15:8] : cnt[a][7:0];
always @(posedge clk) if (ce) begin
	if (sel & ~we & a != 3) rhi[a] <= ~rhi[a];
	if (sel & we & a == 3 & din[7:6] != 3) rhi[din[7:6]] <= 0;
	if (reset) rhi <= 0;
end
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : c
	pit_counter counter
	(
		.clk(clk), .ce(ce), .reset(reset), .tick(tick),
		.ctl(sel & we & a == 3 & din[7:6] == i), .wr(sel & we & a == i), .din(din),
		.cnt(cnt[i]), .out(out[i])
	);
end endgenerate
endmodule

module pit_counter
(
	input             clk,
	input             ce,
	input             reset,
	input             tick,
	input             ctl,
	input             wr,
	input       [7:0] din,
	output reg [15:0] cnt = 0,
	output reg        out = 1
);
reg [15:0] cr = 0;
reg  [7:0] lo = 0;
reg        hi = 0, fresh = 0, going = 0;   // next byte is the high one; the first count is waiting; counting
// Mode 3: down by two; an odd count spends one clock more in the high half.
always @(posedge clk) if (ce) begin
	if (tick) begin
		if (fresh) begin cnt <= {cr[15:1], 1'b0}; out <= 1; fresh <= 0; going <= 1; end
		else if (going) begin
			if (cnt == 2 && ~(out & cr[0])) begin out <= ~out; cnt <= {cr[15:1], 1'b0}; end
			else if (cnt == 0 && out && cr[0]) begin out <= 0; cnt <= {cr[15:1], 1'b0}; end
			else cnt <= cnt - 16'd2;
		end
	end
	if (wr) begin
		hi <= ~hi;
		if (hi) begin cr <= {din, lo}; if (~going) fresh <= 1; end
		else lo <= din;
	end
	if (ctl) begin hi <= 0; going <= 0; fresh <= 0; out <= 1; end
	if (reset) begin out <= 1; going <= 0; fresh <= 0; hi <= 0; cr <= 0; cnt <= 0; end
end
endmodule
