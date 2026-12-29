// Test bench for picture position, pause and coins: the real emu with hps_io, board and arcade_video. MiSTer's side of
// HPS_BUS comes from test_robust.cpp. OLD: for the source before the pause point.
//
// SPDX-License-Identifier: GPL-3.0-or-later

module test_robust
(
	input         clk,
	input  [15:0] din,
	input         strobe, uio, fio,
	input         osd, hard_reset,
	output [15:0] dout,

	output        vga_hs, vga_vs, vga_de, vga_ce, ce_pix, hs, vs,
	output [23:0] vga,
	output  [8:0] h, v,
	output        stop, request, reset,
	output        out, ram_wr, ay_wr, in_end, wd,
	output [15:0] a, sa, audio,
	output [23:0] rgb,
	output  [7:0] d, sd, q, a_out, cont1, cont3, credits,
	output        cen, cen_mcu,
	output [39:0] cpu_bus, snd_bus,
	output [47:0] mcu_bus,
	output  [3:0] h_now, v_now
);
	wire [45:0] bus;
	assign bus[31:16] = din;
	assign {bus[35], bus[34], bus[33]} = {fio, uio, strobe};
	assign bus[45:38] = 0;
	assign dout = bus[15:0];
	emu u (.CLK_50M(clk), .RESET(hard_reset), .HPS_BUS(bus), .OSD_STATUS(osd), .HDMI_WIDTH(12'd1920), .HDMI_HEIGHT(12'd1080),
		.VGA_HS(vga_hs), .VGA_VS(vga_vs), .VGA_DE(vga_de), .CE_PIXEL(vga_ce), .VGA_R(vga[23:16]), .VGA_G(vga[15:8]), .VGA_B(vga[7:0]), .AUDIO_L(audio));

`ifdef FASTSIM
	defparam u.board.FAST = 1;      // clk is 12 MHz: four times as fast, the filters of the sound don't count
`endif
	assign {ce_pix, hs, vs, h, v} = {u.board.ce_pix, u.board.hsync, u.board.vsync, u.board.h, u.board.v};
	assign request = u.pause;
	assign rgb = u.board.rgb;
`ifdef OLD
	assign stop = u.board.pause;
	assign {h_now, v_now} = {u.board.h_adj, u.board.v_adj};
`else
	assign stop = u.board.stop;     // OLD: the source before the pause point
	assign {h_now, v_now} = {u.board.timing.h_now, u.board.timing.v_now};
`endif
	assign reset = u.board.rst;
	assign {out, a, d, q, in_end, a_out} = {u.board.out, u.board.a, u.board.dout, u.board.din, u.board.in_end, u.board.a_out};
	assign ram_wr = (u.board.ram_cs | u.board.vram_cs) & ~u.board.wr_n;
	assign {ay_wr, sa, sd} = {u.board.sound.ay_wr, u.board.sound.a, u.board.sound.dout};
	assign wd = |u.board.wd_reset;
	assign {cont1, cont3} = {u.board.cont1, u.board.cont3};
	assign credits = u.board.work_ram.mem[10'h038];
	assign cen = u.board.cpu_cen_p;
	assign cen_mcu = u.board.cen_mcu;
	assign cpu_bus = {u.board.a, u.board.dout, u.board.din, u.board.m1_n, u.board.mreq_n, u.board.iorq_n, u.board.rd_n, u.board.wr_n, u.board.rfsh_n, u.board.int_n, u.board.wait_n};
	assign snd_bus = {u.board.sound.a, u.board.sound.dout, u.board.sound.din, u.board.sound.m1_n, u.board.sound.mreq_n, u.board.sound.iorq_n, u.board.sound.rd_n, u.board.sound.wr_n, u.board.sound.rfsh_n, u.board.sound.int_n, u.board.sound.pending};
	assign mcu_bus = {u.board.mcu.rom_addr, u.board.mcu.rom_data, u.board.mcu.host_flag, u.board.mcu.mcu_flag, u.board.mcu.host_latch, u.board.mcu.host_dout, u.board.mcu.pb, 3'd0};
endmodule

module pll (input refclk, rst, output outclk_0, locked);
	assign outclk_0 = refclk;
	assign locked = 1;
endmodule
