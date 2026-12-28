//============================================================================
//  Arcade: Midway / Taito Super Speed Race for MiSTer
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
	"A.SUPERSPEEDRACE;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Score and Time Display,On,Off;",
	"O[9],Colors,Board,MAME;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[15:14],Shorter Picture (added),Off,6%,12%;",
	"P2,Steering and Gear;",
	"P2O[25:24],Steering Speed,Normal,Slow,Fast,Very Fast;",
	"P2O[26],Steering Direction,Normal,Reversed;",
	"P2O[27],Analog Stick,Turns the Wheel,Is the Wheel;",
	"P2O[28],Gear after Reset,Low,High;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Gas,Shift,Low Gear,High Gear,Coin,Tilt,Pause;",
	"jn,A,B,X,Y,Select,,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 57.272727 MHz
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

wire  [31:0] joystick_0, joystick_1;
wire  [15:0] stick_l0, stick_r0, stick_l1, stick_r1;
wire   [7:0] paddle_0;
wire   [8:0] spinner_0;
wire  [24:0] ps2_mouse;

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
	.joystick_1(joystick_1),
	.joystick_l_analog_0(stick_l0),
	.joystick_r_analog_0(stick_r0),
	.joystick_l_analog_1(stick_l1),
	.joystick_r_analog_1(stick_r1),
	.paddle_0(paddle_0),
	.spinner_0(spinner_0),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 254 switches
reg [7:0] dsw = 8'h28;
reg       dsw_wr = 0;
always @(posedge clk_sys) begin
	dsw_wr <= ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:0];
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:0]) dsw <= ioctl_dout;
end

// the program looks at the Service Mode switches only when it starts, so a change of them starts it again
reg [2:0] mode_old = 3'd1;
reg [9:0] mode_reset = 0;
always @(posedge clk_sys) begin
	if (|mode_reset) mode_reset <= mode_reset - 1'd1;
	if (dsw_wr) begin
		mode_old <= dsw[7:5];
		if (mode_old != dsw[7:5]) mode_reset <= '1;
	end
end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (|mode_reset) | (ioctl_download && ioctl_index[7:0] == 0);

wire [31:0] joy = joystick_0 | joystick_1 | {26'd0, ps2_mouse[1], ps2_mouse[0], 4'd0};
wire        pause_btn = joy[10];
reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        frame_tick;
wire  [5:0] wheel_code;
wire  [4:0] pedal_code;
wire        gear;
controls controls
(
	.clk(clk_sys), .reset(reset), .tick(frame_tick),
	.joy(joy), .stick_l(|stick_l0 ? stick_l0 : stick_l1), .stick_r(|stick_r0 ? stick_r0 : stick_r1),
	.paddle(paddle_0), .spinner(spinner_0), .mouse(ps2_mouse),
	.stick_direct(status[27]), .steer_speed(status[25:24]), .steer_rev(status[26]), .start_high(status[28]),
	.wheel_code(wheel_code), .pedal_code(pedal_code), .gear(gear)
);

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .as_mame(1'b0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:14]),
	.rom_addr(ioctl_addr[13:0]), .rom_data(ioctl_dout),
	.dsw(dsw), .wheel_code(wheel_code), .pedal_code(pedal_code), .gear(gear), .coin(joy[8]), .tilt(joy[9]),
	.panel_on(~status[8]), .flip(status[7]), .pastel(status[9]), .h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(status[15:14]),
	.frame_tick(frame_tick), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(423, 24) arcade_video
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
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
