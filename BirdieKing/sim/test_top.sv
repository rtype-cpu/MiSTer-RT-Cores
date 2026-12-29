// Test bench for the core's top level: the real emu, hps_io and controls. Main's side of HPS_BUS comes from
// test_top.cpp. The board is replaced by one that only shows what arrives at its pins.
//
// SPDX-License-Identifier: GPL-3.0-or-later

module test_top
(
	input         clk,
	input  [15:0] din,
	input         strobe, uio, fio,
	input         osd, hard_reset, vblank_in,
	output [15:0] dout,
	output        arx_wide
);
	wire [45:0] bus;
	assign bus[31:16] = din;
	assign {bus[35], bus[34], bus[33]} = {fio, uio, strobe};
	assign bus[45:38] = 0;
	assign dout = bus[15:0];
	wire [12:0] arx, ary;
	assign arx_wide = arx > ary;
	assign u.board.vb = vblank_in;
	emu u (.CLK_50M(clk), .RESET(hard_reset), .HPS_BUS(bus), .OSD_STATUS(osd), .VIDEO_ARX(arx), .VIDEO_ARY(ary),
		.HDMI_WIDTH(12'd1920), .HDMI_HEIGHT(12'd1080));
endmodule

module pll (input refclk, rst, output outclk_0, locked);
	assign outclk_0 = refclk;
	assign locked = 1;
endmodule

module birdieking_board
(
	input clk, reset, pause, output stop, input game3, rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input [7:0] in0 /*verilator public_flat_rd*/, in1 /*verilator public_flat_rd*/,
	input [7:0] dsw_a /*verilator public_flat_rd*/, dsw_b /*verilator public_flat_rd*/, dsw_c /*verilator public_flat_rd*/,
	input [7:0] track_x0, track_y0, track_x1, track_y1, input sound_raw, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio
);
	wire vb;
	assign vblank = vb;
	assign stop = pause;
	assign {ce_pix, rgb, hblank, hsync, vsync, audio} = 0;
	reg [31:0] pins[6] /*verilator public_flat_rd*/;
	reg  [7:0] rom[131072] /*verilator public_flat_rd*/;
	reg [31:0] rom_count /*verilator public_flat_rd*/ = 0;
	always @(posedge clk) begin
		pins[0] <= {dsw_c, dsw_b, dsw_a, in0};
		pins[1] <= {21'd0, sound_raw, game3, pause, in1};
		pins[2] <= {track_y1, track_x1, track_y0, track_x0};
		pins[3] <= {31'd0, reset};
		pins[4] <= {24'd0, v_adj, h_adj};
		pins[5] <= {29'd0, 3'd0};
		if (rom_wr) begin rom[rom_addr] <= rom_data; rom_count <= rom_count + 1; end
	end
endmodule

module arcade_video #(parameter WIDTH=320, DW=8, GAMMA=1)
(
	input clk_video, ce_pix, input [DW-1:0] RGB_in, input HBlank, VBlank, HSync, VSync,
	output CLK_VIDEO, CE_PIXEL, output [7:0] VGA_R, VGA_G, VGA_B, output VGA_HS, VGA_VS, VGA_DE, output [1:0] VGA_SL,
	input [2:0] fx, input forced_scandoubler, inout [21:0] gamma_bus
);
	assign {CLK_VIDEO, CE_PIXEL, VGA_R, VGA_G, VGA_B, VGA_HS, VGA_VS, VGA_DE, VGA_SL} = 0;
endmodule

module screen_rotate
(
	input CLK_VIDEO, CE_PIXEL, input [7:0] VGA_R, VGA_G, VGA_B, input VGA_HS, VGA_VS, VGA_DE, input rotate_ccw, no_rotate, flip,
	output video_rotated, FB_EN, output [4:0] FB_FORMAT, output [11:0] FB_WIDTH, FB_HEIGHT, output [31:0] FB_BASE, output [13:0] FB_STRIDE,
	input FB_VBL, FB_LL, output DDRAM_CLK, input DDRAM_BUSY, output [7:0] DDRAM_BURSTCNT, output [28:0] DDRAM_ADDR,
	output [63:0] DDRAM_DIN, output [7:0] DDRAM_BE, output DDRAM_WE, DDRAM_RD
);
	wire ccw /*verilator public_flat_rd*/ = rotate_ccw;
	assign {video_rotated, FB_EN, FB_FORMAT, FB_WIDTH, FB_HEIGHT, FB_BASE, FB_STRIDE, DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_WE, DDRAM_RD} = 0;
endmodule
