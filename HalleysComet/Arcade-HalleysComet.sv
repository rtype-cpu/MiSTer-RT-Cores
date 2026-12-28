//============================================================================
//  Arcade: Taito Halley's Comet for MiSTer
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
	"A.HALLEYSCOMET;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[8],See-through Comet Wall,On,Off (as in MAME);",
	"O[9],Colours,Board PROM,As in MAME;",
	"P1,CRT Position;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[10],Shorter Picture (added),Off,On;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Hyperspace,Start 1P,Start 2P,Coin,Pause,Coin 2,Service,Tilt;",
	"jn,A,B,Start,R,Select,L;",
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
reg [7:0] dsw[0:3];
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:2]) dsw[ioctl_addr[1:0]] <= ioctl_dout;

// long enough to clear the picture memories
wire       reset_in = RESET | status[0] | buttons[1] | ioctl_download | ~pll_locked;
reg [16:0] reset_cnt = '1;
wire       reset = |reset_cnt;
always @(posedge clk_sys) begin
	if (reset_in) reset_cnt <= '1;
	else if (reset) reset_cnt <= reset_cnt - 1'd1;
end

wire [7:0] in0, in1, in2;
wire       pause_btn;
controls controls
(
	.clk(clk_sys), .joy_0(joystick_0[12:0]), .joy_1(joystick_1[12:0]), .cocktail(dsw[0][0]),
	.in0(in0), .in1(in1), .in2(in2), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        prog_wr, gfx_wr;
wire [16:0] prog_a, gfx_a;
wire  [7:0] prog_d;
loader loader
(
	.wr(ioctl_wr && ioctl_index[7:0] == 0 && !ioctl_addr[26:18]), .addr(ioctl_addr[17:0]), .data(ioctl_dout),
	.prog_wr(prog_wr), .prog_a(prog_a), .prog_d(prog_d), .gfx_wr(gfx_wr), .gfx_a(gfx_a)
);

wire [15:0] rom_a, srom_a;
wire        rom_rd, srom_rd;
wire  [7:0] rom_q, srom_q;
wire [15:0] dq_out;
wire        dq_oe;
assign SDRAM_DQ = dq_oe ? dq_out : 16'hZZZZ;
sdram sdram
(
	.clk(clk_sys), .init(~pll_locked),
	.SDRAM_A(SDRAM_A), .dq_out(dq_out), .dq_oe(dq_oe), .dq_in(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nWE(SDRAM_nWE), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCS(SDRAM_nCS), .SDRAM_BA(SDRAM_BA), .SDRAM_CKE(SDRAM_CKE),
	.rd(rom_rd), .rd_addr(rom_a), .dout(rom_q), .rd2(srom_rd), .rd2_addr(srom_a), .dout2(srom_q),
	.wr(prog_wr), .wr_addr(prog_a), .din(prog_d), .busy(ioctl_wait)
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

wire        ce_board, ce_pix;
wire [23:0] rgb_board, rgb;
wire        hb_board, vb_board, hs_board, vs_board;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;

halleys_board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.rom_a(rom_a), .rom_rd(rom_rd), .rom_q(rom_q),
	.srom_a(srom_a), .srom_rd(srom_rd), .srom_q(srom_q),
	.gfx_wr(gfx_wr), .dl_a(gfx_a), .dl_d(ioctl_dout),
	.hit_pc(16'd0), .hit_irq(1'b1), .see_through(~status[8]), .plain_colour(status[9]),
	.in0(in0), .in1(in1), .in2(in2), .dsw1(dsw[0]), .dsw2(dsw[1]), .dsw3(dsw[2]), .dsw4(dsw[3]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_board), .rgb(rgb_board), .hblank(hb_board), .vblank(vb_board), .hsync(hs_board), .vsync(vs_board),
	.audio(audio)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 0;

////////////////////   CLOCK   ////////////////////

pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 39.936 MHz
	.locked(pll_locked)
);

////////////////////   VIDEO   ////////////////////

// added, not on the board
short_picture short_picture
(
	.clk(clk_sys), .on(status[10]),
	.ce_in(ce_board), .rgb_in(rgb_board), .hblank_in(hb_board), .vblank_in(vb_board), .hsync_in(hs_board), .vsync_in(vs_board),
	.ce(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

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
