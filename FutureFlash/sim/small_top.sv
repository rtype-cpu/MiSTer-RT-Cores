// flip screen buffer and player controls, tested on their own
module small_top(
	input clk, ce, flip, input [7:0] rgb_in, input [8:0] px, input [7:0] py, input hbi, vbi, hsi, vsi,
	output [7:0] rgb, output hb, vb, hs, vs,
	input reset, frame, input [31:0] joy0, joy1, input [15:0] ana0, ana1, input [24:0] mouse, input [1:0] ss, bs, input cocktail, test,
	output add0, add1, output signed [9:0] dx0, dy0, dx1, dy1, output [7:0] sw);
flipscreen f(.clk(clk),.ce_pix(ce),.flip(flip),.rgb_in(rgb_in),.px(px),.py(py),.hb_in(hbi),.vb_in(vbi),.hs_in(hsi),.vs_in(vsi),.rgb(rgb),.hb(hb),.vb(vb),.hs(hs),.vs(vs));
controls c(.clk(clk),.reset(reset),.halt(1'b0),.frame(frame),.joy0(joy0),.joy1(joy1),.ana0(ana0),.ana1(ana1),.mouse(mouse),.stick_speed(ss),.ball_speed(bs),.cocktail(cocktail),.test(test),
 .add0(add0),.add1(add1),.dx0(dx0),.dy0(dy0),.dx1(dx1),.dy1(dy1),.sw(sw));
endmodule
