//
// Shorter picture, not on the board: for monitors that hide the ends of a line.
// The 248 dots of a line are kept and put out during the next line, in 15/16 or 7/8 of their time and in the
// middle of the place where they were. The length of a line and everything the game sees stay as they are. The
// picture sync comes one line later as well, so the picture does not move the other way.
// All outputs change together with ce_out.
//
module shorter
(
	input             clk,
	input       [1:0] mode,         // 0 off, 1 15/16, 2 or 3 7/8
	input             ce_in,        // every 8 clocks, with the new dot
	input      [11:0] rgb_in,
	input             hb_in, vb_in, hs_in, vs_in,
	output reg        ce_out = 0,
	output reg [11:0] rgb = 0,
	output reg        hb = 1, vb = 1, hs = 0, vs = 0
);
reg  [1:0] m = 0;
reg        bank = 0, hb_d = 1, vb_l = 1, vs_l = 0, hs_d = 0;
reg  [7:0] wx = 0, x = 0;
reg        shown = 0, cur7 = 0;
reg  [2:0] n = 0;
wire [11:0] q;
dpram #(9, 12) line (.clk(clk), .a_addr({bank, wx}), .a_din(rgb_in), .a_we(ce_in & ~hb_in), .a_q(), .b_addr({~bank, x}), .b_din(12'd0), .b_we(1'b0), .b_q(q));

// 7/8: every dot has 7 clocks, 217 dots' time together. 15/16: 128 dots of 7 and 120 of 8 clocks, 232 dots' time.
wire len7  = m[1] | x[0] | (x[5:0] == 6'd32);
wire start = ce_in & ~hb_in & (m != 0) & (wx == (m[1] ? 8'd15 : 8'd8));
wire last  = shown & (n == (cur7 ? 3'd6 : 3'd7));
wire done  = last & (x == 8'd248);
wire dot   = start | (last & ~done);
wire tick  = shown ? last : ce_in;
wire hs_up = ce_in & hs_in & ~hs_d;

always @(posedge clk) begin
	if (ce_in) begin
		hb_d <= hb_in; hs_d <= hs_in;
		if (~hb_in) wx <= wx + 1'd1;
		else if (~hb_d) begin wx <= 0; bank <= ~bank; vb_l <= vb_in; end
	end
	if (hs_up) begin
		vs_l <= vs_in;
		if (vb_in & vb_l & ~vs_in & ~vs_l) m <= mode;      // only in the blanking and beside the picture sync
	end

	n <= last ? 3'd0 : n + 1'd1;
	if (start) begin shown <= 1; n <= 0; end
	if (dot) begin x <= x + 1'd1; cur7 <= len7; end
	if (done | ~(shown | start)) begin shown <= 0; x <= 0; end

	ce_out <= tick;
	if (tick) begin
		rgb <= m == 0 ? rgb_in : dot ? q : 12'd0;
		hb  <= m == 0 ? hb_in  : ~dot;
		vb  <= m == 0 ? vb_in  : vb_l;
		hs  <= hs_in;
		if (m == 0) vs <= vs_in; else if (hs_up) vs <= vs_l;
	end
end
endmodule
