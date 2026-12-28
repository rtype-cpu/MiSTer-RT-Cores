//============================================================================
//  Intel 8155: 256 bytes of RAM, three ports, 14-bit timer
//
//  Ports are outputs only on this board. Timer behaviour follows MAME's i8155
//  (BSD-3-Clause): the counter goes down by two, twice for each period.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module i8155
(
	input             clk,
	input             cen,          // timer input clock
	input             rst,

	input       [7:0] addr,
	input       [7:0] din,
	input             ram_we,
	input             io_we,
	input             io_rd,        // pulse: clears the timer flag on status reads
	output reg  [7:0] ram_q,
	output reg  [7:0] io_q,

	output      [7:0] pa,
	output      [7:0] pb,
	output      [5:0] pc,
	output reg        to
);

reg [7:0] ram[0:255];
always @(posedge clk) begin
	if (ram_we) ram[addr] <= din;
	ram_q <= ram[addr];
end

reg  [7:0] cmd;
reg  [7:0] oa, ob;
reg  [5:0] oc;
reg [15:0] len, cur;                // [15:14] mode, [13:0] count
reg [13:0] cnt;                     // clocks left in this half
reg        run, half, tcf;

assign pa = cmd[0] ? oa : 8'd0;
assign pb = cmd[1] ? ob : 8'd0;
assign pc = (cmd[3:2] == 2'b11) ? oc : 6'd0;

wire [13:0] now = run ? {cnt[12:0], ~half} : len[13:0];

always @(posedge clk) case (addr[2:0])
	0: io_q <= {1'b0, tcf, 6'd0};
	1: io_q <= pa;
	2: io_q <= pb;
	3: io_q <= {2'b11, pc};
	4: io_q <= now[7:0];
	5: io_q <= {cur[15:14], now[13:8]};
	default: io_q <= 0;
endcase

task load;
	cur <= len;
	if (len[13:0] < 2) begin run <= 0; to <= 1; end
	else begin
		run  <= 1;
		half <= 0;
		cnt  <= {1'b0, len[13:1]} + {13'd0, len[0]};
		to   <= 1;
	end
endtask

always @(posedge clk) begin
	if (rst) begin
		cmd <= 0; oa <= 0; ob <= 0; oc <= 0;
		len <= 0; cur <= 0; cnt <= 0; run <= 0; half <= 0; tcf <= 0; to <= 1;
	end
	else begin
		if (io_rd && addr[2:0] == 0) tcf <= 0;

		if (cen & run) begin
			cnt <= cnt - 1'd1;
			if (half && cnt == 2) begin                 // terminal count
				tcf <= 1;
				if (cur[15]) to <= 0;
			end
			if (cnt == 1) begin
				if (!half) begin
					half <= 1;
					cnt  <= {1'b0, cur[13:1]};
					if (!cur[15]) to <= 0;
					if (cur[13:1] == 1) begin tcf <= 1; if (cur[15]) to <= 0; end
				end
				else if (!cur[14] || cmd[7:6] == 2'b10) begin run <= 0; to <= 1; end
				else load;
			end
		end

		if (io_we) case (addr[2:0])
			0: begin
				cmd <= din;
				if (din[7:6] == 2'b01) begin run <= 0; to <= 1; end
				if (din[7:6] == 2'b11 && !run) load;
			end
			1: oa <= din;
			2: ob <= din;
			3: oc <= din[5:0];
			4: len[7:0]  <= din;
			5: len[15:8] <= din;
			default:;
		endcase
	end
end

endmodule
