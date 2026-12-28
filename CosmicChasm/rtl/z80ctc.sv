//
// Z80 CTC. ce is the processor clock, trg are the four count inputs as levels.
//
module z80ctc
(
	input            clk, ce, reset,
	input            cs_wr,         // one clock
	input      [1:0] addr,
	input      [7:0] din,
	output     [7:0] dout,
	input      [3:0] trg,
	output reg [3:0] zc,            // one clock

	output           int_req,       // this chip wants an interrupt
	input            iei,           // no chip before this one is in an interrupt or wants one
	output           ieo,
	output           serving,       // inside one of its interrupts
	input            ack,           // one clock, interrupt acknowledge
	input            reti,          // one clock, RETI for this chip
	output     [7:0] vector
);
reg [7:0] tc [0:3], down [0:3], pre [0:3];
reg [7:3] vec;
reg [3:0] ie, counter, div256, rising, trig_start, tc_next, stopped, waiting, ip, ius, trg_d;

assign dout = down[addr];

wire [3:0] want = ip & ie;
wire [1:0] first = want[0] ? 2'd0 : want[1] ? 2'd1 : want[2] ? 2'd2 : 2'd3;
wire [1:0] busy  = ius[0] ? 2'd0 : ius[1] ? 2'd1 : ius[2] ? 2'd2 : 2'd3;
assign int_req = iei & (want != 0) & (ius == 0 || first < busy);
assign ieo     = iei & (ius == 0) & (want == 0);
assign serving = ius != 0;
assign vector  = {vec, first, 1'b0};

always @(posedge clk) begin
	trg_d <= trg;
	zc <= 0;
	for (int i = 0; i < 4; i++) begin : ch
		reg edge_ok, step;
		edge_ok = rising[i] ? (trg[i] & ~trg_d[i]) : (~trg[i] & trg_d[i]);
		step = 0;
		if (~stopped[i]) begin
			if (counter[i]) step = edge_ok;
			else if (waiting[i]) begin
				if (edge_ok) waiting[i] <= 0;
			end
			else if (ce) begin
				pre[i] <= pre[i] + 1'd1;
				step = div256[i] ? (pre[i] == 8'hFF) : (pre[i][3:0] == 4'hF);
			end
		end
		if (step) begin
			down[i] <= down[i] - 1'd1;
			if (down[i] == 8'd1) begin
				down[i] <= tc[i]; zc[i] <= 1;
				if (ie[i]) ip[i] <= 1;
			end
		end
	end

	if (ack & int_req) begin ip[first] <= 0; ius[first] <= 1; end
	if (reti & ius != 0) ius[busy] <= 0;

	if (cs_wr) begin
		if (tc_next[addr]) begin
			tc[addr] <= din; tc_next[addr] <= 0;
			if (stopped[addr]) begin
				down[addr] <= din; pre[addr] <= 0; stopped[addr] <= 0; waiting[addr] <= trig_start[addr];
			end
		end
		else if (din[0]) begin
			ie[addr] <= din[7]; counter[addr] <= din[6]; div256[addr] <= din[5]; rising[addr] <= din[4];
			trig_start[addr] <= din[3]; tc_next[addr] <= din[2];
			if (din[1]) stopped[addr] <= 1;
			if (~din[7]) ip[addr] <= 0;
		end
		else if (addr == 0) vec <= din[7:3];
	end

	if (reset) begin
		ie <= 0; stopped <= 4'hF; tc_next <= 0; waiting <= 0; ip <= 0; ius <= 0; counter <= 0;
		div256 <= 0; rising <= 0; trig_start <= 0; vec <= 0;
		for (int i = 0; i < 4; i++) begin tc[i] <= 0; down[i] <= 0; pre[i] <= 0; end
	end
end
endmodule
