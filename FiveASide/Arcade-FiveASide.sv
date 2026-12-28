//============================================================================
//  Arcade: Konami Five a Side Soccer (GX479, 1995) for MiSTer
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
	"A.FIVEASIDE;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT;",
	"P1O[8],Lines,200 blended,400 interlaced;",
	"P1O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[27:26],Shorter Picture (added),Off,6%,12%,16%;",
	"-;",
	"O[9],Mouse or Trackball,Player 1,Player 2;",
	"O[11:10],Trackball Speed,Normal,Half,Double;",
	"O[25:24],Stick Speed,Run,Walk,Dash;",
	"O[14],Player 2 Stands,Next to P1,Opposite;",
	"-;",
	"O[13],Pause when OSD is open,On,Off;",
	"R[12],Save Settings;",
	"-;",
	"R[0],Reset;",
	"J1,Kick,Fast Roll (added),Start 1P,Start VS,Coin,Service,Test,Pause;",
	"jn,A,B,Start,R,Select,,,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_ram;      // 96 MHz
wire clk_sys;      // 48 MHz
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_ram),
	.outclk_1(clk_sys),
	.locked(pll_locked)
);

altddio_out #(
	.extend_oe_disable("OFF"), .intended_device_family("Cyclone V"), .invert_output("OFF"), .lpm_hint("UNUSED"),
	.lpm_type("altddio_out"), .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
) sdramclk (
	.datain_h(1'b0), .datain_l(1'b1), .outclock(clk_ram), .dataout(SDRAM_CLK),
	.aclr(1'b0), .aset(1'b0), .oe(1'b1), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
);

////////////////////   HPS   //////////////////////

wire [127:0] status;
wire   [1:0] buttons;
wire         forced_scandoubler;
wire         direct_video;
wire  [21:0] gamma_bus;

wire         ioctl_download;
wire         ioctl_wr;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire  [15:0] ioctl_index;
wire         ioctl_wait;
wire         ioctl_upload;
wire   [7:0] ioctl_din;
reg          save = 0;

wire  [31:0] joystick_0, joystick_1;
wire  [15:0] stick_0, stick_1;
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
	.video_rotated(FB_EN),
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
	.joystick_l_analog_0(stick_0),
	.joystick_l_analog_1(stick_1),
	.ps2_mouse(ps2_mouse)
);

////////////////////   GAME   /////////////////////

// Index 0 ROMs, 4 saved settings
wire loading = ioctl_download && (ioctl_index[7:0] == 0 || ioctl_index[7:0] == 4);
wire reset   = RESET | status[0] | buttons[1] | ~pll_locked | loading;
reg  rst_s = 1;
// 200 lines without interlace from power-on until the ROMs and the saved settings are there: some tubes
// lose their hold on an interlaced picture. The menu's choice counts 0.7 seconds after the last file.
reg  [24:0] quiet = 0;
reg         rom_in = 0, chosen = 0;
always @(posedge clk_sys) begin
	if (ioctl_download && ioctl_index[7:0] == 0) rom_in <= 1;
	if (~rom_in | ioctl_download | ~pll_locked | RESET) quiet <= 0;
	else if (~&quiet) quiet <= quiet + 1'd1;
	if (&quiet) chosen <= 1;
end
wire single = ~(status[8] & chosen);
always @(posedge clk_sys) rst_s <= reset;

wire [11:0] tb1x, tb1y, tb2x, tb2y;
wire  [2:0] sw1, sw2;
wire        test, pause_btn;
inputs inputs
(
	.clk(clk_sys), .reset(rst_s), .joy1(joystick_0), .joy2(joystick_1), .ana1(stick_0), .ana2(stick_1),
	.mouse(ps2_mouse), .mouse_p2(status[9]), .mouse_speed(status[11:10]), .stick_speed(status[25:24]), .turn2(status[14]),
	.tb1x(tb1x), .tb1y(tb1y), .tb2x(tb2x), .tb2y(tb2y), .sw1(sw1), .sw2(sw2), .test(test), .pause(pause_btn)
);

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) paused <= ~paused;
	if (rst_s) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[13])) & ~rst_s;

// The settings are saved when the menu opens after a change
reg osd_old = 0, sv_old = 0, changed = 0;
wire nv_changed;
always @(posedge clk_sys) begin
	osd_old <= OSD_STATUS; sv_old <= status[12];
	save <= (OSD_STATUS & ~osd_old & changed) | (status[12] & ~sv_old);
	if (ioctl_upload) changed <= 0;
	else if (nv_changed & ~rst_s) changed <= 1;
