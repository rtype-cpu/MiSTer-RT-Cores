//============================================================================
//  GP9001: the side of the processor. Memory, address counter and registers.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module vdp_mem
(
	input             clk, reset,
	input             sel,            // chosen, whole access
	input             wr,             // one clock
	input             rd_end,         // one clock, after a read
	input       [1:0] a,              // address, data, register number, register
	input       [1:0] be,
	input      [15:0] din,
	input             line_status,
	output reg [15:0] dout,

	input      [12:0] v_a,
	output            v_en,           // no write in this clock
	input             v_rd,           // the picture side goes on; it waits for writes to either chip, so both memories must hold their output
	output     [15:0] v_q,
	output     [135:0] regs,          // 8 times {mirrored, value}
	output reg        irq_clr         // one clock
);
reg  [15:0] voffs;
reg   [7:0] sel_r;
reg  [16:0] r[0:7];
wire [15:0] q;
wire        we = sel & wr & a == 1;
wire [12:0] ra = {voffs[12:11], voffs[10] & ~&voffs[12:11], voffs[9:0]};
assign v_en = ~we;
wram2 #(13) ram(.clk(clk), .a_addr(ra), .a_din(din), .a_we({2{we}} & be), .a_dout(q), .b_addr(v_a), .b_en(v_rd), .b_dout(v_q));
genvar g;
generate for (g = 0; g < 8; g = g + 1) begin : o assign regs[g * 17 +: 17] = r[g]; end endgenerate
integer i;
always @(posedge clk) begin
	irq_clr <= 0;
	dout <= a == 1 ? q : a == 3 ? {15'd0, line_status} : 16'hFFFF;
	if (sel & wr) case (a)
		0: begin if (be[1]) voffs[15:8] <= din[15:8]; if (be[0]) voffs[7:0] <= din[7:0]; end
		1: voffs <= voffs + 1'd1;
		2: if (be[0]) sel_r <= din[7:0] & 8'h8F;
		3: begin
			if (sel_r[6:3] == 0) begin
				r[sel_r[2:0]][16] <= sel_r[7];
				if (be[1]) r[sel_r[2:0]][15:8] <= din[15:8];
				if (be[0]) r[sel_r[2:0]][7:0]  <= din[7:0];
			end
			if (sel_r[6:0] == 7'h0E || sel_r[6:0] == 7'h0F) irq_clr <= 1;
		end
	endcase
	if (sel & rd_end && a == 1) voffs <= voffs + 1'd1;
	if (reset) begin voffs <= 0; sel_r <= 0; for (i = 0; i < 8; i = i + 1) r[i] <= 0; end
end
endmodule
