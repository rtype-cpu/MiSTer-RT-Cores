//============================================================================
//  Arcade: Super Paint 'N Puzzle (Century Vending / Green Concepts International, 1994) for MiSTer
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
	"A.PNTNPUZL;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[25:24],Pointer (added),On,When used,Off;",
	"O[10:9],Mouse/Trackball Speed,Normal,Slow,Fast,Fastest;",
	"O[12:11],Stick Speed,Normal,Slow,Fast,Fastest;",
	"-;",
	"O[8],Loudspeaker Tones,On,Off;",
	"O[13],Pause in this menu (added),On,Off;",
	"R[14],Save settings;",
	"-;",
	"R[15],Service Menu On/Off;",
	"-;",
	"R[0],Reset;",
	"J1,Touch,Previous Color,Next Color,Coin 1,Coin 2,Service Switch,Pause,White,Yellow,Green,Blue,Red,Pink,Light Blue,Light Green,Brown,Tan;",
	"jn,A,X,B,Select,L,R,Start;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCK   ////////////////////

wire clk_sys, pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),      // 55 MHz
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

// Index 0 ROMs, 4 settings memory
wire ld = ioctl_download && ioctl_index[7:0] == 0;
wire nv = ioctl_download && ioctl_index[7:0] == 4;
wire sd_ready;
reg  loaded = 0, ld_old = 0;
always @(posedge clk_sys) begin
	ld_old <= ld;
	if (ld) loaded <= 0; else if (ld_old) loaded <= 1;
end
reg [7:0] rst_n = 0;                // the reset lasts a little longer than its reasons
wire      rst = RESET | status[0] | buttons[1] | ~pll_locked | ld | nv | ioctl_wait | ~loaded | ~sd_ready;
always @(posedge clk_sys) if (rst) rst_n <= 0; else if (~&rst_n) rst_n <= rst_n + 1'd1;
wire      reset = ~&rst_n;

wire        ce_pix, hblank, vblank, hsync, vsync, frame, paused, moved;
wire signed [15:0] audio;
wire [23:0] rgb, cur_rgb;
wire        cur_wr, cur_on, nv_write;
wire  [7:0] in0, in1, px;
wire  [8:0] py;
wire  [9:0] touch_x, touch_y;
wire        coin2, press;
wire        pause_btn = joystick_0[10] | joystick_1[10];

// The colour in use, as the program wrote it into the palette: "next" and "previous" count from there.
reg  [4:0] cur_n;
always @(*) case ({cur_rgb[23:18], cur_rgb[15:10], cur_rgb[7:2]})
	{6'd63, 6'd63, 6'd63}: cur_n = 0;    // white
	{6'd63, 6'd63,  6'd0}: cur_n = 1;    // yellow
	{ 6'd0, 6'd32, 6'd17}: cur_n = 2;    // green
	{ 6'd0,  6'd0, 6'd50}: cur_n = 3;    // blue
	{6'd63,  6'd0,  6'd0}: cur_n = 4;    // red
	{6'd63, 6'd47, 6'd55}: cur_n = 5;    // pink
	{ 6'd0, 6'd63, 6'd63}: cur_n = 6;    // light blue
	{ 6'd0, 6'd63,  6'd0}: cur_n = 7;    // light green
	{6'd30, 6'd11,  6'd0}: cur_n = 8;    // brown
	{6'd58, 6'd40,  6'd2}: cur_n = 9;    // tan
	default:               cur_n = 5'h1F;
endcase
wire       cur_set = cur_wr & ~cur_n[4];

controls controls
(
	.clk(clk_sys), .reset(reset), .run(~paused), .frame(frame),
	.joy0(joystick_0), .joy1(joystick_1), .ana0(ana0), .ana1(ana1), .mouse(ps2_mouse),
	.stick_speed(status[12:11]), .ball_speed(status[10:9]), .service_menu(status[15]), .cur_set(cur_set), .cur(cur_n[3:0]),
	.in0(in0), .in1(in1), .coin2(coin2), .press(press), .px(px), .py(py), .touch_x(touch_x), .touch_y(touch_y), .moved(moved)
);

// "When used": the pointer goes away 5 seconds after the last movement
reg  [8:0] idle = 0;
always @(posedge clk_sys) if (moved) idle <= 0; else if (frame & idle < 300) idle <= idle + 1'd1;
wire       ptr_on = status[25:24] == 0 | (status[25:24] == 1 & idle < 300);

// Settings: the bytes that the battery keeps go to the card when the menu opens and something changed, or on request.
// The game is held for that, at a time when the program has left them alone for 4 pictures.
reg  [2:0] quiet = 0;
reg        changed = 0, osd_old = 0, ask = 0, hold = 0, up_old = 0;
reg [26:0] late = 0;
always @(posedge clk_sys) begin
	osd_old  <= OSD_STATUS;
	up_old   <= ioctl_upload;
	save_req <= 0;
	if (nv_write) begin quiet <= 0; changed <= 1; end
	else if (frame & ~quiet[2]) quiet <= quiet + 1'd1;
	if ((OSD_STATUS & ~osd_old & changed) | status[14]) ask <= 1;
	if (ask & quiet[2]) hold <= 1;
	if (ask & hold & paused) begin save_req <= 1; ask <= 0; changed <= 0; end
	late <= hold ? late + 1'd1 : 27'd0;
	if ((up_old & ~ioctl_upload) | &late) hold <= 0;    // sent, or nobody asked for it in 2 seconds
	if (reset) begin changed <= 0; ask <= 0; hold <= 0; quiet <= 0; end
end

reg stop = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= pause_btn;
	if (pause_btn & ~pause_old) stop <= ~stop;
	if (reset) stop <= 0;
end
wire pause = hold | ((stop | (OSD_STATUS & ~status[13])) & ~(ask & ~hold));

board board
(
	.clk(clk_sys), .reset(reset), .pause(pause), .paused(paused), .sd_hold(~pll_locked), .as_mame(1'b0),
	.ld_wr(ioctl_wr & ld), .ld_a(ioctl_addr[19:0]), .ld_d(ioctl_dout), .ld_wait(ioctl_wait),
	.nv_we(ioctl_wr & nv & ioctl_addr < 96), .nv_a(ioctl_addr[6:0]), .nv_d(ioctl_dout), .nv_q(ioctl_din), .nv_write(nv_write),
	.in0(in0), .in1(in1), .in2(8'h00), .coin2(coin2), .ticket(), .press(press), .touch_x(touch_x), .touch_y(touch_y), .spk_on(~status[8]),
	.flip(status[7]), .h_adj(status[19:16]), .v_adj(status[23:20]),
	.ptr_on(ptr_on), .ptr_x(px), .ptr_y(py), .ptr_rgb(cur_on ? cur_rgb : 24'hFFFFFF), .cur_rgb(cur_rgb), .cur_wr(cur_wr), .cur_on(cur_on),
	.ce_pix(ce_pix), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .rgb(rgb), .frame(frame), .line(), .audio(audio), .ready(sd_ready),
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

// made for a monitor turned clockwise; Flip Screen turns the picture on the analog output by 180 degrees
wire no_rotate  = horizontal;
wire rotate_ccw = 0;
wire flip       = status[7];
screen_rotate screen_rotate (.*);

endmodule
