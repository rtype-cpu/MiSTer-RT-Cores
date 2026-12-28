//
// The 80286: SPK286 by Aitor Gomez Garcia (MIT licence, see spk286/LICENSE), in the form that holds every
// instruction until the clocks of Intel's table are over. Only the ports that this board needs.
//
module cpu286
(
	input             clk,
	input             reset,
	input             ce,           // 0 = everything stands still (pause)
	input             tick,         // clock of the processor

	output     [23:0] addr,
	input      [15:0] din,
	output     [15:0] dout,
	output      [1:0] be,
	output            valid,
	output            write,
	output            io,
	output            inta,
	input             ready,

	input             intr,
	input             nmi,
	output            retired       // one instruction finished
);
wire [3:0] st;
wire       bhe_n;
assign be   = {~bhe_n, ~addr[0]};
assign io   = st == 4'h9 || st == 4'hA;
assign inta = st == 4'h0;

spk286_profiled cpu
(
	.clk(clk), .ce(ce), .reset(reset), .ready(ready), .data_in(din), .execute_enable(1'b1), .timing_policy_request(2'd2),
	.intr(intr), .nmi(nmi), .hold_request(1'b0),
	.historical_enable(1'b1), .cpu_boundary(tick), .timing_read_wait_event(1'b0),
	.address(addr), .data_out(dout), .bus_valid(valid), .bus_write(write), .bus_bhe_n(bhe_n), .bus_status(st),
	.instruction_retired(retired),

	// not used
	.gpr_read_a_index(3'd0), .gpr_read_b_index(3'd0), .gpr_read_a_byte(1'b0), .gpr_read_b_byte(1'b0),
	.gpr_write_en(1'b0), .gpr_write_byte(1'b0), .gpr_write_index(3'd0), .gpr_write_data(16'd0),
	.ip_write_en(1'b0), .ip_write_data(16'd0), .flags_write_en(1'b0), .flags_write_data(16'd0), .flags_write_mask(16'd0),
	.segment_load_en(1'b0), .segment_load_index(2'd0), .segment_load_selector(16'd0), .segment_read_index(2'd0),
	.segment_offset(16'd0), .redirect(1'b0), .fetch_request(1'b0), .fetch_ready(1'b0)
);
endmodule
