//============================================================================
//  Submarine (Sigma Enterprises, 1985), boards F-020 and F-021
//
//  ROM image: 0000 main program (A000), A000 sound program (2000),
//  C000 tiles (3 x 4000), 18000 sprites (3 x 4000), 24000 colours red, green,
//  blue (3 x 100), 24300 colour table, high half (400), 24700 low half (400).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module submarine_board
(
	input             clk,         // 49.152 MHz
	input             reset,
	input             pause,
	input             mame,        // simulation only: clocks and sprites of MAME

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw0,        // f000
	input       [7:0] dsw1,        // f020
	input       [7:0] in0,         // f040: controls 1, coins
	input       [7:0] in1,         // f060: controls 2, start buttons

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output     [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

wire [8:0] h, v;

// A pause starts and ends right after the last line of the picture, so it always
// lasts whole pictures. Everything goes on as if it had not happened.
reg  hold = 0;
always @(posedge clk) begin
	if (ce_pix && h == 0 && v == 9'd240) hold <= pause;
	if (reset) hold <= 0;
end

// 49.152 MHz / 8 = 6.144 MHz pixels, / 16 = 3.072 MHz main processor
reg [3:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div[2:0] == 3'd7);
wire ce_p = (div == 4'd15) & ~hold;
wire ce_n = (div == 4'd7)  & ~hold;

// 16 MHz crystal: 8 MHz edges for the 4 MHz sound processor (125 / 768)
reg [9:0] acc = 0;
reg       edge_16 = 0;
reg       phase = 0, phase_ay = 0;
always @(posedge clk) if (~hold) begin
	edge_16 <= (acc >= 10'd643);
	acc <= (acc >= 10'd643) ? acc - 10'd643 : acc + 10'd125;
	if (edge_16) begin
		phase <= ~phase;
		if (phase) phase_ay <= ~phase_ay;
	end
end
reg mame_ay = 0;
always @(posedge clk) if (div == 4'd15 && ~hold) mame_ay <= ~mame_ay;
wire s_ce_p = (mame ? (div == 4'd15) : (edge_16 & ~phase)) & ~hold;
wire s_ce_n = (mame ? (div == 4'd7)  : (edge_16 &  phase)) & ~hold;
wire s_ce_ay = (mame ? (div == 4'd15 & mame_ay) : (edge_16 & phase & phase_ay)) & ~hold;

////////////////////   VIDEO TIMING   ////////////////////

wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .mame(mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
always @(posedge clk) if (ce_pix) begin
	hblank <= hb; vblank <= vb; hsync <= hs; vsync <= vs;
end

wire line_end = ce_pix && (h == (mame ? 9'd399 : 9'd383));
wire vbl_tick = line_end && (v == 9'd239);
wire nmi_tick = line_end && (v == 9'd239 || v == (mame ? 9'd111 : 9'd107)) && ~hold;

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         int_en = 0, irq = 0, flip = 1;
wire        rst;

wire  [7:0] prg_q, ram_q, attr_q, vram_q, spr0_q, spr1_q, reply;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;
wire        io_rd  = ~iorq_n & ~rd_n & m1_n;

wire cs_ram  = (a[15:12] == 4'hB);
wire cs_attr = (a[15:10] == 6'b1100_00);
wire cs_vram = (a[15:10] == 6'b1100_01);
wire cs_spr0 = (a[15:11] == 5'b1101_0);
wire cs_spr1 = (a[15:11] == 5'b1101_1);
wire cs_dog  = (a[15:11] == 5'b1110_0);
wire cs_ctl  = (a[15:11] == 5'b1110_1);
wire cs_in   = (a[15:12] == 4'hF);

reg [7:0] din;
always @* begin
	if (io_rd)        din = reply;
	else if (cs_ram)  din = ram_q;
	else if (cs_attr) din = attr_q;
	else if (cs_vram) din = vram_q;
	else if (cs_spr0) din = spr0_q;
	else if (cs_spr1) din = spr1_q;
	else if (cs_in)   case (a[6:5])
		2'd0: din = dsw0;
		2'd1: din = dsw1;
		2'd2: din = in0;
		2'd3: din = in1;
	endcase
	else if (a < 16'hA000) din = prg_q;
	else din = 8'hFF;
end

T80pa cpu
(
	.RESET_n(~rst), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

reg [7:0] prg0_q, prg1_q;
reg       prg_hi;
wire      prg_wr = rom_wr && (rom_addr[17:16] == 0);
rom #(15) prg0 (.clk(clk), .we(prg_wr && ~rom_addr[15]), .waddr(rom_addr[14:0]), .din(rom_data), .addr(a[14:0]), .dout(prg0_q));
rom #(13) prg1 (.clk(clk), .we(prg_wr && (rom_addr[15:13] == 3'b100)), .waddr(rom_addr[12:0]), .din(rom_data), .addr(a[12:0]), .dout(prg1_q));
always @(posedge clk) prg_hi <= a[15];
assign prg_q = prg_hi ? prg1_q : prg0_q;

wire [7:0] unused;
dpram #(12) ram (.clk(clk), .a_addr(a[11:0]), .a_din(dout), .a_we(mem_wr & cs_ram), .a_dout(ram_q), .b_addr(12'd0), .b_dout(unused));

// 74LS259 at e800: 0 interrupt enable, 1 upright (0 = turned), 2 the opposite
// of 1, 3 same as 0, 5 pulsed once at the start
always @(posedge clk) begin
	if (vbl_tick & int_en & ~hold) irq <= 1;
	if (~int_en) irq <= 0;
	if (mem_wr & cs_ctl) case (a[2:0])
		3'd0: int_en <= dout[0];
		3'd1: flip   <= ~dout[0];
		default: ;
	endcase
	if (rst) begin int_en <= 0; irq <= 0; flip <= 1; end
end

// The program writes to e000 all the time. Without that the board resets
// itself; 3 seconds as in MAME.
reg [7:0] dog = 0;
reg [7:0] dog_rst = 0;
always @(posedge clk) begin
	if (vbl_tick & ~hold) dog <= dog + 1'd1;
	if (dog_rst != 0) dog_rst <= dog_rst - 1'd1;
	if (dog == 8'd182) begin dog <= 0; dog_rst <= '1; end
	if (reset | (mem_wr & cs_dog)) dog <= 0;
end
assign rst = reset | (dog_rst != 0);

////////////////////   VIDEO   ////////////////////

wire       gfx_wr  = rom_wr;
wire       rgb_sel = gfx_wr && (rom_addr[17:8] >= 10'h240) && (rom_addr[17:8] < 10'h243);
wire [9:0] lut_a   = rom_addr[9:0] - 10'h300;
wire [13:0] vid_a  = (rom_addr[17:8] >= 10'h243) ? {4'd0, lut_a} : rom_addr[13:0];
wire       hi_sel  = gfx_wr && (rom_addr >= 18'h24300) && (rom_addr < 18'h24700);
wire       lo_sel  = gfx_wr && (rom_addr >= 18'h24700) && (rom_addr < 18'h24B00);
wire [11:0] c;

video video
(
	.clk(clk), .ce_pix(ce_pix), .mame(mame), .h(h), .v(v), .flip(flip),
	.a(a[12:0]), .din(dout),
	.attr_we(mem_wr & cs_attr), .vram_we(mem_wr & cs_vram), .spr0_we(mem_wr & cs_spr0), .spr1_we(mem_wr & cs_spr1),
	.attr_q(attr_q), .vram_q(vram_q), .spr0_q(spr0_q), .spr1_q(spr1_q),
	.rom_addr(vid_a), .rom_data(rom_data),
	.tile_wr({gfx_wr && rom_addr[17:14] == 4'd5, gfx_wr && rom_addr[17:14] == 4'd4, gfx_wr && rom_addr[17:14] == 4'd3}),
	.obj_wr ({gfx_wr && rom_addr[17:14] == 4'd8, gfx_wr && rom_addr[17:14] == 4'd7, gfx_wr && rom_addr[17:14] == 4'd6}),
	.rgb_wr ({rgb_sel && rom_addr[9:8] == 2'd0, rgb_sel && rom_addr[9:8] == 2'd1, rgb_sel && rom_addr[9:8] == 2'd2}),
	.lut_wr ({hi_sel, lo_sel}),
	.rgb(c)
);

assign rgb = {c[11:8], c[11:8], c[7:4], c[7:4], c[3:0], c[3:0]};

////////////////////   SOUND   ////////////////////

reg cmd_old = 0;
always @(posedge clk) cmd_old <= io_wr;

sound sound
(
	.clk(clk), .reset(rst), .ce_p(s_ce_p), .ce_n(s_ce_n), .ce_ay(s_ce_ay), .nmi_tick(nmi_tick),
	.rom_wr(rom_wr && rom_addr[17:13] == 5'b00101), .rom_addr(rom_addr[12:0]), .rom_data(rom_data),
	.cmd(dout), .cmd_wr(io_wr & ~cmd_old), .reply(reply), .audio(audio)
);

endmodule
