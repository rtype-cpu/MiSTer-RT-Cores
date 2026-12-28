// Board, controls and an SDRAM together, as in the MiSTer core
module top #(parameter PD = 6, HT = 512, VT = 264, MAME = 0)
(
	input clk, reset, pause, loading, rom_wr, use_joy, flip, fm_high, locked, input [1:0] shorten,
	input [7:0] dsw1, dsw2, p1, p2, sys, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [21:0] rom_addr, input [7:0] rom_data, output rom_wait,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
wire [7:0] c1, c2, cs;
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
reg vb = 0; always @(posedge clk) vb <= vblank;
// the pause button as in Arcade-DiscoBoy.sv
wire btn; reg paused = 0, btn_old = 0;
always @(posedge clk) begin btn_old <= btn; if (btn & ~btn_old & use_joy) paused <= ~paused; if (reset) paused <= 0; end
wire stop = pause | paused;
controls controls (.clk(clk), .tick(vblank & ~vb & ~stop), .joy_0(joy_0), .joy_1(joy_1), .in_p1(c1), .in_p2(c2), .in_sys(cs), .pause(btn));
discoboy_board #(.PD(PD), .HT(HT), .VT(VT), .MAME(MAME)) board (.*, .pause(stop), .in_p1(use_joy ? c1 : p1), .in_p2(use_joy ? c2 : p2), .in_sys(use_joy ? cs : sys),
	.SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
`ifdef LATELOCK
// the chip of the data sheet gives the data; until the clock is steady it hears nothing and keeps the mode of the core before
sdram_strict #(.CLK_PS(20833), .WORDS(1048576), .SAY(1)) chip (.clk(~clk), .unlocked(~locked), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .nCS(nCS), .nRAS(nRAS), .nCAS(nCAS), .nWE(nWE), .CKE(CKE));
`else
sdram_chip chip (.clk(clk), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .cmd({nCS, nRAS, nCAS, nWE}));
`endif
// every group of 4 words the board gets from the SDRAM against the memory
reg [19:0] ra = 0; reg [31:0] n_sd = 0, bad_sd = 0;
always @(posedge clk) begin
	if (board.sdram.phase == 1 && board.sdram.rd_r) ra <= board.sdram.a[20:1];
	if (board.q_ok) begin
		n_sd <= n_sd + 1;
		if (board.q != {chip.mem[{ra[19:2], ra[1:0] + 2'd3}], chip.mem[{ra[19:2], ra[1:0] + 2'd2}], chip.mem[{ra[19:2], ra[1:0] + 2'd1}], chip.mem[ra]}) bad_sd <= bad_sd + 1;
	end
end

`ifdef STRICT
wire [15:0] strict_dq;
sdram_strict #(.CLK_PS(20833), .WORDS(2), .SPOIL(0)) strict (.clk(~clk), .A(A), .BA(BA), .DQ(strict_dq), .DQML(DQML), .DQMH(DQMH), .nCS(nCS), .nRAS(nRAS), .nCAS(nCAS), .nWE(nWE), .CKE(CKE));
`endif

// Watches both processors: every byte they read from the program ROMs against the ROM file, starts at 0,
// interrupts that come before the last one was taken, sound commands written over an unread one.
reg [7:0] file[0:327679];
reg [31:0] n_rd = 0, bad_rd = 0, start_m = 0, start_s = 0, irqs = 0, lost_irq = 0, acks = 0, wait_irq = 0, max_irq = 0, cmds = 0, lost_cmd = 0, cmd_wait = 0, max_cmd = 0, nmi = 0, nmi_ok = 0;
reg rdm = 0, rds = 0, m0 = 0, s0 = 0, s6 = 0, irq_d = 0, tg = 0; reg [18:0] am, as; reg [7:0] dm, ds;
wire rm = ~board.mreq_n & ~board.rd_n & (board.a[15:14] != 2'b11);
wire rs = ~board.sound.mreq_n & ~board.sound.rd_n & (board.sound.a[15:14] != 2'b11);
wire fm0 = ~board.m1_n & ~board.mreq_n & (board.a == 0);
wire fs0 = ~board.sound.m1_n & ~board.sound.mreq_n & (board.sound.a == 0);
wire fs6 = ~board.sound.m1_n & ~board.sound.mreq_n & (board.sound.a == 16'h66);
always @(posedge clk) begin
	rdm <= rm & ~reset; rds <= rs & ~reset;
	am <= board.a[15] ? 19'h10000 + {2'd0, board.bank[2:0], board.a[13:0]} : {4'd0, board.a[14:0]};
	as <= 19'h30000 + (board.sound.a[15] ? {2'd0, board.sound.bank[2:0], board.sound.a[13:0]} : {4'd0, board.sound.a[14:0]});
	dm <= board.din; ds <= board.sound.din;
	if (!reset) begin
		// the last clock of a read is the one the processor uses
		if (rdm & ~rm) begin n_rd <= n_rd + 1 + (rds & ~rs); if (dm != file[am]) bad_rd <= bad_rd + 1; end
		else if (rds & ~rs) n_rd <= n_rd + 1;
		if (rds & ~rs && ds != file[as]) bad_rd <= bad_rd + 1;
		m0 <= fm0; s0 <= fs0; s6 <= fs6; irq_d <= board.irq; tg <= board.sound.toggle;
		if (fm0 & ~m0) start_m <= start_m + 1;
		if (fs0 & ~s0) start_s <= start_s + 1;
		if (fs6 & ~s6) nmi_ok <= nmi_ok + 1;
		if (board.sound.toggle & ~tg) nmi <= nmi + 1;
		if (board.irq_tick & ~stop) begin irqs <= irqs + 1; if (board.irq) lost_irq <= lost_irq + 1; end
		if (irq_d & ~board.irq) begin acks <= acks + 1; if (wait_irq > max_irq) max_irq <= wait_irq; end
		wait_irq <= board.irq ? wait_irq + 1 : 0;
		if (board.sound.latch_wr) begin cmds <= cmds + 1; if (board.sound.pending) lost_cmd <= lost_cmd + 1; end
		cmd_wait <= board.sound.pending ? cmd_wait + 1 : 0;
		if (cmd_wait > max_cmd) max_cmd <= cmd_wait;
	end
	else begin rdm <= 0; rds <= 0; m0 <= 0; s0 <= 0; s6 <= 0; irq_d <= 0; tg <= 0; wait_irq <= 0; cmd_wait <= 0; end
end
endmodule

// The memory gets the inverted clock. Counts broken rules in bad.
module sdram_chip (input clk, input [12:0] A, input [1:0] BA, inout [15:0] DQ, input DQML, DQMH, input [3:0] cmd);
reg [15:0] mem[0:1048575];
reg open = 0, mode = 0; reg [12:0] row; integer t = 0, t_act = -99, t_ref = -99, t_pre = -99; reg [31:0] bad = 0, refs = 0;
reg [15:0] out; reg oe = 0; reg [2:0] left = 0; reg [9:0] col;
assign DQ = oe ? out : 16'hZZZZ;
wire [19:0] at = {row[10:0], col[8:2], col[1:0]};
always @(negedge clk) begin
	t <= t + 1; oe <= 0;
	if (left != 0) begin out <= mem[at]; oe <= 1; left <= left - 1'd1; col[1:0] <= col[1:0] + 1'd1; if (left == 1) t_pre <= t; end
	case (cmd)
		4'b0011: begin if (open || !mode || t - t_ref < 4 || t - t_pre < 1 || t - t_act < 4) bad <= bad + 1; open <= 1; row <= A; t_act <= t; end
		4'b0101: begin if (!open || t - t_act < 1 || !A[10] || DQML || DQMH) bad <= bad + 1; open <= 0; col <= A[9:0]; left <= 4; end
		4'b0100: begin if (!open || t - t_act < 1 || !A[10] || A[12:11] != {DQMH, DQML}) bad <= bad + 1; open <= 0; t_pre <= t + 2;
			if (!DQML) mem[{row[10:0], A[8:0]}][7:0] <= DQ[7:0]; if (!DQMH) mem[{row[10:0], A[8:0]}][15:8] <= DQ[15:8]; end
		4'b0001: begin if (open || t - t_ref < 4 || t - t_pre < 1) bad <= bad + 1; t_ref <= t; refs <= refs + 1; end
		4'b0000: begin if (A != 13'h222) bad <= bad + 1; mode <= 1; end
		default: ;
	endcase
end
endmodule
