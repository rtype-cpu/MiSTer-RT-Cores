// Block RAM with one write port and one read port, both on the same clock. The read is one clock late.
// A cell is never read and written at the same time by this core where the answer matters.
module fi_ram #(parameter AW = 10, DW = 8)
(
	input  logic          clk,
	input  logic          we,
	input  logic [AW-1:0] wa,
	input  logic [DW-1:0] wd,
	input  logic [AW-1:0] ra,
	output logic [DW-1:0] rd
);
logic [DW-1:0] mem[2**AW];
always_ff @(posedge clk) begin
	if (we) mem[wa] <= wd;
	rd <= mem[ra];
end
endmodule
