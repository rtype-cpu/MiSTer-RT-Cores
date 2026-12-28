//============================================================================
//  8253 timer: counters 0 and 1 in modes 0 and 2 with 16 bit counts, all that
//  the sound program of Vampire uses. It never reads the counters.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module pit_counter
(
	input            clk, reset,
	input            tick,          // a falling edge of the counter's clock
	input            set, mode2,    // control word written
	input            wr,            // count written, low byte first
	input      [7:0] din,
	output reg       out = 1,
	output           early          // one clock early, where MAME has it
);

reg        m2 = 0, high = 0, load = 0, live = 0;
reg [15:0] value = 0, cnt = 0;

assign early = m2 ? ~(live && cnt == 16'd2) : out;

always @(posedge clk) begin
	if (tick) begin
		if (load) begin cnt <= value; load <= 0; live <= 1; if (m2) out <= 1; end
		else if (live) begin
			cnt <= cnt - 1'd1;
			if (m2) begin
				if (cnt == 16'd2) out <= 0;
				if (cnt == 16'd1) begin out <= 1; cnt <= value; end
			end
			else if (cnt == 16'd1) out <= 1;
		end
	end
	if (wr) begin
		high <= ~high;
		if (!high) begin value[7:0] <= din; if (!m2) live <= 0; end
		else begin value[15:8] <= din; if (!m2 || !live) load <= 1; end
	end
	if (set) begin m2 <= mode2; high <= 0; load <= 0; live <= 0; out <= mode2; end
	if (reset) begin high <= 0; load <= 0; live <= 0; out <= 1; end
end

endmodule

module pit8253
(
	input        clk, reset,
	input        cen,               // clock of counter 0
	input        cascade,           // counter 1 counts the output of counter 0, not cen
	input        wr,
	input  [1:0] addr,
	input  [7:0] din,
	output       out0_early, out1
);

wire out0;
reg  old0 = 1;
always @(posedge clk) old0 <= out0;
wire tick1 = cascade ? (old0 & ~out0) : cen;
wire set   = wr && addr == 2'd3 && din[5:4] != 2'd0;
wire mode2 = din[2:1] == 2'b10;

pit_counter c0 (.clk(clk), .reset(reset), .tick(cen),   .set(set && din[7:6] == 2'd0), .mode2(mode2), .wr(wr && addr == 2'd0), .din(din), .out(out0), .early(out0_early));
pit_counter c1 (.clk(clk), .reset(reset), .tick(tick1), .set(set && din[7:6] == 2'd1), .mode2(mode2), .wr(wr && addr == 2'd1), .din(din), .out(out1), .early());

endmodule
