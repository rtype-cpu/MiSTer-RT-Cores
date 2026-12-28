//============================================================================
//  Arcade: Excellent System Grand Cross, Power Flipper Pinball Shooting
//
//  This program is free software: you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the
//  Free Software Foundation, either version 3 of the License, or (at your
//  option) any later version. See LICENSE; the parts and their authors are
//  listed in README.md.
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;

assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;
assign FB_FORCE_BLANK = 0;

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign LED_USER  = ioctl_download;
assign BUTTONS   = 0;

`include "build_id.v"
localparam CONF_STR = {
	"GrandCross;;",
	"-;",
	"O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"O[1],Orientation (HDMI),Vertical,Horizontal;",
	"O[5:3],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[13:10],H Position (added),0,+2,+4,+6,+8,+10,+12,+14,-16,-14,-12,-10,-8,-6,-4,-2;",
	"-;",
	"DIP;",
	"-;",
	"O[8],Save settings,On OSD open,Off;",
	"T[9],Save settings now;",
	"-;",
	"T[0],Reset;",
	"R[0],Reset and close OSD;",
	"J1,Flipper 1 Left,Flipper 1 Right,Flipper 2 Left,Flipper 2 Right,Item Left,Item Right,Tilt Left,Tilt Right,Start 1,Start 2,Coin 1,Service,Pause,Coin 2;",
	"jn,L,R,X,A,Y,B,,,Start,,Select,,,;",
	"v,0;",
	"V,v",`BUILD_DATE
};

///////////////////////   CLOCKS   ///////////////////////////////

wire clk_ram, clk_sys, clk_sdram, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_ram),     // 100.227 MHz
	.outclk_1(clk_sys),     // 50.114 MHz
	.outclk_2(clk_sdram),   // 100.227 MHz, turned 180 degrees
	.locked(pll_locked)
);
assign SDRAM_CLK = clk_sdram;

///////////////////////   HPS   //////////////////////////////////

wire         forced_scandoubler, direct_video;
wire   [1:0] buttons;
wire [127:0] status;
wire  [10:0] ps2_key;
wire  [31:0] joystick_0, joystick_1;
wire  [21:0] gamma_bus;
wire         ioctl_download, ioctl_wr, ioctl_upload;
wire  [15:0] ioctl_index, ioctl_dout, nv_q;
wire  [26:0] ioctl_addr;
wire         dl_busy;
reg          nv_save = 0;

