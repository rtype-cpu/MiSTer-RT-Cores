// The coin conditioners in front of the inputs, as in the MiSTer top level.
// Raw press: inputs[1] = coin 1, inputs[0] = coin 2, active low.
module coinwrap #(parameter EN=0) (input clk, input [7:0] in, output [7:0] out);
wire a,b;
coin_pulse #(22'd1455300) c1(.clk(clk),.in(~in[1]),.out_n(a));
coin_pulse #(22'd1455300) c2(.clk(clk),.in(~in[0]),.out_n(b));
assign out = {in[7:2], a, b};
endmodule
