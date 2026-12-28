//============================================================================
//  Arcade: Redline Racer, 2 players (Cinematronics / Leland) for MiSTer
//
//  Copyright (C) 2026 rtype-cpu
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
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
	"A.REDLIN2P;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Settings;",
	"P1O[16:13],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[20:17],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1-;",
	"P1-,16.9 kHz needs a monitor made for it;",
	"P1O[21],Picture Rate,15.7 kHz 60 Hz,16.9 kHz 66 Hz;",
	"-;",
	"O[9:8],Pad Steering,Normal,Slow,Fast;",
	"O[11:10],Mouse and Spinner,1x,1/2x,2x,4x;",
	"-;",
	"O[12],Pause in this menu,On,Off;",
	"-;",
	"R[23],Restart into Service Menu;",
	"R[0],Reset;",
	"J1,Gas,Start,Coin,Service,Pause;",
	"jn,A,Start,Select,-,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 57.27 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_upload, ioctl_wr, ioctl_wait;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
wire  [15:0] ioctl_index;
reg          save = 0;

wire  [31:0] joystick_0, joystick_1;
wire  [15:0] analog_0, analog_1, right_0, right_1;
wire   [8:0] spinner_0, spinner_1;
wire   [7:0] paddle_0, paddle_1;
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
	.ioctl_wait(ioctl_wait),
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(save),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),

	.joystick_0(joystick_0),
	.joystick_1(joystick_1),
	.joystick_l_analog_0(analog_0),
	.joystick_l_analog_1(analog_1),
	.joystick_r_analog_0(right_0),
	.joystick_r_analog_1(right_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.paddle_0(paddle_0),
	.paddle_1(paddle_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 what the board keeps without power
wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
reg  reset = 1;
always @(posedge clk_sys) reset <= RESET | status[0] | status[23] | buttons[1] | ~pll_locked | loading;

wire       pause_btn = joystick_0[8] | joystick_1[8];
reg        paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[12]) | ioctl_upload) & ~reset;

// The program looks at the service switch once after power on, so this holds it for two seconds.
reg [26:0] svc = 0;
always @(posedge clk_sys) if (status[23]) svc <= '1; else if (svc != 0 & ~pause) svc <= svc - 1'd1;

// What the game stored is saved when the menu opens.
reg  osd_old = 0, changed = 0;
wire nv_changed;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS;
	save    <= OSD_STATUS & ~osd_old & changed;
	if (ioctl_upload) changed <= 0;
	else if (nv_changed & ~reset) changed <= 1;
end

wire       frame, start1, start2, service, coin1, coin2;
wire [2:0] gas1, gas2;
wire [7:0] wheel1, wheel2;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(frame & ~pause),
	.joy0(joystick_0[7:0]), .joy1(joystick_1[7:0]), .ana0(analog_0), .ana1(analog_1), .pedal0(right_0), .pedal1(right_1),
	.mouse(ps2_mouse), .spin0(spinner_0), .spin1(spinner_1), .pad0(paddle_0), .pad1(paddle_1),
	.pad_speed(status[9:8]), .ball_speed(status[11:10]),
	.gas1(gas1), .gas2(gas2), .wheel1(wheel1), .wheel2(wheel2),
	.start1(start1), .start2(start2), .service(service), .coin1(coin1), .coin2(coin2)
);

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;
game_mem game
(
	.clk(clk_sys), .reset(reset), .pause(pause), .as_mame(1'b0), .locked(pll_locked), .load(ioctl_download && ioctl_index[7:0] == 0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:20]), .rom_addr(ioctl_addr[19:0]), .rom_data(ioctl_dout), .rom_wait(ioctl_wait),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && ioctl_addr < 27'd16512), .nv_addr(ioctl_addr[14:0]), .nv_data(ioctl_dout), .nv_q(ioctl_din), .nv_changed(nv_changed),
	.start1(start1), .start2(start2), .coin1(coin1), .coin2(coin2), .service(service | svc != 0), .gas1(gas1), .gas2(gas2), .wheel1(wheel1), .wheel2(wheel2), .px_end(frame),
	.original(status[21]), .flip(status[7]), .h_adj(status[16:13]), .v_adj(status[20:17]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio),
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

arcade_video #(320, 24) arcade_video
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

// made for a monitor turned counter-clockwise
wire no_rotate  = horizontal;
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
