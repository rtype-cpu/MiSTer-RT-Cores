// score memory and the request to save it, together (nvtest.cpp)
module nvtest(input clk, input [7:0] addr, input [3:0] din, input we, output [3:0] dout, input store, recall,
	input hps_hold, hps_wr, input [7:0] hps_addr, hps_din, output [7:0] hps_dout, input menu, output req, output change, busy);
nvram nvram(.*);
nvsave nvsave(.*);
assign busy = nvram.busy | nvram.recall_wait;
endmodule
