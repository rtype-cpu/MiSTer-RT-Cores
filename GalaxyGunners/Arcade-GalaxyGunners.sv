//============================================================================
//  Arcade: Galaxy Gunners (Electronic Devices, 1989) for MiSTer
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
	"A.GALAXYGN;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[8],Picture Rate,59.6 Hz,57.4 Hz (more border);",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Shot,Bomb,Start 1P,Start 2P,Coin 1,Coin 2,Pause;",
	"jn,A,B,Start,X,Select,R,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 48 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr, ioctl_wait;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [15:0] ioctl_index;

wire  [31:0] joystick_0, joystick_1;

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
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches
reg [7:0] dsw1 = 8'hFF, dsw2 = 8'hF9;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) begin
	if (ioctl_addr == 0) dsw1 <= ioctl_dout;
	if (ioctl_addr == 1) dsw2 <= ioctl_dout;
end

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

// Joystick: 0 right, 1 left, 2 down, 3 up, 4 shot, 5 bomb, 6 start 1P, 7 start 2P, 8 coin 1, 9 coin 2, 10 pause.
// The start and coin buttons of the second pad are those of player 2.
reg [10:0] j1, j2;
always @(posedge clk_sys) {j1, j2} <= {joystick_0[10:0], joystick_1[10:0]};
wire [7:0] p1 = ~{j1[5], j1[4], j1[0], j1[1], j1[2], j1[3], j1[6],         j1[8]};
wire [7:0] p2 = ~{j2[5], j2[4], j2[0], j2[1], j2[2], j2[3], |{j1[7], j2[7:6]}, |{j1[9], j2[9:8]}};
wire       pause_btn = j1[10] | j2[10];

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

reg [1:0] lock_r = 0;
always @(posedge clk_sys) lock_r <= {lock_r[0], pll_locked};

// The memory chip starts once more when the ROMs begin to load
reg dl_old = 0, restart = 0;
always @(posedge clk_sys) begin
	dl_old  <= ioctl_download;
	restart <= ioctl_download & ~dl_old & (ioctl_index[7:0] == 0);
end

wire        ce_pix;
wire [14:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

galaxygn_mem game
(
	.clk(clk_sys), .reset(reset), .init(~lock_r[1]), .restart(restart), .pause(pause), .p1(p1), .p2(p2), .dsw1(dsw1), .dsw2(dsw2),
	.long_frame(status[8]), .flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio), .ready(),
	.ioctl_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:22]), .ioctl_addr(ioctl_addr[21:0]), .ioctl_dout(ioctl_dout), .ioctl_wait(ioctl_wait),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH), .SDRAM_nCS(SDRAM_nCS),
	.SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// inverted clock for the memory chip
altddio_out #(
	.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
) sdramclk (
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_sys), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(352, 24) arcade_video
(
	.*,
	.clk_video(clk_sys),
	.RGB_in({rgb[14:10], rgb[14:12], rgb[9:5], rgb[9:7], rgb[4:0], rgb[4:2]}),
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
