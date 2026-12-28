// Board, controls and SDRAM together, as in the MiSTer core
module top
(
	input clk, reset, pause_in, telephone, as_mame, leap, fast_blit, osd_flip, use_joy, test, rom_wr,
	input [20:0] rom_addr, input [7:0] rom_data, input [10:0] ps2_key,
	input [7:0] dsw, sys, jam1, jam2, input [29:0] p1, p2, input [31:0] joy_0, joy_1, input [3:0] h_adj, v_adj, input [6:0] rlat, input [1:0] shorter, input narrow,
	output ram_ready, rom_wait, ce_pix, hblank, vblank, hsync, vsync, output [11:0] rgb, output signed [15:0] audio
);
wire paused, pause_pad; wire [29:0] c1, c2; wire [5:0] cs; wire cst; wire [7:2] csys; wire [3:0] m1, m2;
controls controls (.clk(clk), .joy_0(joy_0), .joy_1(joy_1), .ps2_key(ps2_key), .paused(paused), .choose(telephone | dsw[7]), .test(test),
	.credit_clear(1'b0), .memory_reset(1'b0), .analyzer(1'b0), .panel1(c1), .panel2(c2), .stick(cs), .stick_start(cst), .in_sys(csys), .mark1(m1), .mark2(m2), .reset(reset), .osd_stop(1'b0), .pause(pause_pad));
wire pause = pause_in | pause_pad;
wire        mem_rd, mem_urgent, mem_rd_ok, mem_wr, mem_wr_ok;
wire [20:0] mem_rd_addr;
wire [21:0] mem_wr_addr;
wire [15:0] mem_q;
wire  [7:0] mem_wr_data;
board board (.*, .panel1(use_joy ? c1 : p1), .panel2(use_joy ? c2 : p2), .stick(use_joy ? cs : jam2[5:0]), .stick_start(use_joy ? cst : jam1[5]),
	.in_sys(use_joy ? csys : sys[7:2]), .mark(~use_joy ? 4'd15 : m1 != 15 ? m1 : m2));
// For tests: every read waits 0 to rlat clocks more. The processor's own word at most 3: it can't wait.
reg [22:0] rnd = 1; reg [6:0] late = 0;
always @(posedge clk) begin
	rnd <= {rnd[21:0], rnd[22] ^ rnd[17]};
	if (!mem_rd) late <= rlat == 0 ? 7'd0 : 7'(rnd[15:0] % (mem_urgent && rlat > 3 ? 7'd4 : rlat + 1'd1));
	else if (late != 0) late <= late - 1'd1;
end
wire [15:0] dq; wire [12:0] A; wire ras, cas, we, dl, dh;
sdram sdram (.clk(clk), .init(1'b0), .ready(ram_ready), .rd(mem_rd & late == 0), .urgent(mem_urgent), .rd_addr(mem_rd_addr), .rd_q(mem_q), .rd_ok(mem_rd_ok),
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
