// Simple dual-port block RAM. Port A read/write, port B read only (or write on demand).
module dpram #(parameter AW=10, DW=8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_q,
	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem[0:(1<<AW)-1];

always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_q <= mem[a_addr];
end
always @(posedge clk) b_q <= mem[b_addr];
endmodule
