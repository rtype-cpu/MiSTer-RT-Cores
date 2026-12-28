// Simulation only: 16 bit SDRAM with CAS latency 2 and single words. Stops at broken timing.
module sdram_chip (input clk, inout [15:0] dq, input [12:0] a, input [1:0] ba, dqm, input cs_n, ras_n, cas_n, we_n);
reg [15:0] mem [0:4194303];       // {bank, row 10 bits, column 10 bits}
reg [12:0] row [0:3]; reg open [0:3]; longint t_act [0:3]; longint t_pre [0:3]; longint now = 0, t_ref = -100;
reg [15:0] p1, p2; reg v1 = 0, v2 = 0; reg ap [0:3]; longint ap_at [0:3];
// about half a clock from the chip's clock edge until the word is at the FPGA
reg [15:0] p3; reg v3 = 0;
always @(negedge clk) begin v3 <= v2; p3 <= p2; end
assign dq = v3 ? p3 : 16'hZZZZ;
initial for (int i = 0; i < 4; i++) begin open[i] = 0; t_act[i] = -100; t_pre[i] = -100; ap[i] = 0; end
task bad(string s); begin $display("SDRAM %s at %0d", s, now); $finish; end endtask
always @(posedge clk) begin
	now <= now + 1; v1 <= 0; v2 <= v1; p2 <= p1;
	for (int i = 0; i < 4; i++) if (ap[i] && now >= ap_at[i]) begin
		if (now - t_act[i] < 4) bad("row open too short"); open[i] <= 0; ap[i] <= 0; t_pre[i] <= now; end
	if (~cs_n) case ({ras_n, cas_n, we_n})
		3'b011: begin if (open[ba] | ap[ba]) bad("row still open"); if (now - t_pre[ba] < 2 || now - t_act[ba] < 5 || now - t_ref < 6) bad("row too early"); row[ba] <= a; open[ba] <= 1; t_act[ba] <= now; end
		3'b101: begin if (!open[ba] || now - t_act[ba] < 2) bad("read"); p1 <= mem[{ba, row[ba][10:0], a[8:0]}]; v1 <= 1; if (a[10]) begin ap[ba] <= 1; ap_at[ba] <= now + 1; end end
		3'b100: begin if (!open[ba] || now - t_act[ba] < 2) bad("write");
			if (~dqm[0]) mem[{ba, row[ba][10:0], a[8:0]}][7:0] <= dq[7:0]; if (~dqm[1]) mem[{ba, row[ba][10:0], a[8:0]}][15:8] <= dq[15:8];
			if (a[10]) begin ap[ba] <= 1; ap_at[ba] <= now + 3; end end
		3'b001: begin for (int i = 0; i < 4; i++) if (open[i] || ap[i] || now - t_pre[i] < 2) bad("refresh"); t_ref <= now; end
		default: ;
	endcase
end
endmodule