end

wire        ce_pix, field;
wire [23:0] rgb, rgb_a, rgb_b;
wire        hblank, vblank, hsync, vsync;
wire signed [15:0] left, right;

board board
(
	.clk(clk_sys), .clk_ram(clk_ram), .ram_init(~pll_locked), .reset(rst_s), .pause(pause), .echo_mame(1'b0),
	.l_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 0 && !ioctl_addr[26:22]), .l_addr(ioctl_addr[21:0]), .l_data(ioctl_dout), .l_wait(ioctl_wait),
	.nv_wr(ioctl_wr && ioctl_download && ioctl_index[7:0] == 4 && !ioctl_addr[26:7]), .nv_a(ioctl_addr[6:0]), .nv_d(ioctl_dout), .nv_q(ioctl_din), .nv_changed(nv_changed),
	.tb1x(tb1x), .tb1y(tb1y), .tb2x(tb2x), .tb2y(tb2y), .sw1(sw1), .sw2(sw2), .test(test),
	.single(single), .flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]), .shorter(status[27:26]),
	.ce_pix(ce_pix), .rgb(rgb), .rgb_a(rgb_a), .rgb_b(rgb_b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .field(field),
	.left(left), .right(right),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// the chip's output is low (a tenth of full scale in play): four times as loud, limited
function signed [15:0] loud(input signed [15:0] x);
	loud = x > 16'sd8191 ? 16'sd32767 : x < -16'sd8192 ? -16'sd32768 : {x[13:0],2'b00};
endfunction
reg [15:0] al, ar_q;
always @(posedge clk_sys) begin al <= loud(left); ar_q <= loud(right); end
assign AUDIO_L = al;
assign AUDIO_R = ar_q;
assign AUDIO_S = 1;

////////////////////   VIDEO   ////////////////////

wire [1:0] ar = status[2:1];
wire       horizontal = status[3] | direct_video;
assign VIDEO_ARX = (!ar) ? (horizontal ? 13'd4 : 13'd3) : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? (horizontal ? 13'd3 : 13'd4) : 13'd0;

wire [2:0] fx = status[6:4];
wire [2:0] sl = fx ? fx - 1'd1 : 3'd0;
assign VGA_SL    = sl[1:0];
assign VGA_F1    = field;
assign CLK_VIDEO = clk_sys;
video_mixer #(.LINE_LENGTH(516), .HALF_DEPTH(0), .GAMMA(1)) video_mixer
(
	.CLK_VIDEO(CLK_VIDEO), .ce_pix(ce_pix), .CE_PIXEL(CE_PIXEL),
	.scandoubler(fx || forced_scandoubler), .hq2x(fx == 1), .gamma_bus(gamma_bus),
	.R(rgb[23:16]), .G(rgb[15:8]), .B(rgb[7:0]),
	.HSync(hsync), .VSync(vsync), .HBlank(hblank), .VBlank(vblank), .HDMI_FREEZE(1'b0), .freeze_sync(),
	.VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B), .VGA_VS(VGA_VS), .VGA_HS(VGA_HS), .VGA_DE(VGA_DE)
);

hdmi_rotate hdmi_rotate
(
	.clk(CLK_VIDEO), .ce(ce_pix), .rgb_a(rgb_a), .rgb_b(rgb_b), .hblank(hblank), .vblank(vblank), .enable(~horizontal),
	.FB_EN(FB_EN), .FB_FORMAT(FB_FORMAT), .FB_WIDTH(FB_WIDTH), .FB_HEIGHT(FB_HEIGHT), .FB_BASE(FB_BASE), .FB_STRIDE(FB_STRIDE), .FB_VBL(FB_VBL), .FB_LL(FB_LL),
	.DDRAM_CLK(DDRAM_CLK), .DDRAM_BUSY(DDRAM_BUSY), .DDRAM_BURSTCNT(DDRAM_BURSTCNT), .DDRAM_ADDR(DDRAM_ADDR), .DDRAM_DIN(DDRAM_DIN), .DDRAM_BE(DDRAM_BE), .DDRAM_WE(DDRAM_WE), .DDRAM_RD(DDRAM_RD)
);

endmodule
