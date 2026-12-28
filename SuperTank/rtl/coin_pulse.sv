// One clean 70 ms pulse for each press, however long the button is held. The
// game drops coins held for 0.2 s or more, like a stuck coin mechanism.
module coin_pulse #(parameter LEN=22'd2910600)
(
	input      clk,
	input      in,
	output reg out_n = 1
);
reg [21:0] cnt = 0;
reg        old = 1;
always @(posedge clk) begin
	old <= in;
	if (cnt != 0) cnt <= cnt - 1'd1;
	else if (in & ~old) cnt <= LEN;
	out_n <= (cnt == 0);
end
endmodule
