// Board, controls and SDRAM together, as in the MiSTer core
module top
(
	input [7:0] rlat, input rlat_on, fault,     // tests: each answer of the SDRAM this many clocks later; wrong words on purpose
	input clk, reset, pause, as_mame, leap, fast_blit, osd_flip, use_joy, test, rom_wr, nv_wr,
	input [21:0] rom_addr, input [7:0] rom_data, input [11:0] nv_addr, input [7:0] nv_din, output [7:0] nv_dout,
	input [7:0] dsw_a, dsw_b, p0, p1, p2, sys, input [15:0] joy_0, joy_1, joy_2, joy_3, input [3:0] h_adj, v_adj, input [1:0] shorter,
	output ram_ready, rom_wait, ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio
);
wire [7:0] c0, c1, c2, cs; wire paused;
controls controls (.*, .in0(c0), .in1(c1), .in2(c2), .in_sys(cs), .pause());
wire        mem_rd, mem_rd_ok, mem_wr, mem_wr_ok;
wire [20:0] mem_rd_addr;
wire [21:0] mem_wr_addr;
wire [15:0] mem_q;
wire  [7:0] mem_wr_data;
board board (.*, .nv_changed(), .in0(use_joy ? c0 : p0), .in1(use_joy ? c1 : p1), .in2(use_joy ? c2 : p2), .in_sys(use_joy ? cs : sys));
wire [15:0] dq; wire [12:0] A; wire ras, cas, we, dl, dh;
reg [7:0] wt = 0; reg seen = 0;
always @(posedge clk) if (!mem_rd || mem_rd_ok) seen <= 0; else if (!seen) begin seen <= 1; wt <= rlat; end else if (wt != 0) wt <= wt - 1'd1;
wire rd_go = mem_rd & (~rlat_on | (seen & wt == 0));
sdram sdram (.clk(clk), .init(1'b0), .ready(ram_ready), .rd(rd_go), .rd_addr({mem_rd_addr[20:1], mem_rd_addr[0] ^ (fault & rlat == 5)}), .rd_q(mem_q), .rd_ok(mem_rd_ok),
	.wr(mem_wr), .wr_addr(mem_wr_addr), .wr_data(mem_wr_data), .wr_ok(mem_wr_ok),
	.SDRAM_DQ(dq), .SDRAM_A(A), .SDRAM_BA(), .SDRAM_DQML(dl), .SDRAM_DQMH(dh), .SDRAM_nCS(), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE());
chip chip (.clk(~clk), .dq(dq), .A(A), .cmd({ras, cas, we}), .dqm({dh, dl}));
endmodule

// Bank 0 of the memory chip, CAS latency 2, single words
module chip (input clk, inout [15:0] dq, input [12:0] A, input [2:0] cmd, input [1:0] dqm);
reg [15:0] mem[0:(1<<21)-1];
reg [11:0] row; reg [15:0] q0, q1; reg v0 = 0, v1 = 0;
always @(posedge clk) begin
	v0 <= 0; v1 <= v0; q1 <= q0;
	if (cmd == 3'b011) row <= A[11:0];
	if (cmd == 3'b101) begin q0 <= mem[{row, A[8:0]}]; v0 <= 1; end
	if (cmd == 3'b100) begin
		if (!dqm[0] && !A[11]) mem[{row, A[8:0]}][7:0] <= dq[7:0];
		if (!dqm[1] && !A[12]) mem[{row, A[8:0]}][15:8] <= dq[15:8];
	end
end
assign dq = v1 ? q1 : 16'hZZZZ;
endmodule
