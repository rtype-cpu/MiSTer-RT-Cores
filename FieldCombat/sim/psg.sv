// The three sound chips as on the board, without processors
module psg (input clk, reset, ce, input [2:0] cs, input [1:0] a, input [7:0] din, output [15:0] audio);
wire [9:0] s[0:2]; wire [11:0] snd = 12'd0 + s[0] + s[1] + s[2];
assign audio = {snd, 4'd0} - {3'd0, snd, 1'd0};
genvar i; generate for (i = 0; i < 3; i = i + 1) begin : g
	ym ym (.clk(clk), .reset(reset), .ce(ce), .cs(cs[i]), .a(a), .din(din), .dout(), .sound(s[i]));
end endgenerate
endmodule
