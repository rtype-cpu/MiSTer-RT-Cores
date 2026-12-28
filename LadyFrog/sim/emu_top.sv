// The released Arcade-LadyFrog.sv as it is, with stand-ins for the framework and a model of the SDRAM chip (CAS 2, on the inverted clock)
module hps_io #(parameter CONF_STR = "") (input clk_sys, inout [45:0] HPS_BUS, output [1:0] buttons, output [127:0] status, input [15:0] status_menumask, output forced_scandoubler, direct_video, input video_rotated, inout [21:0] gamma_bus,
	output ioctl_download, ioctl_wr, output [26:0] ioctl_addr, output [7:0] ioctl_dout, output [15:0] ioctl_index, input ioctl_wait, output [31:0] joystick_0, joystick_1);
assign buttons = emu_top.buttons, status = emu_top.status, forced_scandoubler = 0, direct_video = 0, ioctl_download = emu_top.dl, ioctl_wr = emu_top.wr, ioctl_addr = emu_top.adr, ioctl_dout = emu_top.dat, ioctl_index = emu_top.idx, joystick_0 = emu_top.joy0, joystick_1 = emu_top.joy1;
endmodule
module pll (input refclk, rst, output outclk_0, output locked); assign outclk_0 = refclk; assign locked = emu_top.locked; endmodule
module altddio_out #(parameter intended_device_family = "", lpm_type = "", width = 1) (input datain_h, datain_l, outclock, output dataout, input aclr, aset, oe, outclocken, sclr, sset, output oe_out); assign dataout = outclock ? datain_h : datain_l; endmodule
module arcade_video #(parameter WIDTH = 320, DW = 8, GAMMA = 1) (input clk_video, ce_pix, input [DW-1:0] RGB_in, input HBlank, VBlank, HSync, VSync, output CLK_VIDEO, CE_PIXEL, output [7:0] VGA_R, VGA_G, VGA_B, output VGA_HS, VGA_VS, VGA_DE, output [1:0] VGA_SL,
	input [2:0] fx, input forced_scandoubler, inout [21:0] gamma_bus); assign CLK_VIDEO = clk_video, CE_PIXEL = ce_pix, {VGA_R, VGA_G, VGA_B} = RGB_in, VGA_HS = HSync, VGA_VS = VSync, VGA_DE = ~(HBlank | VBlank), VGA_SL = 0; endmodule
