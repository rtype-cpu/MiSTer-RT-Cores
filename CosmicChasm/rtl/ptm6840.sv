//============================================================================
//  MC6840 programmable timer
//
//  cen: one pulse per E cycle, clocks the counters that use the internal
//  clock. Accesses take one clock of clk: wr or rd is a single pulse.
//  The external clocks and gates are not connected on this board: a timer set
//  to its external clock stands still, the gates are open.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ptm6840
(
	input            clk,
	input            cen,
	input            rst,
	input            wr,
	input            rd,
	input      [2:0] rs,
	input      [7:0] din,
	output reg [7:0] dout,
	output           irq
);

reg  [7:0] cr[0:2];
reg [15:0] latch[0:2];
reg [15:0] cnt[0:2];
reg  [2:0] flag, seen;            // seen: status read since the flag was set
reg  [2:0] phase;                 // output state: second part of a dual 8 bit or single shot cycle
reg  [2:0] pre;
reg  [7:0] msb, lsb;

assign irq = (flag[0] & cr[0][6]) | (flag[1] & cr[1][6]) | (flag[2] & cr[2][6]);
wire hold = cr[0][0];
wire [1:0] sel = rs[2:1] - 2'd1;

always @* case (rs)
	0: dout = 0;
	1: dout = {irq, 4'd0, flag};
	2: dout = cnt[0][15:8];
	4: dout = cnt[1][15:8];
	6: dout = cnt[2][15:8];
	default: dout = lsb;
endcase

integer i;
always @(posedge clk) begin
	if (cen) pre <= pre + 1'd1;

	for (i = 0; i < 3; i = i + 1) if (cen && !hold && cr[i][1] && (i != 2 || !cr[2][0] || &pre)) begin
		if (cr[i][2]) begin                                     // dual 8 bit
			if (cnt[i][7:0] != 0) cnt[i][7:0] <= cnt[i][7:0] - 1'd1;
			else begin
				cnt[i][7:0] <= latch[i][7:0];
				if (cnt[i][15:8] != 0) begin
					cnt[i][15:8] <= cnt[i][15:8] - 1'd1;
					if (cnt[i][15:8] == 8'd1) phase[i] <= 1;
				end
				else begin
					cnt[i] <= latch[i]; phase[i] <= 0; flag[i] <= 1; seen[i] <= 0;
				end
			end
		end
		else begin
			cnt[i] <= cnt[i] - 1'd1;
			if (cnt[i] == 0) begin
				cnt[i] <= latch[i]; flag[i] <= 1; seen[i] <= 0; phase[i] <= ~phase[i];
			end
		end
	end

	if (rd) begin
		if (rs == 1) seen <= seen | flag;
		if (rs[2:1] != 0 && !rs[0]) begin
			lsb <= cnt[sel][7:0];
			if (seen[sel]) begin flag[sel] <= 0; seen[sel] <= 0; end
		end
	end

	if (wr) case (rs)
		0, 1: begin
			if (rs == 0 && cr[1][0]) begin
				cr[0] <= din;
				if (din[0] | cr[0][0]) begin                        // reset held or let go
					flag <= 0; seen <= 0; phase <= 0; pre <= 0;
					for (i = 0; i < 3; i = i + 1) cnt[i] <= latch[i];
				end
			end
			else if (rs == 0) cr[2] <= din;
			else cr[1] <= din;
		end
		2, 4, 6: msb <= din;
		default: begin
			latch[sel] <= {msb, din};
			flag[sel] <= 0; seen[sel] <= 0;
			if (!cr[sel][4] || hold) begin cnt[sel] <= {msb, din}; phase[sel] <= 0; end
		end
	endcase

	if (rst) begin
		cr[0] <= 8'h01; cr[1] <= 0; cr[2] <= 0; flag <= 0; seen <= 0; phase <= 0; pre <= 0; msb <= 0; lsb <= 0;
		for (i = 0; i < 3; i = i + 1) begin latch[i] <= 16'hFFFF; cnt[i] <= 16'hFFFF; end
	end
end

endmodule
