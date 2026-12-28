// Memory with one port to write and read and one to read, one clock, registered reads
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,

	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,

	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_dout
);

reg [DW-1:0] mem[0:(1<<AW)-1];

always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= mem[a_addr];
end

always @(posedge clk) b_dout <= mem[b_addr];

endmodule

// One port to write, one to read
module sdpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input               we,
	input      [AW-1:0] wa,
	input      [DW-1:0] wd,
	input      [AW-1:0] ra,
	output reg [DW-1:0] rd
);

reg [DW-1:0] mem[0:(1<<AW)-1];

always @(posedge clk) begin
	if (we) mem[wa] <= wd;
	rd <= mem[ra];
end

endmodule
