//============================================================================
//  93C46 serial EEPROM, 64 words of 16 bits
//
//  All commands: read (with the following words, too), write, erase, write
//  all, erase all, enable and disable. While it writes, DO is low.
//  A second port loads and saves the contents; it must only be used while the
//  processors stand still.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module eeprom_93c46
(
	input             clk,
	input             ce,           // 1 MHz, stands still in a pause
	input             reset,        // power on: writing disabled, no command running
	input             cs, sk, di,
	output reg        do_o = 1,

	input             nv_wr,
	input       [6:0] nv_addr,      // high byte of a word first
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output            wrote
);

localparam [12:0] T_WRITE = 13'd1750;   // us, as in MAME

reg  [5:0] addr = 0;
reg        we = 0;
assign wrote = we;
reg [15:0] wdata = 0;
wire [15:0] q;
wire [15:0] nq;
wire  [5:0] a = nv_wr ? nv_addr[6:1] : addr;
dpram #(6) mem_h (.clk(clk), .a_addr(a), .a_din(nv_wr ? nv_din : wdata[15:8]), .a_we(we | (nv_wr & ~nv_addr[0])), .a_dout(q[15:8]), .b_addr(nv_addr[6:1]), .b_dout(nq[15:8]));
dpram #(6) mem_l (.clk(clk), .a_addr(a), .a_din(nv_wr ? nv_din : wdata[7:0]),  .a_we(we | (nv_wr &  nv_addr[0])), .a_dout(q[7:0]),  .b_addr(nv_addr[6:1]), .b_dout(nq[7:0]));
reg nv_low;
always @(posedge clk) nv_low <= nv_addr[0];
assign nv_dout = nv_low ? nq[7:0] : nq[15:8];

localparam [2:0] IDLE = 0, CMD = 1, READ = 2, DATA = 3, ARMED = 4, DONE = 5;
reg  [2:0] st = IDLE;
reg        sk_l = 0, cs_l = 0, enabled = 0, all = 0;
reg  [4:0] n = 0;
reg  [6:0] cmd = 0;
reg [15:0] sh = 0;
reg [12:0] busy = 0;
reg        fill = 0;                    // writing all 64 words
wire [7:0] full = {cmd, di};            // two bits of command, six of address

always @(posedge clk) begin
	sk_l <= sk; cs_l <= cs;
	we <= 0;
	if (ce && busy != 0) busy <= busy - 1'd1;
	if (we) begin
		if (fill && addr != 6'd63) begin addr <= addr + 1'd1; we <= 1; end
		else fill <= 0;
	end
	if (!cs) begin
		// the end of the select starts the writing
		if (cs_l && st == ARMED && enabled) begin we <= 1; fill <= all; if (all) addr <= 0; busy <= T_WRITE; end
		st <= IDLE; do_o <= 1;
	end
	else begin
		if (st == IDLE) do_o <= (busy == 0);   // ready / busy
		if (sk & ~sk_l) case (st)
			IDLE: if (di && busy == 0) begin st <= CMD; n <= 0; do_o <= 1; end
			CMD: begin
				cmd <= {cmd[5:0], di}; n <= n + 1'd1;
				if (n == 7) begin
					n <= 0; addr <= full[5:0]; all <= 0;
					case (full[7:6])
						2'b10: begin st <= READ; do_o <= 0; end
						2'b01: st <= DATA;
						2'b11: begin st <= ARMED; wdata <= 16'hFFFF; end
						2'b00: case (full[5:4])
							2'b11: begin enabled <= 1; st <= DONE; end
							2'b00: begin enabled <= 0; st <= DONE; end
							2'b10: begin all <= 1; wdata <= 16'hFFFF; st <= ARMED; end
							2'b01: begin all <= 1; st <= DATA; end
						endcase
					endcase
				end
			end
			READ: begin
				if (n == 0) begin do_o <= q[15]; sh <= {q[14:0], 1'b0}; end
				else begin do_o <= sh[15]; sh <= {sh[14:0], 1'b0}; end
				n <= n + 1'd1;
				if (n == 15) begin n <= 0; addr <= addr + 1'd1; end
			end
			DATA: begin
				wdata <= {wdata[14:0], di}; n <= n + 1'd1;
				if (n == 15) st <= ARMED;
			end
			default: ;
		endcase
	end
	if (reset) begin st <= IDLE; enabled <= 0; busy <= 0; we <= 0; fill <= 0; do_o <= 1; end
end

endmodule
