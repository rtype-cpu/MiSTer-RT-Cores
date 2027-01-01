// What the core needs of an SDRAM chip, and complaints about broken timing. Clock turned round, as in the core
module sdram_model
(
	input clk, input [12:0] a, input [3:0] command, input [15:0] d, input dqmh, input dqml, output reg [15:0] q
);
reg [15:0] mem[0:262143];
reg  [8:0] row;
reg        open = 0;
reg [15:0] p0, p1;
reg  [1:0] v = 0;
reg  [8:0] col1;
reg        burst2 = 0, one_write = 0, more = 0;   // more: a write's second word comes
reg  [8:0] w_row, w_col;
reg [31:0] t = 0, t_act = 0, t_pre = 0, t_ref = 0;
always @(negedge clk) begin
	t <= t + 1;
	v <= {v[0], 1'b0};
	q <= v[0] ? p0 : v[1] ? p1 : 16'hDEAD;       // CL 2: two clocks after the command, then one more
	if (command == 4'b0000) begin burst2 <= (a[8:0] == 9'b0_010_0_001); one_write <= a[9]; end
	more <= 0;
	if (more) begin             // whatever is on the pins now, as in the chip
		if (!dqml) mem[{w_row, w_col}][7:0]  <= d[7:0];
		if (!dqmh) mem[{w_row, w_col}][15:8] <= d[15:8];
	end
	case (command)
		4'b0011: begin
			row <= a[8:0]; open <= 1; t_act <= t;
			if (open) $display("SDRAM: row still open");
			if (t - t_act < 3 || t - t_pre < 1 || t - t_ref < 3) $display("SDRAM: too soon %d", t);
		end
		4'b0101: begin
			p0 <= mem[{row, a[8:0]}]; p1 <= mem[{row, a[8:1], ~a[0]}]; v <= 2'b01; open <= 0; t_pre <= t + 2;
			if (!open || !burst2 || t - t_act < 1) $display("SDRAM: bad read");
		end
		4'b0100: begin
			if (!dqml) mem[{row, a[8:0]}][7:0]  <= d[7:0];
			if (!dqmh) mem[{row, a[8:0]}][15:8] <= d[15:8];
			w_row <= row; w_col <= {a[8:1], ~a[0]}; more <= burst2 & ~one_write;
			open <= 0; t_pre <= t + 2; if (!open) $display("SDRAM: no row");
		end
		4'b0001: begin t_ref <= t; if (open) $display("SDRAM: refresh with an open row"); end
		default: ;
	endcase
end
endmodule
