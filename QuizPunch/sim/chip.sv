// t_pre: the clock at which the chip begins to close the row by itself. After a read that is 4 clocks after the command (burst 4,
// latency 2; Winbond W9825G6KH, 11.15), after a write 2; the next row or refresh may come 20 ns = one clock later
// nclk rises where clk falls, but only when the chip has something to do (busy); now counts all clocks
module sdram_chip (input nclk, input [31:0] now, output busy, input [12:0] A, input [1:0] BA, inout [15:0] DQ, input DQML, DQMH, input [3:0] cmd);
reg [15:0] mem[0:16777215];
reg open = 0, mode = 0; integer t_mrs = -99, n_ref = 0; wire new_mode = fresh && t - t_mrs < 2; reg fresh = 0; reg [12:0] row; reg [1:0] bk; wire signed [31:0] t = $signed(now); integer t_act = -99, t_ref = -99, t_pre = -99; reg [31:0] bad = 0, refs = 0;
reg [15:0] out; reg oe = 0; reg [2:0] left = 0; reg [8:0] col;
assign DQ = oe ? out : 16'hZZZZ;
wire [23:0] at = {bk, row, col};
assign busy = (~cmd[3] && cmd[2:0] != 3'b111) | oe | (left != 0);
always @(posedge nclk) begin
	oe <= 0;
	if (left != 0) begin out <= mem[at]; oe <= 1; left <= left - 1'd1; col[1:0] <= col[1:0] + 1'd1; end
	case (cmd)
		4'b0011: begin if (open || !mode || new_mode != 0 || t - t_ref < 4 || t - t_pre < 1 || t - t_act < 4 || left > 1) bad <= bad + 1; open <= 1; fresh <= 0; row <= A; bk <= BA; t_act <= t; end
		4'b0101: begin if (!open || t - t_act < 1 || !A[10] || DQML || DQMH || left != 0 || BA != bk) bad <= bad + 1; open <= 0; col <= A[8:0]; left <= 4; t_pre <= t + 4; end
		4'b0100: begin if (!open || t - t_act < 1 || !A[10] || A[12:11] != {DQMH, DQML} || BA != bk || left != 0 || oe) bad <= bad + 1; open <= 0; t_pre <= t + 2;
			if (!DQML) mem[{bk, row, A[8:0]}][7:0] <= DQ[7:0]; if (!DQMH) mem[{bk, row, A[8:0]}][15:8] <= DQ[15:8]; end
		4'b0001: begin if (open || t - t_ref < 4 || t - t_pre < 1 || left > 1) bad <= bad + 1; t_ref <= t; refs <= refs + 1; n_ref <= n_ref + 1; end
		4'b0010: begin if (t < 9600 || !A[10] || t - t_pre < 1) bad <= bad + 1; open <= 0; t_pre <= t; n_ref <= 0; end
		4'b0000: begin if (A != 13'h222 || t - t_ref < 4 || n_ref < 8 || t - t_pre < 1) bad <= bad + 1; mode <= 1; t_mrs <= t; fresh <= 1; end
		default: ;
	endcase
end
endmodule
