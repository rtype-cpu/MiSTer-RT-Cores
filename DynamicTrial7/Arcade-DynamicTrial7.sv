//============================================================================
//  Arcade: Dynamic Trial 7 (Toaplan, 1993, prototype) for MiSTer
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
	"A.DT7;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"-;",
	"O[8],Screen,Player 1,Player 2;",
	"O[10:9],Sound,Shown Player,Both Mixed,P1 Left P2 Right;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"R[14],Save settings;",
	"O[15],Test Switch,Off,On;",
	"-;",
	"R[0],Reset;",
	"J1,Accelerator,Brake,Weapon,Start,Coin,Coin Slot 2,Service Coin,Tilt,Test Switch,Pause;",
	"jn,A,B,X,Start,Select,Y,L,,,R;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 81 MHz
	.locked(pll_locked)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire         video_rotated;
wire  [21:0] gamma_bus;

wire         ioctl_download, ioctl_wr, ioctl_wait, ioctl_upload, ioctl_rd;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
wire  [15:0] ioctl_index;
reg          save_req;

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
	.ioctl_upload(ioctl_upload),
	.ioctl_upload_req(save_req),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_rd(ioctl_rd),

	.joystick_0(joystick_0), .joystick_1(joystick_1)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 settings memory (EEPROM)
wire ld = ioctl_download && ioctl_index[7:0] == 0;
wire nv = ioctl_index[7:0] == 4;
wire sd_ready;
reg  loaded = 0;
reg  ld_old = 0;
always @(posedge clk_sys) begin
	ld_old <= ld;
	if (ld) loaded <= 0; else if (ld_old) loaded <= 1;
end
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | ld | (ioctl_download & nv) | ~loaded | ~sd_ready;

wire         ce_pix, hblank, vblank, hsync, vsync;
wire  [23:0] rgb;
wire         nv_changed, paused, frame;
wire   [7:0] in1, in2, sys, sys2;
controls controls
(
	.clk(clk_sys), .reset(reset), .joy0(joystick_0), .joy1(joystick_1), .test_menu(status[15]), .frame(frame),
	.in1(in1), .in2(in2), .sys(sys), .sys2(sys2), .paused(paused)
);
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        main_req, main_ok, sub_req, sub_ok, oki_req, oki_ok, refresh;
wire [17:0] main_a, sub_a;
wire [15:0] main_q, sub_q;
wire [17:3] oki_a;
wire [63:0] oki_q;
wire  [1:0] gfx_req, gfx_ack, gfx_we;
wire [19:0] gfx_a0, gfx_a1;
wire [31:0] gfx_q;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .frame(frame),
	.trom_we(ioctl_wr & ld & ioctl_addr[22:15] == 8'hA8), .trom_wa(ioctl_addr[14:0]), .trom_wd(ioctl_dout),
	.main_req(main_req), .main_a(main_a), .main_q(main_q), .main_ok(main_ok), .sub_req(sub_req), .sub_a(sub_a), .sub_q(sub_q), .sub_ok(sub_ok),
	.oki_req(oki_req), .oki_a(oki_a), .oki_q(oki_q), .oki_ok(oki_ok),
	.gfx_req(gfx_req), .gfx_a0(gfx_a0), .gfx_a1(gfx_a1), .gfx_ack(gfx_ack), .gfx_we(gfx_we), .gfx_q(gfx_q), .refresh(refresh),
	.in1(in1), .in2(in2), .sys(sys), .sys2(sys2), .scr_sel(status[8]), .flip(status[7]),
	.h_adj(status[19:16]), .v_adj({status[23], status[23] | status[22], status[21:20]}), .snd_sel(status[10:9]),
	.nv_wr(ioctl_wr & ioctl_download & nv & ioctl_addr[26:9] == 0), .nv_a(ioctl_addr[8:0]), .nv_d(ioctl_dout), .nv_q(ioctl_din), .nv_changed(nv_changed),
	.ce_pix(ce_pix), .r(rgb[23:16]), .g(rgb[15:8]), .b(rgb[7:0]), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio_l(AUDIO_L), .audio_r(AUDIO_R)
);

// The settings memory is written to the card when the menu opens and something changed, or on request
reg changed = 0, osd_old = 0;
always @(posedge clk_sys) begin
	osd_old  <= OSD_STATUS;
	save_req <= (OSD_STATUS & ~osd_old & changed) | status[14];
	if (nv_changed) changed <= 1;
	if (ld | ioctl_upload) changed <= 0;
end

////////////////////   SDRAM   ////////////////////

wire   wr_busy;
reg    wr_req = 0;
reg [22:0] wr_a;
reg  [7:0] wr_d;
assign ioctl_wait = wr_busy | wr_req;
always @(posedge clk_sys) begin
	wr_req <= ioctl_wr && ld && ioctl_addr < 27'h540000;
	wr_a <= ioctl_addr[22:0]; wr_d <= ioctl_dout;
end

sdram sdram
(
	.clk(clk_sys), .init(~pll_locked), .ready(sd_ready), .refresh(refresh),
	.main_req(main_req), .main_a(main_a), .main_q(main_q), .main_ok(main_ok), .sub_req(sub_req), .sub_a(sub_a), .sub_q(sub_q), .sub_ok(sub_ok),
	.oki_req(oki_req), .oki_a(oki_a), .oki_q(oki_q), .oki_ok(oki_ok),
	.gfx_req(gfx_req), .gfx_a0(gfx_a0), .gfx_a1(gfx_a1), .gfx_ack(gfx_ack), .gfx_we(gfx_we), .gfx_q(gfx_q),
	.wr_req(wr_req), .wr_a(wr_a), .wr_d(wr_d), .wr_busy(wr_busy),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

altddio_out #(.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)) sdramclk_ddr
(
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_sys), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

assign VGA_F1    = 0;
arcade_video #(.WIDTH(320), .DW(24), .GAMMA(1)) arcade_video
(
	.*,
	.clk_video(clk_sys), .RGB_in(rgb), .HBlank(hblank), .VBlank(vblank), .HSync(hsync), .VSync(vsync), .fx(status[6:4])
);

wire no_rotate  = horizontal;
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
