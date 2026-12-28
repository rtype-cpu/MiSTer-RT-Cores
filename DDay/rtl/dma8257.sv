//============================================================================
//  Intel 8257 DMA controller, as far as the D-Day board uses it
//
//  Four channels with address and count, fixed or rotating priority, stop at
//  the end of the count, autoload of channel 2. READY is always high. A byte
//  takes four clocks (S1 to S4), two more to get the bus.
//
//  The program sets channel 0, which reads, to "write memory" and channel 1 to
//  "read memory". So the board must have the chip's two lines swapped, and they
//  are swapped here too (MAME does the same).
//
//  The board has no memory-to-memory chip: channel 0 reads a byte into a
//  latch and channel 1 writes the latch. That latch is outside, see board.sv.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dma8257
(
	input             clk,
	input             cen,          // 3 MHz
	input             rst_n,

	input             cs_wr,        // one clock per write
	input             cs_rd_end,    // one clock at the end of a read
	input       [3:0] a,
	input       [7:0] din,
	output reg  [7:0] dout,

	input       [3:0] dreq,
	output reg        hrq,
	input             hlda,

	output     [15:0] bus_a,
	output            mem_to_io,    // one clock: the byte read from memory is ready
	output            io_to_mem     // one clock: write the byte into memory
);

reg [15:0] addr[0:3];
reg [15:0] count[0:3];              // 15:14 what to do: 0 verify, 1 read memory, 2 write memory
reg  [7:0] mode;
reg  [3:0] tc_seen;
reg        high;                    // first / last byte

localparam SI = 3'd0, S0 = 3'd1, S1 = 3'd2, S2 = 3'd3, S3 = 3'd4, S4 = 3'd5;
reg  [2:0] state;
reg  [1:0] ch, last;

wire [3:0] req = dreq & mode[3:0];
wire [1:0] n0 = mode[4] ? last + 2'd1 : 2'd0;
wire [1:0] n1 = n0 + 2'd1, n2 = n0 + 2'd2, n3 = n0 + 2'd3;
wire [1:0] pick = req[n0] ? n0 : req[n1] ? n1 : req[n2] ? n2 : n3;

wire       done = (count[ch][13:0] == 0);
wire       go = cen & (state == S4);
assign bus_a     = addr[ch];
assign mem_to_io = go & (count[ch][15:14] == 2'd1);
assign io_to_mem = go & (count[ch][15:14] == 2'd2);

always @(*) begin
	if (a[3])      dout = {4'd0, tc_seen};
	else if (a[0]) dout = high ? count[a[2:1]][15:8] : count[a[2:1]][7:0];
	else           dout = high ? addr[a[2:1]][15:8]  : addr[a[2:1]][7:0];
end

always @(posedge clk) begin
	if (cen) case (state)
		SI: if (|req) state <= S0;
		S0: begin
			hrq <= 1;
			if (hrq && hlda) begin
				if (|req) begin state <= S1; ch <= pick; last <= pick; end
				else begin state <= SI; hrq <= 0; end
			end
		end
		S1: state <= S2;
		S2: state <= S3;
		S3: state <= S4;
		default: begin
			addr[ch]        <= addr[ch] + 1'd1;
			count[ch][13:0] <= count[ch][13:0] - 1'd1;
			if (done) begin
				tc_seen[ch] <= 1;
				if (mode[7] && ch == 2'd2) begin addr[2] <= addr[3]; count[2] <= count[3]; end
				else if (mode[6]) mode[ch] <= 0;
			end
			if (next_any) begin state <= S1; ch <= next_pick; last <= next_pick; end
			else begin state <= SI; hrq <= 0; end
		end
	endcase

	if (cs_rd_end) begin
		if (a[3]) tc_seen <= 0; else high <= ~high;
	end
	if (cs_wr) begin
		if (a[3]) begin mode <= din; high <= 0; end
		else begin
			high <= ~high;
			case ({a[0], high})
				2'b00: addr[a[2:1]][7:0]   <= din;
				2'b01: addr[a[2:1]][15:8]  <= din;
				2'b10: count[a[2:1]][7:0]  <= din;
				2'b11: count[a[2:1]][15:8] <= din;
			endcase
			if (mode[7] && a[2:1] == 2'd2) case ({a[0], high})
				2'b00: addr[3][7:0]   <= din;
				2'b01: addr[3][15:8]  <= din;
				2'b10: count[3][7:0]  <= din;
				2'b11: count[3][15:8] <= din;
			endcase
		end
	end

	if (!rst_n) begin
		mode <= 0; tc_seen <= 0; high <= 0; state <= SI; hrq <= 0; ch <= 0; last <= 2'd3;
	end
end

// who comes after this byte: a channel that has just ended is out
wire [3:0] req_after = (done && mode[6] && !(mode[7] && ch == 2'd2)) ? req & ~(4'd1 << ch) : req;
wire [1:0] p0 = mode[4] ? ch + 2'd1 : 2'd0;
wire [1:0] p1 = p0 + 2'd1, p2 = p0 + 2'd2, p3 = p0 + 2'd3;
wire       next_any  = |req_after;
wire [1:0] next_pick = req_after[p0] ? p0 : req_after[p1] ? p1 : req_after[p2] ? p2 : p3;

endmodule
