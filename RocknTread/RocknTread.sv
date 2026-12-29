//============================================================================
//  Arcade: Jaleco Rock'n Tread, Rock'n Tread 2, Rock'n 3, Rock'n 4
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
	"RocknTread;;",
	"-;",
	"O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"O[1],Orientation (HDMI),Vertical,Horizontal;",
	"O[2],Flip Screen (added),Off,On;",
	"O[14:10],H Position (added),0,+1,+2,+3,+4,+5,+6,+7,+8,+9,+10,+11,+12,-12,-11,-10,-9,-8,-7,-6,-5,-4,-3,-2,-1;",
	"O[16:15],Shorter Picture (added),Off,6%,12%,16%;",
	"O[5:3],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"O[7:6],Stereo Mix,None,25%,50%,Mono;",
	"-;",
	"DIP;",
	"-;",
	"O[8],Save settings,On OSD open,Off;",
	"T[9],Save settings now;",
	"-;",
	"T[0],Reset;",
	"R[0],Reset and close OSD;",
	"J1,Button 1,Button 2,Start,Coin,Service,Test,Pause,Coin 2;",
	"jn,A,B,Start,Select,,,L;",
	"v,0;",
	"V,v",`BUILD_DATE
};

///////////////////////   CLOCKS   ///////////////////////////////

wire clk_ram, clk_sys, clk_sdram, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_ram),     // 96 MHz
	.outclk_1(clk_sys),     // 48 MHz
	.outclk_2(clk_sdram),   // 96 MHz, turned 180 degrees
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

// .mra downloads: 0 program and graphics, 1 board settings, 4 settings
// memory, 254 switches. Index 2, the samples, is written to DDR3 by the HPS
// itself and does not pass here.
//   index 1: byte 0 bit 0 Rock'n Tread 1 memory map, bits 6-4 sound board number
//            byte 1 4 MB sample blocks present
reg [15:0] mod = 16'h0020, dsw = 16'hffff;
reg        loaded = 0, dl_old = 0;
wire       dl_rom = ioctl_download && ioctl_index[7:0] == 0;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 1   && ioctl_addr == 0) mod <= ioctl_dout;
	if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;
	dl_old <= dl_rom;
	if (dl_old && !dl_rom) loaded <= 1;
	if (dl_rom) loaded <= 0;
end
wire nv_we = ioctl_wr && ioctl_index[7:0] == 4 && !ioctl_addr[26:14];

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

wire [15:0] in_players, in_system;
wire        pause;
controls controls
(
	.clk(clk_sys),
	.reset(reset),
	.joy(joystick_0 | joystick_1),
	.ps2_key(ps2_key),
	.players(in_players),
	.system(in_system),
	.pause(pause)
);

///////////////////////   BOARD   ////////////////////////////////

// The menu lists 0 to +12, then -12 to -1.
wire signed [4:0] hpos = (status[14:10] <= 5'd12) ? status[14:10] : (status[14:10] <= 5'd24) ? status[14:10] - 5'd25 : 5'd0;
// For a 15 kHz picture only: the scandoubler takes the lines as the board sends them.
wire [1:0] shorter = (forced_scandoubler || |status[5:3]) ? 2'd0 : status[16:15];

wire        prg_req, prg_ok, fg_req, fg_ok, bg_req, bg_ok, ro_req, ro_ok, sp_req, sp_ok, snd_req, snd_ok;
wire [16:0] prg_ra, fg_ra;
wire [17:0] bg_ra, ro_ra;
wire [18:0] sp_ra;
wire [26:3] snd_ra;
wire [63:0] prg_rd, tile_rd, sp_rd, snd_rd;
wire        ce_pix, hb, vb, hs, vs;
wire  [7:0] r, g, b;

board board
(
	.clk(clk_sys),
	.reset(reset),
	.pause(pause),
	.first(mod[0]),
	.prot(mod[6:4]),
	.in_players(in_players),
	.in_system(in_system),
	.dsw(dsw),
	.flip_osd(status[2]),
	.layer_off(4'd0),
	.hpos(hpos),
	.shorter(shorter),

	.prg_req(prg_req), .prg_ra(prg_ra), .prg_ok(prg_ok), .prg_rd(prg_rd),
	.fg_req(fg_req), .fg_ra(fg_ra), .fg_ok(fg_ok),
	.bg_req(bg_req), .bg_ra(bg_ra), .bg_ok(bg_ok),
	.ro_req(ro_req), .ro_ra(ro_ra), .ro_ok(ro_ok),
	.tile_rd(tile_rd),
	.sp_req(sp_req), .sp_ra(sp_ra), .sp_ok(sp_ok), .sp_rd(sp_rd),
	.snd_req(snd_req), .snd_ra(snd_ra), .snd_ok(snd_ok), .snd_rd(snd_rd),

	.nv_a(ioctl_addr[13:1]), .nv_we(nv_we), .nv_d(ioctl_dout), .nv_q(nv_q),
	.nv_dirty(nv_dirty),

	.ce_pix(ce_pix), .hb(hb), .vb(vb), .hs(hs), .vs(vs), .r(r), .g(g), .b(b),
	.left(AUDIO_L), .right(AUDIO_R),
	.late(), .dbg_words(), .dbg_addr(), .dbg_halted()
);
assign AUDIO_S   = 1;
assign AUDIO_MIX = status[7:6];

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
	.fg_req(fg_req), .fg_ra(fg_ra), .fg_ok(fg_ok),
	.bg_req(bg_req), .bg_ra(bg_ra), .bg_ok(bg_ok),
	.ro_req(ro_req), .ro_ra(ro_ra), .ro_ok(ro_ok),
	.tile_rd(tile_rd),
	.sp_req(sp_req), .sp_ra(sp_ra), .sp_ok(sp_ok), .sp_rd(sp_rd),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_BA(SDRAM_BA), .SDRAM_nCS(SDRAM_nCS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_nRAS(SDRAM_nRAS),
	.SDRAM_nCAS(SDRAM_nCAS), .SDRAM_CKE(SDRAM_CKE)
);

wire [28:0] rot_addr;
wire [63:0] rot_din;
wire  [7:0] rot_be;
wire        rot_we;
assign DDRAM_CLK = clk_sys;
ddr_share ddr_share
(
	.clk(clk_sys),
	.reset(~pll_locked),
	.snd_req(snd_req), .snd_ra(snd_ra), .snd_blocks(mod[12:8]), .snd_ok(snd_ok), .snd_rd(snd_rd),
	.r_addr(rot_addr), .r_din(rot_din), .r_be(rot_be), .r_we(rot_we),
	.DDRAM_BUSY(DDRAM_BUSY), .DDRAM_BURSTCNT(DDRAM_BURSTCNT), .DDRAM_ADDR(DDRAM_ADDR),
	.DDRAM_DOUT(DDRAM_DOUT), .DDRAM_DOUT_READY(DDRAM_DOUT_READY), .DDRAM_RD(DDRAM_RD),
	.DDRAM_DIN(DDRAM_DIN), .DDRAM_BE(DDRAM_BE), .DDRAM_WE(DDRAM_WE)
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
	.DDRAM_CLK(), .DDRAM_BUSY(1'b0), .DDRAM_BURSTCNT(), .DDRAM_ADDR(rot_addr),
	.DDRAM_DIN(rot_din), .DDRAM_BE(rot_be), .DDRAM_WE(rot_we), .DDRAM_RD()
);

endmodule
