// Model of the SDRAM. The memory gets the inverted clock. Counts broken rules in bad. One clock is
// 18.2 ns: row to column 2, row to row 4, refresh 4, precharge 1.
module sdram_chip (input clk, input [12:0] A, input [1:0] BA, inout [15:0] DQ, input DQML, DQMH, input [3:0] cmd);
reg [15:0] mem[0:16777215] /* verilator public_flat_rw */;
reg open = 0, mode = 0; reg [12:0] row; reg [1:0] bk; integer t = 0, t_act = -99, t_ref = -99, t_pre = -99;
reg [31:0] bad /* verilator public_flat_rd */ = 0, refs /* verilator public_flat_rd */ = 0;
reg [15:0] out; reg oe = 0; reg [2:0] left = 0; reg [8:0] col;
assign DQ = oe ? out : 16'hZZZZ;
wire [23:0] at = {bk, row, col};
always @(negedge clk) begin
	t <= t + 1; oe <= 0;
	if (left != 0) begin out <= mem[at]; oe <= 1; left <= left - 1'd1; col[1:0] <= col[1:0] + 1'd1; if (left == 2) t_pre <= t; end
	case (cmd)
		4'b0011: begin if (open || !mode || t - t_ref < 4 || t - t_pre < 1 || t - t_act < 4 || left > 1) bad <= bad + 1; open <= 1; row <= A; bk <= BA; t_act <= t; end
		4'b0101: begin if (!open || t - t_act < 2 || !A[10] || DQML || DQMH || left != 0 || BA != bk) bad <= bad + 1; open <= 0; col <= A[8:0]; left <= 4; end
		4'b0100: begin if (!open || t - t_act < 2 || !A[10] || A[12:11] != {DQMH, DQML} || BA != bk) bad <= bad + 1; open <= 0; t_pre <= t + 2;
			if (!DQML) mem[{bk, row, A[8:0]}][7:0] <= DQ[7:0]; if (!DQMH) mem[{bk, row, A[8:0]}][15:8] <= DQ[15:8]; end
		4'b0001: begin if (open || t - t_ref < 4 || t - t_pre < 1 || left > 1) bad <= bad + 1; t_ref <= t; refs <= refs + 1; end
		4'b0000: begin if (A != 13'h222) bad <= bad + 1; mode <= 1; end
		default: ;
	endcase
end
endmodule
