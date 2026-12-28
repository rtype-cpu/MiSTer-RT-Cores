// The board for the simulation: slow inputs come from registers and the program is inside, so that little is worked out twice
module top
(
	input             clk, cpu_clk, set,          // set: takes over the settings and the inputs
	output            cpu_step,
	input             reset, sexy, flip, pause,
	input       [7:0] in_p1, in_p2, in_dsw,
	input       [3:0] h_adj, v_adj,
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
`ifdef STORE
	, output          rom_ready
`endif
);
reg        rst = 1, sx = 0, fl = 0;
reg  [7:0] p1, p2, ds;
reg  [3:0] ha, va;
always @(posedge set) begin rst <= reset; sx <= sexy; fl <= flip; p1 <= in_p1; p2 <= in_p2; ds <= in_dsw; ha <= h_adj; va <= v_adj; end
reg  [7:0] rom[0:2097151] /*verilator public_flat_rw*/;
wire [20:0] rom_a;
wire  [7:0] rom_q;
wire        rom_rd;
`ifdef STORE
// Program in the model of the SDRAM. longest: clocks until the byte is there; margin: clocks it was there before the read ended
wire [15:0] dq; wire [12:0] A; wire ras, cas, we, dl, dh, late, ready, wr_wait;
reg  [20:0] la = 0; reg lwr = 0, ldone = 0; reg [15:0] waited = 0, there = 0; reg rd_old = 0;
integer longest /*verilator public_flat_rd*/ = 0, margin /*verilator public_flat_rd*/ = 9999, wrong /*verilator public_flat_rd*/ = 0, reads /*verilator public_flat_rd*/ = 0;
assign rom_ready = ldone & ready;
reg [1:0] gap = 0;
always @(posedge clk) begin
	lwr <= 0; gap <= lwr | wr_wait ? 2'd0 : gap + 1'd1;
	if (ready && !ldone && !wr_wait && !lwr && gap == 3) begin lwr <= 1; if (lwr_n) la <= la + 1'd1; lwr_n <= 1; if (la == 21'h1fffff) begin ldone <= 1; lwr <= 0; end end
	rd_old <= rom_rd;
	if (rom_rd & ldone & !rst) begin
		waited <= rd_old ? waited + 1'd1 : 16'd1; there <= late ? 16'd0 : there + 1'd1;
		if (!late && there == 0 && (rd_old ? waited + 1 : 1) > longest) longest <= rd_old ? waited + 1 : 1;
		if (!late && rom_q != rom[rom_a]) wrong <= wrong + 1;
	end
	else begin
		there <= 0;
		if (rd_old & ldone & !rst) begin reads <= reads + 1; if (there < margin) margin <= there; end
	end
end
reg lwr_n = 0;
rom_store store (.clk(clk), .init(1'b0), .ready(ready), .wr(lwr), .wr_addr(la), .wr_data(rom[la]), .wr_wait(wr_wait), .a(rom_a), .rd(rom_rd), .q(rom_q), .late(late),
	.SDRAM_DQ(dq), .SDRAM_A(A), .SDRAM_BA(), .SDRAM_DQML(dl), .SDRAM_DQMH(dh), .SDRAM_nCS(), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CKE());
chip chip (.clk(~clk), .dq(dq), .A(A), .cmd({ras, cas, we}), .dqm({dh, dl}));
`else
assign rom_q = rom[rom_a];
`endif
pzlestar_board board
(
	.clk(clk), .cpu_clk(cpu_clk), .cpu_step(cpu_step), .reset(rst), .pause(pause), .as_mame(`AS_MAME), .sexy(sx),
	.rom_a(rom_a), .rom_rd(rom_rd), .rom_q(rom_q), .in_p1(p1), .in_p2(p2), .in_dsw(ds), .flip(fl), .h_adj(ha), .v_adj(va),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule

`ifdef STORE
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
`endif
