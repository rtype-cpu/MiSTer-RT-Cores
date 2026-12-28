//============================================================================
//  Arcade: Lady Frog for MiSTer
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
	"A.LADYFROG;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[14],Flip Screen (added),Off,On;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Start 1P,Start 2P,Coin,Pause;",
	"jn,A,Start,R,Select,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;      // 48 MHz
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

// Index 0 ROMs, 1 game (1 = Lady Frog, 0 = Touche Me), 254 switches
reg [7:0] dsw1 = 8'hDA, dsw2 = 8'hF5;
reg       spr_high = 1;
always @(posedge clk_sys) if (ioctl_wr) begin
	if (ioctl_index[7:0] == 254 && ioctl_addr[26:0] == 0) dsw1 <= ioctl_dout;
	if (ioctl_index[7:0] == 254 && ioctl_addr[26:0] == 1) dsw2 <= ioctl_dout;
	if (ioctl_index[7:0] == 1   && ioctl_addr[26:0] == 0) spr_high <= ioctl_dout[0];
end

wire reset = RESET | status[0] | buttons[1] | ~pll_locked | (ioctl_download && ioctl_index[7:0] == 0) | ~ram_ready;

wire        ce_pix, frame;
wire [7:0] in_p, in_sys;
wire       pause_btn;
controls controls
(
	.clk(clk_sys), .reset(reset), .frame(frame),
	.joy_0(joystick_0[15:0]), .joy_1(joystick_1[15:0]),
	.in_p(in_p), .in_sys(in_sys), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

wire        rom_wr = ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && ioctl_addr[26:0] < 27'h78000;
wire        gfx_rd, gfx_ok, ram_ready;
wire [16:0] gfx_addr;
wire [31:0] gfx_q;

ladyfrog_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_wr(rom_wr), .rom_addr(ioctl_addr[18:0]), .rom_data(ioctl_dout),
	.spr_high(spr_high), .flip(status[14]), .as_mame(1'b0),
	.dsw1(dsw1), .dsw2(dsw2), .in_p(in_p), .in_sys(in_sys),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.gfx_rd(gfx_rd), .gfx_addr(gfx_addr), .gfx_q(gfx_q), .gfx_ok(gfx_ok),
	.frame(frame), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

// The picture ROMs (18000 and up in the image) go to the SDRAM
reg         mem_wr = 0;
reg  [18:0] mem_addr;
reg   [7:0] mem_data;
wire        mem_wr_ok;
always @(posedge clk_sys) begin
	if (mem_wr_ok) mem_wr <= 0;
	if (rom_wr && ioctl_addr[18:0] >= 19'h18000) begin mem_wr <= 1; mem_addr <= ioctl_addr[18:0] - 19'h18000; mem_data <= ioctl_dout; end
	if (~pll_locked) mem_wr <= 0;
end
assign ioctl_wait = mem_wr | ~ram_ready;

sdram sdram
(
	.clk(clk_sys), .init(~pll_locked), .ready(ram_ready),
	.rd(gfx_rd), .rd_addr({3'd0, gfx_addr}), .rd_q(gfx_q), .rd_ok(gfx_ok),
	.wr(mem_wr), .wr_addr({3'd0, mem_addr}), .wr_data(mem_data), .wr_ok(mem_wr_ok),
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
wire rotate_ccw = 0;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
