//============================================================================
//  MC6840 programmable timer
//
//  cen: one pulse per E cycle. The bus is taken at cen while cs is high.
//  c1, c3: external clocks, taken over with E; the falling edge counts.
//  All gates are tied low (open) on this board, so the two modes that measure
//  the gate never start, and the outputs are not connected.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ptm6840
(
	input            clk,
	input            cen,
	input            rst,
	input            c1, c3,
	input            cs,
	input            we,
	input      [2:0] rs,
	input      [7:0] din,
	output reg [7:0] dout,
	output           irq
);

reg  [7:0] cr[0:2];
reg [15:0] latch[0:2];
reg [15:0] cnt[0:2];
reg  [2:0] flag, seen;            // seen: status read since the flag was set
reg  [2:0] pre;                   // timer 3 divided by 8
reg  [7:0] msb, lsb;
reg  [2:0] s1, s3;                // clock inputs, sampled by E

assign irq = (flag[0] & cr[0][6]) | (flag[1] & cr[1][6]) | (flag[2] & cr[2][6]);
wire hold = cr[0][0];
wire [1:0] sel = rs[2:1] - 2'd1;
wire wr = cen & cs & we;
wire rd = cen & cs & ~we;

always @* case (rs)
	0: dout = 0;
	1: dout = {irq, 4'd0, flag};
	2: dout = cnt[0][15:8];
	4: dout = cnt[1][15:8];
	6: dout = cnt[2][15:8];
	default: dout = lsb;
endcase

wire e3 = cr[2][1] | (s3[2] & ~s3[1]);
wire [2:0] go = {e3 & (~cr[2][0] | (&pre)), cr[1][1], cr[0][1] | (s1[2] & ~s1[1])}
	& ~{cr[2][3], cr[1][3], cr[0][3]} & {3{cen & ~hold}};

integer i;
always @(posedge clk) begin
	if (cen) begin
		s1 <= {s1[1:0], c1}; s3 <= {s3[1:0], c3};
		if (e3) pre <= pre + 1'd1;
	end

	for (i = 0; i < 3; i = i + 1) if (go[i]) begin
		if (cr[i][2]) begin                                     // two times 8 bit
			if (cnt[i][7:0] != 0) cnt[i][7:0] <= cnt[i][7:0] - 1'd1;
			else if (cnt[i][15:8] != 0) cnt[i] <= {cnt[i][15:8] - 1'd1, latch[i][7:0]};
			else begin cnt[i] <= latch[i]; flag[i] <= 1; seen[i] <= 0; end
		end
		else if (cnt[i] == 0) begin cnt[i] <= latch[i]; flag[i] <= 1; seen[i] <= 0; end
		else cnt[i] <= cnt[i] - 1'd1;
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
			if (rs == 1) cr[1] <= din;
			else if (!cr[1][0]) cr[2] <= din;
			else begin
				cr[0] <= din;
				if (din[0] | cr[0][0]) begin                        // reset held or let go
					flag <= 0; seen <= 0; pre <= 0;
					for (i = 0; i < 3; i = i + 1) cnt[i] <= latch[i];
				end
			end
		end
		2, 4, 6: msb <= din;
		default: begin
			latch[sel] <= {msb, din};
			flag[sel] <= 0; seen[sel] <= 0;
			if (!cr[sel][4] || hold) begin
				cnt[sel] <= {msb, din};
				if (sel == 2) pre <= 0;
			end
		end
	endcase

	if (rst) begin
		cr[0] <= 8'h01; cr[1] <= 0; cr[2] <= 0; flag <= 0; seen <= 0; pre <= 0; msb <= 0; lsb <= 0; s1 <= 0; s3 <= 0;
		for (i = 0; i < 3; i = i + 1) begin latch[i] <= 16'hFFFF; cnt[i] <= 16'hFFFF; end
	end
end

endmodule
