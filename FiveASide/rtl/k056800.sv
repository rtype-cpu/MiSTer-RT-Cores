// Konami 056800: eight bit mailboxes between the main and the sound processor
module k056800(
	input            clk,
	input            reset,
	input            h_wr,
	input      [2:0] h_a,
	input      [7:0] h_d,
	output     [7:0] h_q,
	input            s_wr,
	input      [2:0] s_a,
	input      [7:0] s_d,
	output     [7:0] s_q,
	output           irq
);
reg [7:0] hs[4], sh[2];
reg pend = 0, en = 0;
assign h_q = h_a[2:1] == 0 ? sh[h_a[0]] : 8'd0;
assign s_q = s_a[2] ? 8'd0 : hs[s_a[1:0]];
assign irq = pend;
always @(posedge clk) begin
	if(h_wr && !h_a[2]) hs[h_a[1:0]] <= h_d;
	if(h_wr && h_a == 3'd7 && en) pend <= 1;
	if(s_wr && s_a[2:1] == 0) sh[s_a[0]] <= s_d;
	if(s_wr && s_a == 3'd4) begin en <= s_d[0]; if(!s_d[0]) pend <= 0; end
	if(reset) begin pend <= 0; en <= 0; for(int i=0;i<4;i++) hs[i] <= 0; sh[0] <= 0; sh[1] <= 0; end
end
endmodule
