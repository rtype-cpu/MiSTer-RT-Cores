// Memory with two ports on one clock, port B only reads
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input               we_a,
	input      [AW-1:0] addr_a,
	input      [DW-1:0] din_a,
	output reg [DW-1:0] dout_a,
	input      [AW-1:0] addr_b,
	output reg [DW-1:0] dout_b
);
reg [DW-1:0] mem[2**AW];
always @(posedge clk) begin
	if (we_a) mem[addr_a] <= din_a;
	dout_a <= mem[addr_a];
end
always @(posedge clk) dout_b <= mem[addr_b];
endmodule
