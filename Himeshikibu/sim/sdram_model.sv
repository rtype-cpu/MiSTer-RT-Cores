// What the sprite ROMs need of an SDRAM chip: CAS latency 2, reads of 4 words, single
// writes. Clock turned round, as in the core. It complains about broken rules.
module sdram_model
(
	input clk, input [12:0] a, input [3:0] command, input [15:0] d, output reg [15:0] q
);
reg [15:0] mem[0:524287];
reg  [9:0] row;
reg  [8:0] col;
reg        open = 0;
reg  [2:0] left = 0;
reg [15:0] p0;
reg        v0 = 0, closing = 0;
integer    now = 0, t_act = -99, t_end = -99, t_ref = -99;
always @(negedge clk) begin
	now <= now + 1;
	v0 <= 0;
	q  <= v0 ? p0 : 16'hDEAD;       // two clocks after the command
	if (left != 0) begin
		p0 <= mem[{row, col[8:2], col[1:0] + 2'd1}]; col[1:0] <= col[1:0] + 2'd1; v0 <= 1; left <= left - 1'd1;
		if (left == 1 && closing) begin open <= 0; closing <= 0; t_end <= now; end
	end
	case (command)
		4'b0011: begin row <= a[9:0]; open <= 1; t_act <= now;
			if (open || left != 0) $display("row still open"); if (now - t_end < 2 || now - t_ref < 4 || now - t_act < 4) $display("too soon for a new row"); end
		4'b0101: begin p0 <= mem[{row, a[8:0]}]; col <= a[8:0]; v0 <= 1; left <= 3; closing <= a[10];
			if (!open || closing) $display("no row"); if (left > 0) $display("read cut short"); if (now - t_act < 2) $display("tRCD"); end
		4'b0100: begin if (!a[11]) mem[{row, a[8:0]}][7:0] <= d[7:0]; if (!a[12]) mem[{row, a[8:0]}][15:8] <= d[15:8];
			open <= 0; t_end <= now + 1; if (!open) $display("no row"); if (now - t_act < 2) $display("tRCD"); end
		4'b0001: begin if (open || left != 0) $display("refresh with an open row"); if (now - t_ref < 4 || now - t_end < 2) $display("refresh too soon"); t_ref <= now; end
		default:;
	endcase
end
endmodule
