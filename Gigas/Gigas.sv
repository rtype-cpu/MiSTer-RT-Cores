//============================================================================
//  Arcade: Gigas / Free Kick (Nihon System, Sega) for MiSTer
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
	"A.GIGAS;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0H2O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"h1O[11:10],Spinner Speed,Normal,Fast,Faster,Slow;",
	"h1O[12],Spinner Direction,Normal,Reversed;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Start 1P,Start 2P,Coin,Coin 2,Pause;",
	"jn,A,B,Start,R,Select,X,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire        clk_sys;      // 49.152 MHz as compiled, 48 MHz for boards with a 12 MHz crystal
wire        pll_locked;
wire [63:0] reconfig_to_pll, reconfig_from_pll;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.locked(pll_locked),
	.reconfig_to_pll(reconfig_to_pll),
	.reconfig_from_pll(reconfig_from_pll)
);

wire        cfg_waitrequest, cfg_write;
wire  [5:0] cfg_address;
wire [31:0] cfg_data;
pll_cfg pll_cfg
(
	.mgmt_clk(CLK_50M),
	.mgmt_reset(1'b0),
	.mgmt_waitrequest(cfg_waitrequest),
	.mgmt_read(1'b0),
	.mgmt_readdata(),
	.mgmt_write(cfg_write),
	.mgmt_address(cfg_address),
	.mgmt_writedata(cfg_data),
	.reconfig_to_pll(reconfig_to_pll),
	.reconfig_from_pll(reconfig_from_pll)
);

pll_rate pll_rate
(
	.clk(CLK_50M),
	.want_18m(mod[5]),
	.hold(ioctl_download),
	.waitrequest(cfg_waitrequest),
	.write(cfg_write),
	.address(cfg_address),
	.data(cfg_data)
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
wire  [15:0] joystick_l_analog_0, joystick_l_analog_1;
wire   [7:0] paddle_0, paddle_1;
wire   [8:0] spinner_0, spinner_1;
wire  [24:0] ps2_mouse;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),

	.buttons(buttons),
	.status(status),
	.status_menumask({13'd0, wide, has_dial, direct_video}),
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
	.joystick_l_analog_0(joystick_l_analog_0),
	.joystick_l_analog_1(joystick_l_analog_1),
	.paddle_0(paddle_0),
	.paddle_1(paddle_1),
	.spinner_0(spinner_0),
	.spinner_1(spinner_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 1, first byte:
//   1-0  0 Gigas and Omega, 1 Perfect Billiard, 2 Free Kick and Counter Run
//   2    MC-8123 processor
//   3    separate ROM space for opcodes
//   4    Oigas protection
//   5    18.432 MHz crystal
//   6    only two sound chips
//   7    horizontal monitor
reg [7:0] mod = 8'h20;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 1 && !ioctl_addr) mod <= ioctl_dout;

wire [1:0] layout   = mod[1:0];
wire       wide     = mod[7];
wire       has_dial = (layout != 2'd1);

reg [7:0] sw[4] = '{8'hFF, 8'hFF, 8'hFF, 8'hFF};
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:2]) sw[ioctl_addr[1:0]] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0);

wire [31:0] joy = joystick_0 | joystick_1;

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= joy[10];
	if (joy[10] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

reg vblank_old;
always @(posedge clk_sys) vblank_old <= vblank;

wire [7:0] in0, in1, dial;
controls controls
(
	.clk(clk_sys), .frame(vblank & ~vblank_old),
	.has_dial(has_dial), .has_stick(layout != 2'd0), .swap_buttons(layout == 2'd2), .freeze(pause),
	.joy(joy[10:0]),
	.stick_0(joystick_l_analog_0[7:0]), .stick_1(joystick_l_analog_1[7:0]),
	.paddle_0(paddle_0), .paddle_1(paddle_1),
	.spinner_0(spinner_0), .spinner_1(spinner_1), .mouse(ps2_mouse),
	.speed(status[11:10]), .reverse(status[12]),
	.in0(in0), .in1(in1), .dial(dial)
);

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

gigas_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.layout(layout), .encrypted(mod[2]), .split_code(mod[3]), .oigas(mod[4]), .two_chips(mod[6]), .irq_test(15'd0),
	.rom_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:19]),
	.rom_addr(ioctl_addr[18:0]), .rom_data(ioctl_dout),
	.in0(in0), .in1(in1), .dial_0(dial), .dial_1(dial), .dsw1(sw[0]), .dsw2(sw[1]), .dsw3(sw[2]),
	.flip_x(), .flip_y(), .coin_count(),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = wide | status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

arcade_video #(256, 24) arcade_video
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