hps_io #(.CONF_STR(CONF_STR), .WIDE(1)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(gamma_bus),
	.direct_video(direct_video),
	.forced_scandoubler(forced_scandoubler),

	.buttons(buttons),
	.status(status),
	.status_menumask({15'd0, direct_video}),

	.ioctl_download(ioctl_download),
	.ioctl_index(ioctl_index),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_wait(dl_busy),
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(nv_save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(nv_q),
	.ioctl_rd(),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.ps2_key(ps2_key)
);

// .mra downloads: 0 all ROMs, 4 settings memory, 254 switches
reg [15:0] dsw = 16'hffff;
reg        loaded = 0, dl_old = 0;
wire       dl_rom = ioctl_download && ioctl_index[7:0] == 0;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;
	dl_old <= dl_rom;
	if (dl_old && !dl_rom) loaded <= 1;
	if (dl_rom) loaded <= 0;
end
wire nv_we = ioctl_wr && ioctl_index[7:0] == 4 && !ioctl_addr[26:7];

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~loaded | ~pll_locked;

// The HPS reads the settings memory back into the .mra's nvram file.
wire nv_dirty;
reg  dirty = 0, osd_old = 0, now_old = 0;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	now_old <= status[9];
	nv_save <= 0;
	if (nv_dirty) dirty <= 1;
	if ((OSD_STATUS && !osd_old && dirty && !status[8]) || (status[9] && !now_old)) begin
		nv_save <= 1;
		dirty   <= 0;
	end
	if (reset && !loaded) dirty <= 0;
end

///////////////////////   CONTROLS   /////////////////////////////

wire [15:0] in0, in1;
wire        pause, paused;
controls controls
(
	.clk(clk_sys),
	.reset(reset),
	.paused(paused),
	.joy0(joystick_0),
	.joy1(joystick_1),
	.ps2_key(ps2_key),
	.in0(in0),
	.in1(in1),
	.pause(pause)
);

///////////////////////   BOARD   ////////////////////////////////

wire        prg_req, prg_ok, b0_req, b0_ok, b0_bank, b1_req, b1_ok, b1_bank, fg_req, fg_ok, sp_req, sp_ok, snd_req, snd_ok;
wire [17:0] prg_ra, sp_ra;
wire [15:0] b0_ra, b1_ra;
wire [13:0] fg_ra;
wire [18:0] snd_ra;
wire [63:0] prg_rd, tile_rd, sp_rd;
wire        ce_pix, hb, vb, hs, vs;
wire  [7:0] r, g, b;
wire [15:0] audio;

board board
(
	.clk(clk_sys),
	.clk2x(clk_ram),
	.reset(reset),
	.pause(pause), .paused(paused),
	.in0(in0), .in1(in1), .dsw(dsw),
	.hpos(status[13:10]),

	.prg_req(prg_req), .prg_ra(prg_ra), .prg_ok(prg_ok), .prg_rd(prg_rd),
	.b0_req(b0_req), .b0_bank(b0_bank), .b0_ra(b0_ra), .b0_ok(b0_ok),
	.b1_req(b1_req), .b1_bank(b1_bank), .b1_ra(b1_ra), .b1_ok(b1_ok),
	.fg_req(fg_req), .fg_ra(fg_ra), .fg_ok(fg_ok), .tile_rd(tile_rd),
	.sp_req(sp_req), .sp_ra(sp_ra), .sp_ok(sp_ok), .sp_rd(sp_rd),
	.snd_req(snd_req), .snd_ra(snd_ra), .snd_ok(snd_ok), .snd_rd(tile_rd),

	.nv_a(ioctl_addr[6:1]), .nv_we(nv_we), .nv_d(ioctl_dout), .nv_q(nv_q),
	.nv_changed(nv_dirty),

	.ce_pix(ce_pix), .hb(hb), .vb(vb), .hs(hs), .vs(vs), .r(r), .g(g), .b(b),
	.audio(audio),
	.late(), .dbg_words(), .dbg_addr(), .dbg_halted(), .dbg_wdog(), .dbg_we(), .dbg_d()
);
assign AUDIO_L   = audio;
assign AUDIO_R   = audio;
assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

///////////////////////   MEMORY   ///////////////////////////////

mem mem
(
	.clk(clk_sys),
	.clk2x(clk_ram),
	.init(~pll_locked),
	.dl_we(ioctl_wr && dl_rom && !ioctl_addr[26:24]),
	.dl_addr(ioctl_addr[23:0]),
	.dl_data(ioctl_dout),
	.dl_busy(dl_busy),
	.prg_req(prg_req), .prg_ra(prg_ra), .prg_ok(prg_ok), .prg_rd(prg_rd),
	.b0_req(b0_req), .b0_bank(b0_bank), .b0_ra(b0_ra), .b0_ok(b0_ok),
	.b1_req(b1_req), .b1_bank(b1_bank), .b1_ra(b1_ra), .b1_ok(b1_ok),
	.fg_req(fg_req), .fg_ra(fg_ra), .fg_ok(fg_ok), .tile_rd(tile_rd),
	.sp_req(sp_req), .sp_ra(sp_ra), .sp_ok(sp_ok), .sp_rd(sp_rd),
	.snd_req(snd_req), .snd_ra(snd_ra), .snd_ok(snd_ok),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_BA(SDRAM_BA), .SDRAM_nCS(SDRAM_nCS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_nRAS(SDRAM_nRAS),
	.SDRAM_nCAS(SDRAM_nCAS), .SDRAM_CKE(SDRAM_CKE)
);

///////////////////////   VIDEO   ////////////////////////////////

// The monitor stands on its side; the picture is turned for HDMI only.
wire       no_rotate = status[1] | direct_video;
wire [1:0] ar = status[122:121];
assign VIDEO_ARX = (!ar) ? (no_rotate ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (no_rotate ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(320, 24) arcade_video
(
	.clk_video(clk_sys),
	.ce_pix(ce_pix),
	.RGB_in({r, g, b}),
	.HBlank(hb),
	.VBlank(vb),
	.HSync(hs),
	.VSync(vs),
	.CLK_VIDEO(CLK_VIDEO), .CE_PIXEL(CE_PIXEL),
	.VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
	.VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .VGA_DE(VGA_DE), .VGA_SL(VGA_SL),
	.fx(status[5:3]),
	.forced_scandoubler(forced_scandoubler),
	.gamma_bus(gamma_bus)
);

screen_rotate screen_rotate
(
	.CLK_VIDEO(CLK_VIDEO), .CE_PIXEL(CE_PIXEL),
	.VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
	.VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .VGA_DE(VGA_DE),
	.rotate_ccw(1'b1),
	.no_rotate(no_rotate),
	.flip(1'b0),
	.video_rotated(),
	.FB_EN(FB_EN), .FB_FORMAT(FB_FORMAT), .FB_WIDTH(FB_WIDTH), .FB_HEIGHT(FB_HEIGHT),
	.FB_BASE(FB_BASE), .FB_STRIDE(FB_STRIDE), .FB_VBL(FB_VBL), .FB_LL(FB_LL),
	.DDRAM_CLK(DDRAM_CLK), .DDRAM_BUSY(DDRAM_BUSY), .DDRAM_BURSTCNT(DDRAM_BURSTCNT), .DDRAM_ADDR(DDRAM_ADDR),
	.DDRAM_DIN(DDRAM_DIN), .DDRAM_BE(DDRAM_BE), .DDRAM_WE(DDRAM_WE), .DDRAM_RD(DDRAM_RD)
);

endmodule
