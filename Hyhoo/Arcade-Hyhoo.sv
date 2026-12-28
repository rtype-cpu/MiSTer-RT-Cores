//============================================================================
//  Arcade: Hyhoo and Hyhoo 2 (Nichibutsu) for MiSTer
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
	"A.HYHOO;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[15:14],Shorter Picture (added),Off,6%,12%;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"O[8],Blitter Speed (added),Normal,Fast;",
	"O[9],Test Switch,Off,On;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,A,B,C,Start,Start 2P,Coin 1,Coin 2,Pause,Service,Test,Memory Reset;",
	"jn,A,B,X,Start,R,Select,L,Y;",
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
wire         ioctl_upload;
wire   [7:0] ioctl_din;
reg          save = 0;

wire  [31:0] joystick_0, joystick_1, joystick_2, joystick_3;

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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_2(joystick_2),
	.joystick_3(joystick_3)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 battery RAM, 254 switches
reg [7:0] dsw_a = 8'hbc, dsw_b = 8'hff;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) begin
	if (ioctl_addr[0]) dsw_b <= ioctl_dout;
	else               dsw_a <= ioctl_dout;
end

wire ram_ready;
wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | loading | ~ram_ready;

wire [7:0] in0, in1, in2, in_sys;
wire       pause_btn, paused_game;
controls controls
(
	.clk(clk_sys), .leap(1'b0), .paused(paused_game),
	.joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]), .joy_2(joystick_2[15:0]), .joy_3(joystick_3[15:0]), .test(status[9]),
	.in0(in0), .in1(in1), .in2(in2), .in_sys(in_sys), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13]) | ioctl_upload) & ~reset;

// The battery RAM is saved when the menu opens
reg osd_old = 0, changed = 0;
wire nv_changed;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save <= OSD_STATUS & ~osd_old & changed;
	if (ioctl_upload) changed <= 0;
	else if (nv_changed & ~reset) changed <= 1;
end

// The shorter dots are 3 or 4 clocks long, too short for the scan doubler
wire  [1:0] shorter = (status[6:4] != 0 || forced_scandoubler) ? 2'd0 : status[15:14];

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

wire        mem_rd, mem_rd_ok, mem_wr, mem_wr_ok;
wire [20:0] mem_rd_addr;
wire [21:0] mem_wr_addr;
wire [15:0] mem_q;
wire  [7:0] mem_wr_data;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .paused(paused_game), .as_mame(1'b0), .leap(1'b0), .fast_blit(status[8]),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:22]),
	.rom_addr(ioctl_addr[21:0]), .rom_data(ioctl_dout), .rom_wait(ioctl_wait),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:12]),
	.nv_addr(ioctl_addr[11:0]), .nv_din(ioctl_dout), .nv_dout(ioctl_din), .nv_changed(nv_changed),
	.dsw_a(dsw_a), .dsw_b(dsw_b), .in0(in0), .in1(in1), .in2(in2), .in_sys(in_sys),
	.osd_flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(shorter),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio),
	.mem_rd(mem_rd), .mem_rd_addr(mem_rd_addr), .mem_q(mem_q), .mem_rd_ok(mem_rd_ok),
	.mem_wr(mem_wr), .mem_wr_addr(mem_wr_addr), .mem_wr_data(mem_wr_data), .mem_wr_ok(mem_wr_ok)
);

sdram sdram
(
	.clk(clk_sys), .init(~pll_locked), .ready(ram_ready),
	.rd(mem_rd), .rd_addr(mem_rd_addr), .rd_q(mem_q), .rd_ok(mem_rd_ok),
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

arcade_video #(512, 24) arcade_video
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
