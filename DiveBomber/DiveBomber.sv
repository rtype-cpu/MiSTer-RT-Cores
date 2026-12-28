//============================================================================
//  Arcade: Kyuukoukabakugekitai - Dive Bomber Squad (Konami, prototype) for MiSTer
//
//  This program is free software: you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option)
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
	"A.DIVEBOMB;;",
	"-;",
	"H0O[2:1],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"H0O[3],Orientation,Vert,Horz;",
	"O[6:4],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",
	"O[7],Flip Screen (added),Off,On;",
	"P1,CRT Position (added);",
	"P1O[19:16],H Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"P1O[23:20],V Position,0,1,2,3,4,5,6,7,-8,-7,-6,-5,-4,-3,-2,-1;",
	"-;",
	"O[8],Pause when OSD is open,On,Off;",
	"-;",
	"DIP;",
	"-;",
	"R[0],Reset;",
	"J1,Button 1,Button 2,Button 3,Start 1P,Start 2P,Coin,Service,Pause;",
	"jn,A,B,X,Start,Select,R,Y,L;",
	"V,v",`BUILD_DATE
};

////////////////////   CLOCKS   ///////////////////

wire clk_sys;                       // 48 MHz
wire clk_ram;                       // the same, 5/16 of a period later
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.outclk_1(clk_ram),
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

////////////////////   ROM AND SWITCHES   /////////

wire rom_download = ioctl_download && ioctl_index[7:0] == 0;

reg        rom_wr = 0;              // one byte at a time, HPS waits
reg [20:0] rom_addr;
reg  [7:0] rom_data;
wire       rom_ack;
always @(posedge clk_sys) begin
	if (ioctl_wr && rom_download && !ioctl_addr[26:21]) begin
		rom_wr   <= 1;
		rom_addr <= ioctl_addr[20:0];
		rom_data <= ioctl_dout;
	end
	else if (rom_ack) rom_wr <= 0;
end
assign ioctl_wait = rom_wr;

reg [7:0] sw[4] = '{8'hFF, 8'h02, 8'hFF, 8'hFF};
always @(posedge clk_sys)
	if (ioctl_wr && ioctl_index[7:0] == 254 && !ioctl_addr[26:2]) sw[ioctl_addr[1:0]] <= ioctl_dout;

wire reset = RESET | status[0] | buttons[1] | ~pll_locked;

////////////////////   CONTROLS   /////////////////

// right, left, down, up, button 1-3, start 1, start 2, coin, service, pause
wire [11:0] j0 = joystick_0[11:0], j1 = joystick_1[11:0];
wire [11:0] j  = j0 | j1;           // start, coin, service and pause work on both

reg [7:0] in0, in1, in_sys;         // active low
always @(posedge clk_sys) begin
	in0    <= ~{j0[6], j[7], j0[5], j0[4], j0[1], j0[2], j0[0], j0[3]};
	in1    <= ~{j1[6], j[8], j1[5], j1[4], j1[1], j1[2], j1[0], j1[3]};
	in_sys <= ~{4'd0, j[10], 2'd0, coin};   // service = MAME's Coin 1; coin = the input with the coin switches
end

wire coin;
coin_pulse coin_pulse (.clk(clk_sys), .reset(reset), .button(j[9]), .vblank(vblank), .pause(pause), .coin(coin));

reg paused = 0, pause_old = 0;
always @(posedge clk_sys) begin
	pause_old <= j[11];
	if (j[11] & ~pause_old) paused <= ~paused;
	if (reset) paused <= 0;
end
wire pause = (paused | (OSD_STATUS & ~status[8])) & ~reset;

////////////////////   GAME   /////////////////////

wire        ce_pix;
wire [23:0] rgb;
wire        hblank, vblank, hsync, vsync;
wire [15:0] audio;
wire [15:0] sd_dout;
wire [15:0] sd_oe;

divebomb_board board
(
	.clk(clk_sys), .clk_ready(pll_locked), .reset(reset), .pause(pause), .flip(status[7]),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rom_loading(rom_download | rom_wr), .rom_ack(rom_ack),
	.in0(in0), .in1(in1), .in_sys(in_sys), .dsw1(sw[0]), .dsw2(sw[1]), .dsw3(sw[2]), .dsw4(sw[3]),
	.h_adj(status[19:16]), .v_adj(status[23:20]),
	.ce_pix(ce_pix), .rgb4(), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio), .sprites_late(),
	.sd_a(SDRAM_A), .sd_ba(SDRAM_BA), .sd_ras_n(SDRAM_nRAS), .sd_cas_n(SDRAM_nCAS), .sd_we_n(SDRAM_nWE),
	.sd_dqml(SDRAM_DQML), .sd_dqmh(SDRAM_DQMH), .sd_dout(sd_dout), .sd_oe(sd_oe), .sd_din(SDRAM_DQ)
);

genvar i;
generate for (i = 0; i < 16; i = i + 1) begin : dq
	assign SDRAM_DQ[i] = sd_oe[i] ? sd_dout[i] : 1'bZ;
end endgenerate
assign SDRAM_nCS = 0;
assign SDRAM_CKE = 1;

altddio_out
#(
	.extend_oe_disable("OFF"),
	.intended_device_family("Cyclone V"),
	.invert_output("OFF"),
	.lpm_hint("UNUSED"),
	.lpm_type("altddio_out"),
	.oe_reg("UNREGISTERED"),
	.power_up_high("OFF"),
	.width(1)
)
sdram_clk_out
(
	.datain_h(1'b1),
	.datain_l(1'b0),
	.outclock(clk_ram),
	.dataout(SDRAM_CLK),
	.aclr(1'b0),
	.aset(1'b0),
	.oe(1'b1),
	.outclocken(1'b1),
	.sclr(1'b0),
	.sset(1'b0)
);

assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_S = 0;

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
wire flip       = 0;                // the board turns the picture itself
screen_rotate screen_rotate (.*);

endmodule
