//============================================================================
//  Intel 8257 DMA controller, the two channels that the Donkey Kong board uses
//
//  Channel 0 reads a byte of the memory into a latch, channel 1 writes it back
//  to another place. Both asks are always on, so the channels take turns, four
//  clocks for each transfer.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dma8257
(
	input             clk,
	input             ce,            // 3.072 MHz
	input             reset,
	input             wr,
	input       [3:0] a,
	input       [7:0] din,
	input             drq,           // to both channels
	output            hrq,
	input             hlda,

	output     [15:0] addr,
	input       [7:0] mdi,           // memory data of a read, needs addr to stand for two clk
	output reg  [7:0] latch,
	output            mwr            // one clk
);

reg [15:0] adr[0:1];
reg [13:0] cnt[0:1];
reg  [1:0] on;
reg        rotate, tc_stop, msb;
reg        ch;
reg  [1:0] t;

wire [1:0] ask = on & {2{drq}};
assign hrq  = |ask;
assign addr = adr[ch];
wire   last = ce && hrq && hlda && t == 2'd3;
assign mwr  = last & ch & ask[ch];

always @(posedge clk) begin
	if (ce && hrq && hlda) begin
		t <= t + 1'd1;
		if (t == 2'd3) begin
			if (ask[ch]) begin
				if (!ch) latch <= mdi;
				adr[ch] <= adr[ch] + 1'd1;
				cnt[ch] <= cnt[ch] - 1'd1;
				if (!cnt[ch] && tc_stop) on[ch] <= 0;
			end
			ch <= rotate ? ~ch : 1'b0;
		end
	end
	if (!hrq) begin t <= 0; ch <= 0; end
	if (wr) begin
		if (a[3]) {tc_stop, rotate, on} <= {din[6], din[4], din[1:0]};
		else begin
			msb <= ~msb;
			if (a[2:1] < 2'd2) case ({a[0], msb})
				2'b00: adr[a[1]][7:0]  <= din;
				2'b01: adr[a[1]][15:8] <= din;
				2'b10: cnt[a[1]][7:0]  <= din;
				2'b11: cnt[a[1]][13:8] <= din[5:0];
			endcase
		end
	end
	if (reset) begin
		on <= 0; rotate <= 0; tc_stop <= 0; msb <= 0; ch <= 0; t <= 0; latch <= 0;
		adr[0] <= 0; adr[1] <= 0; cnt[0] <= 0; cnt[1] <= 0;
	end
end

endmodule
