// Memories as Cyclone V block RAM. Reads take one clock.

// Two ports: A reads and writes, B only reads.
module dpram #(parameter AW = 11, parameter DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_d,
	input               a_we,
	output reg [DW-1:0] a_q,
	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_q
);
reg [DW-1:0] mem[2**AW];
always @(posedge clk) begin
	if(a_we) begin
		mem[a_addr] <= a_d;
		a_q <= a_d;
	end
	else a_q <= mem[a_addr];
end
always @(posedge clk) b_q <= mem[b_addr];
endmodule

// ROM filled by the download.
module rom #(parameter AW = 14, parameter SIZE = 2**AW)
(
	input               clk,
	input               we,
	input      [AW-1:0] wa,
	input         [7:0] wd,
	input      [AW-1:0] a,
	output reg    [7:0] q
);
reg [7:0] mem[SIZE];
always @(posedge clk) begin
	if(we) mem[wa] <= wd;
	q <= mem[a];
end
endmodule
