// What the program ROM needs of an SDRAM chip. Clock turned round, as in the core
module sdram_model
(
	input clk, input [12:0] a, input [3:0] command, input [15:0] d, output reg [15:0] q
);
reg [15:0] mem[0:131071];
reg  [9:0] row;
reg        open = 0;
reg [15:0] p0;
reg        v0 = 0;
always @(negedge clk) begin
	v0 <= 0;
	q  <= v0 ? p0 : 16'hDEAD;       // two clocks after the command, for one clock
	case (command)
		4'b0011: begin row <= a[9:0]; if (open) $display("row still open"); open <= 1; end
		4'b0101: begin p0 <= mem[{row, a[6:0]}]; v0 <= 1; open <= 0; if (!open) $display("no row"); end
		4'b0100: begin mem[{row, a[6:0]}] <= d; open <= 0; if (!open) $display("no row"); end
		4'b0001: if (open) $display("refresh with an open row");
		default:;
	endcase
end
endmodule