module screen_rotate (input CLK_VIDEO, output video_rotated); assign video_rotated = 0; endmodule
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n, output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
T80pa_core u (.RESET_n(RESET_n), .CLK(CLK), .CLK_P(CLK), .CEN_p(CEN_p), .CEN_n(CEN_n), .WAIT_n(1'b1), .INT_n(INT_n), .NMI_n(NMI_n), .BUSRQ_n(1'b1), .OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(), .A(A), .DI(DI), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule

module emu_top (input clk, input RESET, locked, osd, input [1:0] buttons, input [127:0] status, input dl, wr, input [26:0] adr, input [7:0] dat, input [15:0] idx, input [31:0] joy0, joy1,
	output waitq, ce, hs, vs, de, output [23:0] rgb, output d_gok, d_tile, d_spr, d_st9, output [16:0] d_ga, d_want, output [31:0] d_gq, output d_reset, d_stop, d_vbl, output [15:0] d_bad,
	input busy, input [18:0] pk, output d_grd, d_idle, d_ref, d_ce, d_mrd, d_srd, d_mack, d_sack, d_swr, output [15:0] d_ma, d_sa, output [7:0] d_md, d_sd, pk_main, pk_snd, pk_vram, output [15:0] pk_gfx);
wire [15:0] dq; wire [12:0] sa; wire [1:0] ba, dqm; wire cs, ras, cas, we, sck;
emu emu (.CLK_50M(clk), .RESET(RESET), .OSD_STATUS(osd), .SDRAM_DQ(dq), .SDRAM_A(sa), .SDRAM_BA(ba), .SDRAM_DQML(dqm[0]), .SDRAM_DQMH(dqm[1]), .SDRAM_nCS(cs), .SDRAM_nRAS(ras), .SDRAM_nCAS(cas), .SDRAM_nWE(we), .SDRAM_CLK(sck),
	.CE_PIXEL(ce), .VGA_HS(hs), .VGA_VS(vs), .VGA_DE(de), .VGA_R(rgb[23:16]), .VGA_G(rgb[15:8]), .VGA_B(rgb[7:0]));
assign waitq = emu.ioctl_wait, d_reset = emu.reset, d_stop = emu.board.stop, d_vbl = emu.board.vbl_tick;
assign d_gok = emu.gfx_ok, d_ga = emu.gfx_addr, d_gq = emu.gfx_q, d_tile = emu.board.video.tile_ok, d_spr = emu.board.video.spr_ok, d_st9 = emu.board.video.st == 4'd9, d_want = d_tile ? emu.board.video.tile_a : emu.board.video.spr_a;
// busy: one refresh more (build_emu.sh puts it into the copy of sdram.sv); the program words as the processors take them; pk looks into the memories
assign d_grd = emu.gfx_rd, d_idle = emu.sdram.op == 3'd1, d_ref = emu.sdram.op == 3'd4, d_ce = emu.board.ce_p | emu.board.ce_n;
assign d_mrd = emu.board.mem_rd & emu.board.cs_rom, d_srd = emu.board.s_rd & emu.board.cs_srom, d_ma = emu.board.a, d_sa = emu.board.sa, d_md = emu.board.din, d_sd = emu.board.sdin;
assign d_mack = ~emu.board.iorq_n & ~emu.board.m1_n, d_sack = ~emu.board.siorq_n & ~emu.board.sm1_n, d_swr = emu.board.s_wr_1 & (emu.board.cs_ay | emu.board.cs_msm);
assign pk_main = emu.board.prg.mem[pk[15:0]], pk_snd = emu.board.sprg.mem[pk[14:0]], pk_vram = emu.board.video.vram.mem[pk[10:0]], pk_gfx = m[{3'd0, pk[18:9], 1'b0, pk[8:0]}];
// chip: bank 0 only is used; breaking its rules counts as a fault
reg [15:0] m[0:4194303]; reg [12:0] row = 0; reg open = 0; reg [15:0] q1, q2; reg v1 = 0, v2 = 0; reg [7:0] t_act = 99, t_pre = 99, t_ref = 99; reg ap = 0; reg [3:0] apc = 0; reg [15:0] bad = 0; reg [15:0] rcount = 0;
assign dq = v2 ? q2 : 16'hZZZZ; assign d_bad = bad;
always @(posedge sck) begin
	v2 <= v1; q2 <= q1; v1 <= 0;
	if (t_act != 255) t_act <= t_act + 1'd1; if (t_pre != 255) t_pre <= t_pre + 1'd1; if (t_ref != 255) t_ref <= t_ref + 1'd1;
	if (apc != 0) begin apc <= apc - 1'd1; if (apc == 1) begin open <= 0; t_pre <= 1; end end
	if (~cs) case ({ras, cas, we})
		3'b011: begin if (open || t_pre < 1 || t_ref < 3) bad <= bad + 1'd1; open <= 1; row <= sa; t_act <= 1; end
		3'b101: begin if (!open || t_act < 1) bad <= bad + 1'd1; q1 <= m[{row[11:0], 1'b0, sa[8:0]}]; v1 <= 1; if (sa[10]) apc <= 1; end
		3'b100: begin if (!open || t_act < 1) bad <= bad + 1'd1; if (~dqm[0]) m[{row[11:0], 1'b0, sa[8:0]}][7:0] <= dq[7:0]; if (~dqm[1]) m[{row[11:0], 1'b0, sa[8:0]}][15:8] <= dq[15:8]; if (sa[10]) apc <= 2; end
		3'b010: begin open <= 0; t_pre <= 1; end
		3'b001: begin if (open || t_pre < 1 || t_ref < 3) bad <= bad + 1'd1; t_ref <= 1; end
		default: ;
	endcase
end
endmodule
