// Block RAMs with two clocks: port A for the 68000, port B for the rest.

// 16 bits, byte writes on port A, port B reads only
module ram16 #(parameter int AW = 13) (
	input  logic          a_clk,
	input  logic [AW-1:0] a_addr,
	input  logic [1:0]    a_we,      // [1] = D15-D8, [0] = D7-D0
	input  logic [15:0]   a_din,
	output logic [15:0]   a_dout,
	input  logic          b_clk,
	input  logic [AW-1:0] b_addr,
	output logic [15:0]   b_dout
);
	ram8 #(AW) hi (.a_clk, .a_addr, .a_we(a_we[1]), .a_din(a_din[15:8]), .a_dout(a_dout[15:8]),
		.b_clk, .b_addr, .b_we(1'b0), .b_din(8'd0), .b_dout(b_dout[15:8]));
	ram8 #(AW) lo (.a_clk, .a_addr, .a_we(a_we[0]), .a_din(a_din[7:0]), .a_dout(a_dout[7:0]),
		.b_clk, .b_addr, .b_we(1'b0), .b_din(8'd0), .b_dout(b_dout[7:0]));
endmodule

// 8 bits, both ports read and write
module ram8 #(parameter int AW = 13, parameter logic [7:0] INIT = 8'h00) (
	input  logic          a_clk,
	input  logic [AW-1:0] a_addr, input logic a_we, input logic [7:0] a_din, output logic [7:0] a_dout,
	input  logic          b_clk,
	input  logic [AW-1:0] b_addr, input logic b_we, input logic [7:0] b_din, output logic [7:0] b_dout
);
	(* ramstyle = "M10K, no_rw_check" *) logic [7:0] mem [0:(1<<AW)-1];
	initial for (int i = 0; i < (1<<AW); i++) mem[i] = INIT;
	always_ff @(posedge a_clk) begin
		if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end
		else a_dout <= mem[a_addr];
	end
	always_ff @(posedge b_clk) begin
		if (b_we) begin mem[b_addr] <= b_din; b_dout <= b_din; end
		else b_dout <= mem[b_addr];
	end
endmodule
