//============================================================================
//  Arcade: Cat'n Mouse (Zaccaria, 1982) for MiSTer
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
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;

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
	"A.CATNMOUSE;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Screen rate,Original 50.5 Hz,55.5 Hz (added);",
	"O[9],Shorter Picture (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin A,Coin B,Coin C,Service,Tilt,Pause;",
	"jn,A,Start,R,Select,,,,,L;",
	"V,v",`BUILD_DATE
};

////////////////////   HPS   //////////////////////

wire         clk_sys, pll_locked;

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr;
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
	.joystick_0(joystick_0),
	.joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches
reg [7:0] sw1 = 8'h90, sw2 = 8'hCF;
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) begin
		if (ioctl_addr[0]) sw2 <= ioctl_dout;
		else               sw1 <= ioctl_dout;
	end
end

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

wire [31:0] joy = joystick_0 | joystick_1;

// The upright cabinet: the players take turns at the same controls. The program
// also reads up and down but does not use them.
//   4 fire, 5 and 6 start, 7 coin A, 8 coin B, 9 coin C, 10 service, 11 tilt, 12 pause
wire [7:0] row0 = ~{1'b0, joy[4], 2'b00, joy[9], joy[8], joy[6], joy[5]};
wire [7:0] row1 = ~{joy[11], joy[7], joy[10], 1'b0, 1'b0, joy[4], 2'b00};
wire [7:0] row2 = ~{2{joy[2], joy[3], joy[0], joy[1]}};

// The saved settings arrive some time after the start of the core. Until the
// ROMs are there and half a second longer the screen rate is 55.5 Hz, so that
// a CRT that can't hold 50 Hz never gets it.
reg        rom_seen = 0, fast = 1;
reg [24:0] fast_wait = 0;
always @(posedge clk_sys) begin
	if (ioctl_download && ioctl_index[7:0] == 0) rom_seen <= 1;
	if (ioctl_download || !rom_seen) fast_wait <= 0;
	else if (!(&fast_wait)) fast_wait <= fast_wait + 1'd1;
	if (&fast_wait) fast <= status[8];
end

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[12];
	if (joy[12] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

catnmouse_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.osd_flip(status[7]), .fast(fast), .short_pic(status[9]),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:16]),
	.rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.row0(row0), .row1(row1), .row2(row2), .sw1(sw1), .sw2(sw2),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.sim_cpu(1'b0), .sim_raster(1'b0), .sim_sense(1'b0), .sim_irq(1'b0),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   CLOCK   ////////////////////

pll pll
(
	.refclk(CLK_50M),
	.rst(1'b0),
	.outclk_0(clk_sys),      // 57.27 MHz
	.locked(pll_locked)
);

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(244, 24) arcade_video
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
