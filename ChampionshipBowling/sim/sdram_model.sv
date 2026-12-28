// Behaviour of the SDRAM chip at CL2, burst 1, on the inverted clock. Reports broken timing.
// Starts with open rows and the mode of some other core, and takes no command before the PLL has locked.
module sdram_model (input clk, input locked, inout [15:0] dq, input [12:0] a, input [1:0] ba, input [1:0] dqm, input ras_n, cas_n, we_n);
reg [15:0] mem [0:2**22-1] /* verilator public_flat_rw */;   // bank[0], row[11:0], col[8:0]
reg [12:0] row [0:3]; reg open [0:3]; longint t_act [0:3], t_pre [0:3], now = 0, t_ref = 0, last_ref = 0; int bad /* verilator public_flat_rd */ = 0;
reg [15:0] q, q1; reg oe = 0, oe1 = 0;
reg [12:0] mode = 13'h033; int refs = 0; longint t_lock = 0; bit seen = 0;
initial for (int i = 0; i < 4; i++) begin open[i] = 1; t_act[i] = -99; t_pre[i] = -99; end
assign dq = oe ? q : 16'hZZZZ;
wire [2:0] cmd = {ras_n, cas_n, we_n};
wire [21:0] ad = {ba[1], row[ba][11:0], a[8:0]};
always @(negedge clk) begin
	now <= now + 1; if (!locked) begin t_lock <= now; seen <= 0; end
	oe <= oe1; q <= q1; oe1 <= 0;
	if (locked && cmd != 3'b111 && !seen) begin seen <= 1; $display("sdram: first command %0d clocks after the lock", now - t_lock);
		if (now - t_lock < 9600) begin bad <= bad + 1; $display("sdram: started too early"); end end
	if (locked) case (cmd)
	3'b011: begin
		if (open[ba] || now - t_pre[ba] < 1 || now - t_act[ba] < 4 || now - t_ref < 4) begin bad <= bad + 1; if (bad < 5) $display("sdram: ACT too early %0d", now); end
		open[ba] <= 1; row[ba] <= a; t_act[ba] <= now; end
	3'b101, 3'b100: begin
		if (!open[ba] || now - t_act[ba] < 1) begin bad <= bad + 1; if (bad < 5) $display("sdram: access to a closed row %0d", now); end
		if (mode != 13'h220) begin bad <= bad + 1; if (bad < 5) $display("sdram: access in mode %h", mode); end
		if (we_n) begin q1 <= mode == 13'h220 ? mem[ad] : ~mem[ad]; oe1 <= 1; end
		else begin if (!dqm[0]) mem[ad][7:0] <= dq[7:0]; if (!dqm[1]) mem[ad][15:8] <= dq[15:8]; end
		if (a[10]) begin open[ba] <= 0; t_pre[ba] <= now + (we_n ? 1 : 3); end
	end
	3'b001: begin
		for (int i = 0; i < 4; i++) if (open[i] || now - t_pre[i] < 1) begin bad <= bad + 1; if (bad < 5) $display("sdram: refresh with open bank %0d", now); end
		refs <= refs + 1; t_ref <= now; last_ref <= now; end
	3'b010: for (int i = 0; i < 4; i++) begin open[i] <= 0; t_pre[i] <= now; end
	3'b000: begin mode <= a; $display("sdram: mode %h after %0d refreshes", a, refs);
		for (int i = 0; i < 4; i++) if (open[i]) begin bad <= bad + 1; $display("sdram: mode set with an open bank"); end
		if (refs < 8 || now - t_ref < 4) begin bad <= bad + 1; $display("sdram: mode set too early"); end end
	default: ;
	endcase
	if (mode == 13'h220 && now - last_ref > 700) begin bad <= bad + 1; if (bad < 5) $display("sdram: no refresh %0d", now); end
end
endmodule
