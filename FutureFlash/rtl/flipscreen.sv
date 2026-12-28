// Flip Screen (added, the board has no switch for it): keeps the last whole
// picture and shows it turned by 180 degrees. Off, the picture passes straight through.
module flipscreen
(
	input            clk,
	input            ce_pix,
	input            flip,

	input      [7:0] rgb_in,
	input      [8:0] px,
	input      [7:0] py,
	input            hb_in, vb_in, hs_in, vs_in,

	output reg [7:0] rgb,
	output reg       hb, vb, hs, vs
);

reg        bank;
reg        vb_d;
wire [7:0] q;
wire [7:0] ry = 8'd223 - py;

dpram #(17) buffer
(
	.clk(clk),
	.a_addr({bank, py, px[7:0]}), .a_din(rgb_in), .a_we(ce_pix & ~hb_in & ~vb_in), .a_q(),
	.b_addr({~bank, ry, ~px[7:0]}), .b_q(q)
);

always @(posedge clk) if (ce_pix) begin
	vb_d <= vb_in;
	if (vb_in & ~vb_d) bank <= ~bank;
	rgb <= (hb_in | vb_in) ? 8'd0 : flip ? q : rgb_in;
	{hb, vb, hs, vs} <= {hb_in, vb_in, hs_in, vs_in};
end

endmodule
