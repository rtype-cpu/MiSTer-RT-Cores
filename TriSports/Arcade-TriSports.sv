//============================================================================
//  Arcade: Tri-Sports (Bally Midway, 1989) for MiSTer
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
	"A.TRISPORT;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"O[8],Interlace,Original,Off (added);",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-4,-3,-2,-1;",
	"P1O[25:24],Shorter Picture,Off,6%,12%;",
	"-;",
	"O[10:9],Trackball Speed,1x,1/2x,2x,4x;",
	"O[12:11],Stick Speed,Normal,Slow,Fast,Fastest;",
	"-;",
	"O[13],Pause in this menu (added),On,Off;",
	"R[14],Save settings and scores;",
	"-;",
	"DIP;",
	"O[15],Service Mode,Off,On;",
	"-;",
	"R[0],Reset;",
	"J1,Start-Set,Select,Coin 1,Coin 2,Service Coin,Tilt,Test Switch,Pause;",
	"jn,A,B,Select,Start,X,Y,L,R;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, clk_80, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 40 MHz
	.outclk_1(clk_80),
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
wire  [15:0] ana0, ana1;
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
	.ioctl_upload_req(save_req),
	.ioctl_upload_index(8'd4),
	.ioctl_din(ioctl_din),
	.ioctl_rd(ioctl_rd),

	.joystick_0(joystick_0), .joystick_1(joystick_1),
	.joystick_l_analog_0(ana0), .joystick_l_analog_1(ana1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 settings memory, 254 switches
reg [7:0] dsw = 8'hFF;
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
wire reset = RESET | status[0] | buttons[1] | ~pll_locked | ld | ~loaded | ~sd_ready;

wire        ce_pix, hblank, vblank, hsync, vsync, field, frame, line, running;
wire signed [15:0] audio;
wire [23:0] rgb;
wire        nv_dirty, dot;
wire  [9:0] dot_h;
wire  [8:0] dot_v;
wire  [1:0] short_on;

wire [15:0] in0;
wire        ball_x, ball_y, ball_l, ball_d, pause_btn;
reg         vb_old;
always @(posedge clk_sys) vb_old <= vblank;
controls controls
(
	.clk(clk_sys), .reset(reset), .field(vblank & ~vb_old), .line(line & running), .run(running),
	.joy0(joystick_0), .joy1(joystick_1), .ana0(ana0), .ana1(ana1), .mouse(ps2_mouse),
	.stick_speed(status[12:11]), .ball_speed(status[10:9]), .test_menu(status[15]),
	.in0(in0), .ball_x(ball_x), .ball_y(ball_y), .ball_l(ball_l), .ball_d(ball_d), .pause_btn(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~reset;

wire        rom_req, rom_ok, snd_req, spr_req, spr_ack, spr_we;
wire [16:0] rom_addr;
wire [17:0] snd_addr;
wire [14:0] spr_addr;
wire  [2:0] spr_n;
wire  [7:0] snd_q;
wire [15:0] rom_q, spr_q;

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause),
	.ld_wr(ioctl_wr & ld), .ld_a(ioctl_addr[20:0]), .ld_d(ioctl_dout),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok),
	.snd_req(snd_req), .snd_addr(snd_addr), .snd_q(snd_q),
	.spr_req(spr_req), .spr_addr(spr_addr), .spr_ack(spr_ack), .spr_we(spr_we), .spr_n(spr_n), .spr_q(spr_q),
	.in0(in0), .dsw(dsw), .ball_x(ball_x), .ball_y(ball_y), .ball_l(ball_l), .ball_d(ball_d),
	.nv_a(ioctl_addr[13:0]), .nv_d(ioctl_dout), .nv_we(ioctl_wr & ioctl_download & nv), .nv_q(ioctl_din), .nv_dirty(nv_dirty),
	.progressive(status[8] | reset),    // no interlace while loading: the menu's setting is not there yet
	 .flip(status[7]), .h_adj(status[19:16]), .v_adj({status[23], status[23] | status[22], status[21:20]}), .shorter(status[25:24]),
	.dot(dot), .dot_h(dot_h), .dot_v(dot_v), .short_on(short_on),
	.ce_pix(), .r(rgb[23:16]), .g(rgb[15:8]), .b(rgb[7:0]), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .field(field),
	.frame(frame), .line(line), .running(running), .audio(audio)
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
reg  [19:0] wr_addr;
reg   [7:0] wr_data;
wire        wr_ack;
assign      ioctl_wait = wr_req;
always @(posedge clk_sys) begin
	if (wr_ack) wr_req <= 0;
	if (ioctl_wr && ld && ioctl_addr < 27'hE8000) begin wr_req <= 1; wr_addr <= ioctl_addr[19:0]; wr_data <= ioctl_dout; end
end

sdram sdram
(
	.clk(clk_sys), .init(~pll_locked), .ready(sd_ready),
	.rom_req(rom_req), .rom_addr(rom_addr), .rom_q(rom_q), .rom_ok(rom_ok),
	.snd_req(snd_req), .snd_addr(snd_addr), .snd_q(snd_q),
	.spr_req(spr_req), .spr_addr(spr_addr), .spr_ack(spr_ack), .spr_q(spr_q), .spr_we(spr_we), .spr_n(spr_n),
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

// arcade_video would move the vertical sync to the start of a line and so spoil the interlace
wire [2:0] fx = status[6:4];
wire [2:0] sl = fx ? fx - 1'd1 : 3'd0;
assign VGA_SL    = sl[1:0];
assign CLK_VIDEO = clk_80;
assign VGA_F1    = field;
wire [8:0] c;
wire       hb, vb;
shorter shorter
(
	.clk(clk_sys), .clk2(clk_80), .ce(dot), .mode(short_on), .h(dot_h), .gv(dot_v),
	.c({rgb[23:21], rgb[15:13], rgb[7:5]}), .c_hb(hblank), .c_vb(vblank),
	.ce_pix(ce_pix), .o(c), .o_hb(hb), .o_vb(vb)
);
video_mixer #(.LINE_LENGTH(516), .HALF_DEPTH(0), .GAMMA(1)) video_mixer
(
	.CLK_VIDEO(clk_80), .CE_PIXEL(CE_PIXEL), .ce_pix(ce_pix),
	.scandoubler(fx != 0 || forced_scandoubler), .hq2x(fx == 1), .gamma_bus(gamma_bus),
	.R({c[8:6], c[8:6], c[8:7]}), .G({c[5:3], c[5:3], c[5:4]}), .B({c[2:0], c[2:0], c[2:1]}),
	.HSync(hsync), .VSync(vsync), .HBlank(hb), .VBlank(vb),
	.HDMI_FREEZE(1'b0), .freeze_sync(),
	.VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B), .VGA_VS(VGA_VS), .VGA_HS(VGA_HS), .VGA_DE(VGA_DE)
);

wire no_rotate  = horizontal;
wire rotate_ccw = 1;
wire flip       = 0;
screen_rotate screen_rotate (.*);

endmodule
