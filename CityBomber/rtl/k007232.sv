//============================================================================
//  Konami 007232 sample player: two channels of 7 bit samples, bit 7 marks the
//  last one. A sample stays for 4 x (4096 - step) clocks.
//
//  Registers of a channel: 0, 1 step, 2-4 start, 5 go (also when read).
//  C goes out to the volume latch, D bits 0 and 1 make a channel start again
//  at its end. Bits 4 and 5 of register 1 change the divider in the real chip;
//  the program never sets them and they do nothing here.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module k007232
(
	input             clk,
	input             reset,
	input             cen,         // 3.58 MHz

	input             wr, rd,      // one clock each
	input       [3:0] addr,
	input       [7:0] din,
	output reg  [7:0] port = 0,

	input       [3:0] bank,        // B, A

	output reg        rom_req = 0,
	output reg [18:0] rom_addr,
	input             rom_ok,
	input       [7:0] rom_q,

	output reg signed [6:0] out_a, out_b
);

reg  [1:0] div = 0;
always @(posedge clk) if (cen) div <= div + 1'd1;
wire       ce4 = cen & (div == 0);
reg  [1:0] loops = 0;
always @(posedge clk) begin
	if (wr & (addr == 4'hC)) port  <= din;
	if (wr & (addr == 4'hD)) loops <= din[1:0];
	if (reset) begin port <= 0; loops <= 0; end
end

wire [16:0] a[0:1];
wire  [1:0] need, play;
reg   [1:0] done = 0;
reg   [7:0] smp[0:1];
genvar g;
generate for (g = 0; g < 2; g = g + 1) begin : ch
	reg  [11:0] step = 0, cnt = 0;
	reg  [16:0] start = 0, pos = 0;
	reg         on = 0, want = 0;
	wire  [3:0] r = addr - 4'(6 * g);
	wire        go = (wr | rd) & (r == 4'd5);
	assign a[g] = pos;
	assign need[g] = want;
	assign play[g] = on;
	wire        last = smp[g][7] | (&pos);
	always @(posedge clk) begin
		if (done[g]) want <= 0;
		if (ce4 & on) begin
			if (cnt == 12'hFFF) begin
				cnt <= step;
				if (~last)         begin pos <= pos + 1'd1; want <= 1; end
				else if (loops[g]) begin pos <= start; want <= 1; end
				else on <= 0;
			end
			else cnt <= cnt + 1'd1;
		end
		if (wr) case (r)
			0: step[7:0]    <= din;
			1: step[11:8]   <= din[3:0];
			2: start[7:0]   <= din;
			3: start[15:8]  <= din;
			4: start[16]    <= din[0];
			default: ;
		endcase
		if (go) begin on <= 1; pos <= start; cnt <= step; want <= 1; end
		if (reset) begin on <= 0; want <= 0; step <= 0; start <= 0; end
	end
end endgenerate

// one read at a time; a channel that starts again meanwhile asks once more
reg        who = 0;
reg [16:0] asked;
always @(posedge clk) begin
	done <= 0;
	if (~rom_req) begin
		if (need != 0 && done == 0) begin
			rom_req  <= 1; who <= ~need[0];
			asked    <= need[0] ? a[0] : a[1];
			rom_addr <= need[0] ? {bank[1:0], a[0]} : {bank[3:2], a[1]};
		end
	end
	else if (rom_ok) begin
		rom_req <= 0;
		if (a[who] == asked) begin smp[who] <= rom_q; done[who] <= 1; end
	end
	out_a <= play[0] ? {~smp[0][6], smp[0][5:0]} : 7'sd0;
	out_b <= play[1] ? {~smp[1][6], smp[1][5:0]} : 7'sd0;
	if (reset) begin rom_req <= 0; done <= 0; end
end

endmodule
