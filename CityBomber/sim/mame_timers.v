// Only for comparing with MAME: timers of the FM chip that start anew at the moment they are switched on, as in MAME.
// The timers of the real chip count steps of 288 clocks that go on all the time.
module jtopl_timers(input clk, rst, cenop, zero, input [7:0] value_A, value_B, input load_A, load_B, clr_flag_A, clr_flag_B,
	output flag_A, flag_B, input flagen_A, flagen_B, output overflow_A, irq_n);
reg a = 0, b = 0, la = 0, lb = 0; reg [14:0] ca = 0; reg [16:0] cb = 0;
assign flag_A = a & flagen_A, flag_B = b & flagen_B, irq_n = ~(flag_A | flag_B), overflow_A = 0;
wire [14:0] pa = (9'd256 - value_A) * 7'd72; wire [16:0] pb = (9'd256 - value_B) * 9'd288;
always @(posedge clk) begin
	la <= load_A; lb <= load_B;
	if (load_A & ~la) ca <= pa; else if (cenop & load_A) begin if (ca == 1) begin a <= 1; ca <= pa; end else ca <= ca - 1'd1; end
	if (load_B & ~lb) cb <= pb; else if (cenop & load_B) begin if (cb == 1) begin b <= 1; cb <= pb; end else cb <= cb - 1'd1; end
	if (clr_flag_A | rst) a <= 0; if (clr_flag_B | rst) b <= 0;
end
endmodule
