// The board with its ROMs for the simulation
module sim_top
(
	input clk, reset, pause, output dl_wait,
	input dl_wr, input [17:0] dl_a, input [7:0] dl_d,
	input [15:0] hit_pc, input hit_irq, see_through, plain_colour,
	input [7:0] in0, in1, in2, dsw1, dsw2, dsw3, dsw4,
	input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio
);
wire prog_wr, gfx_wr; wire [16:0] prog_a, gfx_a; wire [15:0] rom_a, srom_a; wire [7:0] prog_d, srom_q; wire rom_rd, srom_rd;
loader loader(dl_wr, dl_a, dl_d, prog_wr, prog_a, prog_d, gfx_wr, gfx_a);
wire [15:0] dq_out, dq_in; wire [12:0] sa; wire [3:0] sc; wire [7:0] rom_q; wire drive;
reg [9:0] starting = '1;             // the clock is not steady at once
always @(posedge clk) if (starting != 0) starting <= starting - 1'd1;
sdram sdram
(
	.clk(clk), .init(starting != 0), .SDRAM_A(sa), .dq_out(dq_out), .dq_oe(drive), .dq_in(dq_in),
	.SDRAM_DQML(), .SDRAM_DQMH(), .SDRAM_nCS(sc[3]), .SDRAM_nRAS(sc[2]), .SDRAM_nCAS(sc[1]), .SDRAM_nWE(sc[0]), .SDRAM_BA(), .SDRAM_CKE(),
	.rd(rom_rd), .rd_addr(rom_a), .dout(rom_q), .rd2(srom_rd), .rd2_addr(srom_a), .dout2(srom_q), .wr(prog_wr), .wr_addr(prog_a), .din(prog_d), .busy(dl_wait)
);
// what comes back has to be what went in
reg [7:0] shadow[0:131071]; integer errors = 0; reg [3:0] since = 0; reg [4:0] since2 = 0;
always @(posedge clk) begin
	if (prog_wr) shadow[prog_a] <= prog_d;
	since <= rom_rd ? 4'd1 : since == 0 ? 4'd0 : since + 1'd1;
	if (since == 14 && !reset && !dl_wait && rom_q != shadow[rom_a] && errors < 20) begin errors <= errors + 1; $display("SDRAM %h: %h, not %h", rom_a, rom_q, shadow[rom_a]); end
end
always @(posedge clk) begin
	since2 <= srom_rd ? 5'd1 : since2 == 0 ? 5'd0 : since2 + 1'd1;
	if (since2 == 18 && !reset && srom_q != shadow[{1'b1, srom_a}]) $display("sound ROM %h: %h", srom_a, srom_q);
end
// Every program byte at the moment a processor takes it, and how long the memory took (clocks after the request)
integer main_n = 0, main_bad = 0, main_late = 0, main_max = 0, snd_n = 0, snd_bad = 0, snd_late = 0, snd_max = 0, snd_short = 999, refreshes = 0;
integer t1 = 0, t2 = 0; reg w1 = 0, w2 = 0;
wire done = (sdram.state == 5) && !sdram.writing && !sdram.refreshing;
always @(posedge clk) if (!dl_wait) begin   // follows the memory through a reset, counts only outside it
	if (sc == 4'b0001) refreshes <= refreshes + 1;
	t1 <= rom_rd ? 1 : t1 + 1; t2 <= srom_rd ? 1 : t2 + 1;
	if (rom_rd) w1 <= 1; else if (done && !sdram.second) begin w1 <= 0; if (w1 && t1 + 1 > main_max) main_max <= t1 + 1; end
	if (srom_rd) w2 <= 1; else if (done && sdram.second) begin w2 <= 0; if (w2 && t2 + 1 > snd_max) snd_max <= t2 + 1; end
	if (!reset && w1 && t1 == 14) main_late <= main_late + 1;
	if (!reset && board.cen_E && board.rst_n && board.rnw && !board.is_slot && !board.is_ram && !board.is_reg && !board.is_pal) begin
		main_n <= main_n + 1;
		if (board.cpu_di != shadow[rom_a]) main_bad <= main_bad + 1;
	end
end
`ifdef SOUND
reg rd_old = 1, rom_old = 0; reg [7:0] di_old; reg [15:0] a_old; integer t2_old = 0; reg w2_old = 0;
always @(posedge clk) if (!dl_wait) begin   // follows the memory through a reset, counts only outside it
	rd_old <= board.sound.rd_n | board.sound.mreq_n; di_old <= board.sound.cpu_di; a_old <= board.sound.a; t2_old <= t2; w2_old <= w2;
	if (!reset && board.sound.rst_n && !rd_old && board.sound.rd_n && a_old[15:14] == 0) begin
		snd_n <= snd_n + 1;
		if (di_old != shadow[{1'b1, a_old}]) snd_bad <= snd_bad + 1;
		if (w2_old) snd_late <= snd_late + 1;
		if (t2_old < snd_short) snd_short <= t2_old;
	end
end
`endif
final $display("program bytes %0d wrong %0d late %0d, longest wait %0d of 14 clocks; sound bytes %0d wrong %0d late %0d, longest wait %0d, soonest taken %0d; refreshes %0d",
	main_n, main_bad, main_late, main_max, snd_n, snd_bad, snd_late, snd_max, snd_short, refreshes);
sdram_model chip(clk, sa, sc, dq_out, dq_in);
halleys_board board
(
	.dl_a(gfx_a), .*
);
endmodule
