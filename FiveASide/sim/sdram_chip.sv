// Simulation only: SDRAM at 96 MHz, CAS latency 2, burst length 1. Stops when a rule is broken.
module sdram_chip(input clk, inout [15:0] dq, input [12:0] a, input [1:0] ba, input [1:0] dqm, input cs_n, ras_n, cas_n, we_n);
reg [15:0] mem[2097152] /*verilator public_flat_rw*/;   // row 10, bank 2, column 9
reg [9:0] row[4]; reg [3:0] open = 0; int t_act[4], t_pre[4], t_wr[4]; int now = 100, t_ref = 0;
reg [15:0] d0, d1, d2; reg v0 = 0, v1 = 0, v2 = 0;
// the way out and back takes about 11 ns, so the data is there for the third clock after the command
always @(negedge clk) begin d2 <= d1; v2 <= v1; end
assign dq = v2 ? d2 : 16'hZZZZ;
task bad(string s); begin $display("SDRAM rule: %s at %0d", s, now); $finish; end endtask
wire [20:0] ad = {row[ba],ba,a[8:0]};
always @(posedge clk) begin
	now <= now + 1; v0 <= 0; v1 <= v0; d1 <= d0;
	if(!cs_n) case({ras_n,cas_n,we_n})
	3'b011: begin if(open[ba]) bad("row open"); if(now - t_pre[ba] < 2) bad("tRP"); if(now - t_act[ba] < 7) bad("tRC"); if(now - t_ref < 7) bad("tRFC"); row[ba] <= a[9:0]; open[ba] <= 1; t_act[ba] <= now; end
	3'b101: begin if(!open[ba] || now - t_act[ba] < 2) bad("read"); d0 <= mem[ad]; v0 <= 1; end
	3'b100: begin if(!open[ba] || now - t_act[ba] < 2) bad("write"); if(v0 | v1 | v2) bad("bus"); if(!dqm[0]) mem[ad][7:0] <= dq[7:0]; if(!dqm[1]) mem[ad][15:8] <= dq[15:8]; t_wr[ba] <= now; end
	3'b010: begin for(int i=0;i<4;i++) if((a[10] || ba == i) && open[i]) begin if(now - t_act[i] < 5) bad("tRAS"); if(now - t_wr[i] < 2) bad("tWR"); t_pre[i] <= now; end if(a[10]) open <= 0; else open[ba] <= 0; end
	3'b001: begin if(open != 0) bad("refresh"); for(int i=0;i<4;i++) if(now - t_pre[i] < 2) bad("refresh tRP"); t_ref <= now; end
	default: ;
	endcase
end
endmodule
