//============================================================================
//  Arcade: Quasar (Zaccaria / Zelco) for MiSTer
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
	"A.QUASAR;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Screen rate,Original 50.5 Hz,55.5 Hz (added);",
	"O[9],Game speed,Circuit diagram,As MAME (added);",
	"O[10],Shorter Picture (added),Off,On;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Forward,Start 1P,Start 2P,Coin A,Coin B,Pause,Service,Tilt;",
	"jn,A,B,Start,R,Select,,L;",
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

// Index 0 program, 254 switches: SW1, SW2, sound board
reg [7:0] dsw0 = 8'h94, dsw1 = 8'hC4, dsw2 = 8'h0B;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254) case (ioctl_addr[26:0])
	0: dsw0 <= ioctl_dout;
	1: dsw1 <= ioctl_dout;
	2: dsw2 <= ioctl_dout;
	default: ;
endcase

wire reset = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;

// Upright: the players take turns at one panel. With the switch at cocktail
// the second one has a panel of his own.
wire        cocktail = dsw2[7];
wire [31:0] joy = joystick_0 | joystick_1;
wire [31:0] j1  = cocktail ? joystick_0 : joy;
wire [31:0] j2  = cocktail ? joystick_1 : 32'd0;
wire  [7:0] in0 = ~{joy[11], joy[12], j1[4], j2[4], joy[8], joy[9], joy[7], joy[6]};
wire  [7:0] in1 = ~{1'b0, j1[5], j2[5], j1[1], j2[1], j1[0], j2[0], cocktail};

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[10];
	if (joy[10] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

// The saved menu settings come after the core has started. Until the game is
// loaded the picture has 55.5 Hz, which every monitor holds.
reg        download_old = 0, loaded = 0;
reg [23:0] settle = 0;
always @(posedge clk_sys) begin
	download_old <= ioctl_download;
	if (download_old & ~ioctl_download & (ioctl_index[7:0] == 0)) settle <= '1;
	else if (settle != 0) settle <= settle - 1'd1;
	if (settle == 1) loaded <= 1;
end
wire fast = status[8] | ~loaded;

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

quasar_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.osd_flip(status[7]), .fast(fast), .short_line(status[10]), .short_blank(status[9]),
	.rom_wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:16]),
	.rom_addr(ioctl_addr[15:0]), .rom_data(ioctl_dout),
	.in0(in0), .in1(in1), .dsw0(dsw0), .dsw1(dsw1), .snd_sw(dsw2[3:0]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.sim_cpu(1'b0), .sim_raster(1'b0), .mame_rules(1'b0),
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

arcade_video #(236, 24) arcade_video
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
