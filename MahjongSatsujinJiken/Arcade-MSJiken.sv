//============================================================================
//  Arcade: Mahjong Satsujin Jiken and Telephone Mahjong (Nichibutsu) for MiSTer
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 3 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;

assign VGA_F1         = 0;
assign VGA_SCALER     = 0;
assign VGA_DISABLE    = 0;
assign HDMI_FREEZE    = 0;
assign HDMI_BLACKOUT  = 0;
assign HDMI_BOB_DEINT = 0;
assign FB_FORCE_BLANK = 0;

assign LED_USER  = ioctl_download;
assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;
assign AUDIO_MIX = 0;

`include "build_id.v"
localparam CONF_STR = {
	"A.MSJIKEN;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[15:14],Shorter Picture (added),Off,6%,12%;",
	"P1O[24],Narrow Picture (added),Off,On;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"O[8],Blitter Speed (added),Normal,Fast;",
	"-;",
	"O[9],Test Switch,Off,On;",
	"T[10],Credit Clear;",
	"T[11],Memory Reset;",
	"T[12],Analyzer;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1 / Tile,Button 2,Pon,Chi,Kan,Reach,Ron,Start 1P,Coin,Start 2P,Pause,Service,Test,Credit Clear,Memory Reset,Analyzer;",
	"jn,A,B,X,Y,L,R,R2,Start,Select,L2,R3;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 40 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download;
wire         ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [15:0] ioctl_index;

wire         ioctl_wait;

wire  [31:0] joystick_0, joystick_1;
wire  [10:0] ps2_key;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({15'd0, direct_video}),
	.forced_scandoubler(forced_scandoubler),
	.direct_video(direct_video),
	.video_rotated(video_rotated),
	.gamma_bus(gamma_bus),

	.ioctl_download(ioctl_download),
	.ioctl_wr(ioctl_wr),
	.ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout),
	.ioctl_index(ioctl_index),
	.ioctl_wait(ioctl_wait),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),

	.ps2_key(ps2_key)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 1 which game, 254 switches
reg [7:0] dsw = 8'h9f;
reg       telephone = 0;
always @(posedge clk_sys) if (ioctl_wr && !ioctl_addr[26:0]) begin
	if (ioctl_index[7:0] == 254) dsw <= ioctl_dout;
	if (ioctl_index[7:0] == 1)   telephone <= ioctl_dout[0];
end

wire ram_ready;
wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 1);
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | loading | ~ram_ready;

// The buttons in the menu give 0.2 s
wire      paused_game;
reg [2:0] held = 0, t_old = 0;
reg [22:0] hold_cnt = 0;
always @(posedge clk_sys) begin
	t_old <= status[12:10];
	if (paused_game) begin end          // the menu stops the game: they wait until it goes on
	else if (hold_cnt != 0) hold_cnt <= hold_cnt - 1'd1; else held <= 0;
	if (t_old != status[12:10]) begin held <= t_old ^ status[12:10]; hold_cnt <= '1; end
	if (reset) held <= 0;
end

wire [29:0] panel1, panel2;
wire  [5:0] stick;
wire        stick_start;
wire  [7:2] in_sys;
wire  [3:0] mark1, mark2;
wire        pause;
controls controls
(
	.clk(clk_sys), .joy_0(joystick_0), .joy_1(joystick_1), .ps2_key(ps2_key), .paused(paused_game),
	.choose(telephone | dsw[7]), .test(status[9]), .credit_clear(held[0]), .memory_reset(held[1]), .analyzer(held[2]),
	.panel1(panel1), .panel2(panel2), .stick(stick), .stick_start(stick_start), .in_sys(in_sys),
	.mark1(mark1), .mark2(mark2), .reset(reset), .osd_stop(OSD_STATUS & ~status[13]), .pause(pause)
);

wire        ce_pix;
wire [11:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

wire        mem_rd, mem_rd_ok, mem_wr, mem_wr_ok;
wire [20:0] mem_rd_addr;
wire [21:0] mem_wr_addr;
wire [15:0] mem_q;
wire  [7:0] mem_wr_data;

wire        mem_urgent;

// The shorter dots are 3 or 4 clocks long, too short for the scan doubler
wire  [1:0] shorter = (status[6:4] != 0 || forced_scandoubler) ? 2'd0 : status[15:14];
wire        narrow  = status[6:4] == 0 && !forced_scandoubler && status[24];

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .paused(paused_game), .telephone(telephone), .as_mame(1'b0), .leap(1'b0), .fast_blit(status[8]),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:21]),
	.rom_addr(ioctl_addr[20:0]), .rom_data(ioctl_dout), .rom_wait(ioctl_wait),
	.dsw(dsw), .panel1(panel1), .panel2(panel2), .stick(stick), .stick_start(stick_start), .in_sys(in_sys),
	.osd_flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(shorter), .narrow(narrow),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio),
	.mark(mark1 != 15 ? mark1 : mark2),
	.mem_rd(mem_rd), .mem_urgent(mem_urgent), .mem_rd_addr(mem_rd_addr), .mem_q(mem_q), .mem_rd_ok(mem_rd_ok),
	.mem_wr(mem_wr), .mem_wr_addr(mem_wr_addr), .mem_wr_data(mem_wr_data), .mem_wr_ok(mem_wr_ok)
);

sdram sdram
(
	.clk(clk_sys), .init(~pll_locked), .ready(ram_ready),
	.rd(mem_rd), .urgent(mem_urgent), .rd_addr(mem_rd_addr), .rd_q(mem_q), .rd_ok(mem_rd_ok),
	.wr(mem_wr), .wr_addr(mem_wr_addr), .wr_data(mem_wr_data), .wr_ok(mem_wr_ok),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// inverted clock for the chip
altddio_out #(.intended_device_family("Cyclone V"), .lpm_type("altddio_out"), .width(1)) sdram_clk
(
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_sys), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0), .oe_out()
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(512, 12) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in(rgb),
	.HBlank(hblank),
	.VBlank(vblank),
	.HSync(hsync),
	.VSync(vsync),
	.fx(status[6:4])
);

wire no_rotate  = horizontal;
wire rotate_ccw = 0;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
