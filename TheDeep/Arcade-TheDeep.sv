//============================================================================
//  Arcade: The Deep / Run Deep for MiSTer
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
	"A.THEDEEP;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,2,4,6,8,10,12,14,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Drop Left,Drop Right,Start 1P,Start 2P,Coin 1,Pause,Coin 2,Service;",
	"jn,A,B,Start,R,Select,L,X,Y;",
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
wire         ioctl_wait;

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
reg [7:0] dsw[0:1];
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:1]) dsw[ioctl_addr[0]] <= ioctl_dout;

// long enough to clear the picture memories
wire       reset_in = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;
reg [16:0] reset_cnt = '1;
wire       reset = |reset_cnt;
always @(posedge clk_sys) begin
	if (reset_in) reset_cnt <= '1;
	else if (reset) reset_cnt <= reset_cnt - 1'd1;
end

wire [7:0] p1, p2;
wire [2:0] coins;
wire       pause_btn;
controls controls
(
	.clk(clk_sys), .reset(reset), .joy_0(joystick_0[11:0]), .joy_1(joystick_1[11:0]),
	.p1(p1), .p2(p2), .coins(coins), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        rom_wr, gfx_wr, gfx_hi;
wire [17:0] rom_a, gfx_a;
loader loader
(
	.wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:20]), .addr(ioctl_addr[19:0]),
	.rom_wr(rom_wr), .rom_a(rom_a), .gfx_wr(gfx_wr), .gfx_a(gfx_a), .gfx_hi(gfx_hi)
);

wire [15:0] bg_a, obj_a;
wire        bg_rd, bg_ok, obj_rd, obj_ok;
wire [31:0] bg_q, obj_q;
wire [15:0] dq_out;
wire        dq_oe;
assign SDRAM_DQ = dq_oe ? dq_out : 16'hZZZZ;
sdram sdram
(
	.clk(clk_sys),
	.SDRAM_A(SDRAM_A), .dq_out(dq_out), .dq_oe(dq_oe), .dq_in(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nWE(SDRAM_nWE), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCS(SDRAM_nCS), .SDRAM_BA(SDRAM_BA), .SDRAM_CKE(SDRAM_CKE),
	.bg_rd(bg_rd), .bg_a(bg_a), .bg_ok(bg_ok), .bg_q(bg_q), .obj_rd(obj_rd), .obj_a(obj_a), .obj_ok(obj_ok), .obj_q(obj_q),
	.wr(gfx_wr), .wr_a(gfx_a), .wr_hi(gfx_hi), .wr_d(ioctl_dout), .busy(ioctl_wait)
);

// the clock the other way round
altddio_out
#(
	.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
)
sdram_clk
(
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_sys), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(rom_wr), .rom_addr(rom_a), .rom_data(ioctl_dout),
	.bgrom_a(bg_a), .bgrom_rd(bg_rd), .bgrom_ok(bg_ok), .bgrom_q(bg_q),
	.objrom_a(obj_a), .objrom_rd(obj_rd), .objrom_ok(obj_ok), .objrom_q(obj_q),
	.p1(p1), .p2(p2), .coins(coins), .dsw1(dsw[0]), .dsw2(dsw[1]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .flip(),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 1;

////////////////////   CLOCK   ////////////////////

pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 48 MHz
	.locked(pll_locked)
);

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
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
