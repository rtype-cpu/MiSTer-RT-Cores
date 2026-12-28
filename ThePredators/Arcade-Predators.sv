//============================================================================
//  Arcade: The Predators (Williams / Q Video System, 1986, prototype) for MiSTer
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
	"A.PREDATORS;;",
	"-;",
	"O[9:8],Player shown,1 Hawk,2 Falcon,3 Eagle,4 Condor;",
	"O[10],Controller 1 plays,Player shown,Player 1;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"R[14],Save settings and scores;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Fire,Pod,Thrust,Left Coin,Center Coin,Right Coin,Slam,Advance,Pause;",
	"jn,A,B,X,Select,-,-,-,-,L;",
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

wire         ioctl_download, ioctl_wr, ioctl_wait, ioctl_upload, ioctl_rd;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout, ioctl_din;
wire  [15:0] ioctl_index;
reg          save_req;

wire  [31:0] joystick_0, joystick_1, joystick_2, joystick_3;
wire  [15:0] ana0, ana1, ana2, ana3;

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

	.joystick_0(joystick_0), .joystick_1(joystick_1), .joystick_2(joystick_2), .joystick_3(joystick_3),
	.joystick_l_analog_0(ana0), .joystick_l_analog_1(ana1), .joystick_l_analog_2(ana2), .joystick_l_analog_3(ana3)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 settings memory, 254 switches
reg [7:0] dsw = 8'h80;
always @(posedge clk_sys) if (ioctl_wr && ioctl_index[7:0] == 254 && ioctl_addr == 0) dsw <= ioctl_dout;

wire ld = ioctl_download && ioctl_index[7:0] == 0;
wire nv = ioctl_index[7:0] == 4;
wire sd_ready;
reg  loaded = 0;
reg  ld_old = 0;
always @(posedge clk_sys) begin
	ld_old <= ld;
	if (ld) loaded <= 0; else if (ld_old) loaded <= 1;
end
wire nv_ld = ioctl_download && nv;   // the saved settings arrive after the ROMs: start again with them
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | ld | nv_ld | ~loaded | ~sd_ready;

wire [31:0] stick, btn;
wire        advance, pause_btn;
wire  [1:0] view = status[9:8];
controls controls
(
	.clk(clk_sys), .joy0(joystick_0[12:0]), .joy1(joystick_1[12:0]), .joy2(joystick_2[12:0]), .joy3(joystick_3[12:0]),
	.ana0(ana0), .ana1(ana1), .ana2(ana2), .ana3(ana3), .view(view), .follow(~status[10]),
	.stick(stick), .btn(btn), .advance(advance), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        rom_req, rom_ok, vec_req, vec_ok;
wire [15:0] rom_addr, vec_addr, rom_q;
wire [31:0] vec_q;

wire        ce_pix;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] audio;
wire [23:0] rgb;
wire        nv_dirty;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.ld_wr(ioctl_wr & ld), .ld_a(ioctl_addr[19:0]), .ld_d(ioctl_dout),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok),
	.vec_req(vec_req), .vec_addr(vec_addr), .vec_q(vec_q), .vec_ok(vec_ok),
	.dsw({dsw[7], dsw[6] | advance, dsw[5:0]}), .stick(stick), .btn(btn),
	.nv_a(ioctl_addr[9:0]), .nv_d(ioctl_dout), .nv_we(ioctl_wr & ioctl_download & nv), .nv_q(ioctl_din), .nv_dirty(nv_dirty),
	.view(view), .flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .r(rgb[23:16]), .g(rgb[15:8]), .b(rgb[7:0]), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio)
);

// The settings memory is written to the card when the menu opens and something changed, or on request
reg changed = 0, osd_old = 0;
always @(posedge clk_sys) begin
	osd_old  <= OSD_STATUS;
	save_req <= (OSD_STATUS & ~osd_old & changed) | status[14];
	if (nv_dirty) changed <= 1;
	if (reset | ioctl_upload) changed <= 0;
end

////////////////////   SDRAM   ////////////////////

reg         wr_req = 0;
reg  [18:0] wr_addr;
reg   [7:0] wr_data;
wire        wr_ack;
assign      ioctl_wait = wr_req;
always @(posedge clk_sys) begin
	if (wr_ack) wr_req <= 0;
	if (ioctl_wr && ld && ioctl_addr < 27'h60000) begin wr_req <= 1; wr_addr <= ioctl_addr[18:0]; wr_data <= ioctl_dout; end
end

sdram sdram
(
	.clk(clk_sys), .init(~pll_locked), .ready(sd_ready),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok),
	.vec_req(vec_req), .vec_addr(vec_addr), .vec_q(vec_q), .vec_ok(vec_ok),
	.wr_req(wr_req), .wr_addr(wr_addr), .wr_data(wr_data), .wr_ack(wr_ack),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

altddio_out #(.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)) sdramclk_ddr
(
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

arcade_video #(388, 24) arcade_video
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
