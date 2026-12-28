// ROM that is filled at the start, or RAM: one write port, one registered read port.
module rom #(parameter AW = 10, DW = 8, DEPTH = 1 << AW)
(
	input               clk,
	input               we,
	input      [AW-1:0] waddr,
	input      [DW-1:0] din,
	input      [AW-1:0] addr,
	output reg [DW-1:0] dout
);

reg [DW-1:0] mem[0:DEPTH-1];

always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[addr];
end

endmodule
