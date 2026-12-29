//============================================================================
//  Board of Fighting Roller / Roller Aces (Kaneko, 1983)
//
//  One Z80 at 3 MHz runs the game, a second one at 1.5 MHz plays the music and
//  part of the effects on three AY-3-8910. The picture has a road made of
//  ready-made pages of tiles in ROM, 32 sprites and a layer of characters.
//
//  clk is 48 MHz, twice the crystal: 8 times the dot clock, 16 times the clock
//  of the game's processor and 32 times the clock of the sound processor.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,
	input             bus_clk,
	input             ay_clk,
	output      [3:0] count_o,
	input             tick_ext,     // 1: tick_in is the clock of the sound interrupt, exactly 240 Hz as in MAME
	input             tick_in,
`endif
	input             reset,
	input             pause,

	// 00000 main program (40 KB)  0A000 sound program (4 KB)  0B000 colour PROMs
	// 0C000 characters  12000 road tiles  18000 road pages  20000 sprites, see video.sv
	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in_p1,
	input       [7:0] in_p2,
	input       [7:0] in_system,

	input             flip,         // turns the picture, on top of what the program wants
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio_l,      // signed
	output     [15:0] audio_r
);

// ---------------------------------------------------------------- clocks

reg [4:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
`ifdef VERILATOR
assign count_o = count[3:0];
`endif
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

reg       rst_n = 0;

// Pause stops the processors and lets them go on at one fixed point of the picture, below it and
// away from the interrupts, so that the game goes on as if nothing had happened.
reg  run = 1;
always @(posedge clk) begin
	if (!rst_n)                                                  run <= 1;
	else if (count == 5'd31 && v == 9'd262 && h[8:2] == 7'd32) run <= ~pause;
end
`ifndef VERILATOR
wire cen_p = (count[3:0] == 4'd15) & run;
wire cen_n = (count[3:0] == 4'd7)  & run;
wire snd_p = (count == 5'd31) & run;
wire snd_n = (count == 5'd15) & run;
wire cpu_clk = clk, bus_clk = clk, ay_clk = clk;
`else
// The simulation runs the processors' clocks only when they have something to
// do, to be faster: see sim/top.sv.
reg  cen_p, cen_n, snd_p, snd_n;
always @(posedge bus_clk) begin
	cen_p <=  count[3] & run;
	cen_n <= ~count[3] & run;
	snd_p <=  count[4] & count[3] & run;
	snd_n <= ~count[4] & count[3] & run;
end
`endif
wire ay_cen = (count == 5'd3) & run;

reg [5:0] rst_cnt = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (count == 5'd31 && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- processors: 0 the game, 1 the sound

wire [15:0] a[2];
wire  [7:0] d[2];
reg   [7:0] di[2];
wire  [1:0] mreq_n, wr_n;
wire  [1:0] mem_wr = ~mreq_n & ~wr_n;
reg   [1:0] nmi = 0;
reg         cpu_rst_n = 0;
reg   [1:0] nmi_n = 2'b11;
always @(posedge bus_clk) begin cpu_rst_n <= rst_n; nmi_n <= ~nmi; end
wire  [1:0] cp = {snd_p, cen_p}, cn = {snd_n, cen_n};

genvar i;
generate for (i = 0; i < 2; i = i + 1) begin : z80
	T80pa cpu
	(
		.RESET_n(cpu_rst_n), .CLK(cpu_clk), .CEN_p(cp[i]), .CEN_n(cn[i]),
		.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(nmi_n[i]), .BUSRQ_n(1'b1),
		.M1_n(), .MREQ_n(mreq_n[i]), .IORQ_n(), .RD_n(), .WR_n(wr_n[i]),
		.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
		.A(a[i]), .DI(di[i]), .DO(d[i]),
		.REG(), .DIRSet(1'b0), .DIR(212'd0),
		.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
	);
end endgenerate

// ---------------------------------------------------------------- game processor
//   0000-9FFF program
//   C000-CFFF work memory
//   D806      read only, bit 4 is looked at
//   D900      protection? always reads 51
//   E000-E3FF characters
//   E400-E47F position and colour of the character columns
//   E800      sound command
//   EC00-EC0F analog sound effects, not known in detail, see README
//   F000-F0FF sprites
//   F400      road colour
//   F800      inputs, background colour, road page, vertical flip
//   FC00      switches (74LS259)

wire [15:0] ma  = a[0];
wire  [7:0] mdo = d[0];
reg         mwr_old = 0;
wire        mwr = mem_wr[0] & ~mwr_old;                     // one clock per write
always @(posedge clk) mwr_old <= mem_wr[0];

wire sel_rom  = ~ma[15] | (ma[15:13] == 3'b100);
wire sel_work = (ma[15:12] == 4'hC);
wire sel_chr  = (ma[15:10] == 6'b111000);
wire sel_col  = (ma[15:10] == 6'b111001);
wire sel_e8   = (ma[15:10] == 6'b111010);
wire sel_ec   = (ma[15:10] == 6'b111011);
wire sel_obj  = (ma[15:10] == 6'b111100);
wire sel_f4   = (ma[15:10] == 6'b111101);
wire sel_f8   = (ma[15:10] == 6'b111110);
wire sel_fc   = (ma[15:10] == 6'b111111);

// 0 flip, 1 interrupt on, 2 and 3 coin counters, 5:4 character set, 6 sprite set
reg  [7:0] latch = 0;
reg  [7:0] back_colour = 0, road_page = 0;
reg  [4:0] road_colour = 0;
reg        flip_y = 0;
reg  [7:0] cmd = 0;
wire       cmd_wr = mwr & sel_e8;
wire       fx_wr  = mwr & sel_ec;

always @(posedge clk) begin
	if (mwr) begin
		if (sel_fc) latch[ma[2:0]] <= mdo[0];
		if (sel_f4) road_colour <= mdo[4:0];
		if (sel_e8) cmd <= mdo;
		if (sel_f8) case (ma[1:0])
			2'd1: back_colour <= mdo;
			2'd2: road_page   <= mdo;
			2'd3: flip_y      <= mdo[0];
			default: ;
		endcase
	end
	if (!rst_n) begin latch <= 0; road_colour <= 0; back_colour <= 0; road_page <= 0; flip_y <= 0; cmd <= 0; end
end

// The picture has ended: interrupt, until the program switches it off.
wire line_end = ce_pix && (h == 9'd383);
always @(posedge clk) begin
	if (line_end && v == 9'd223 && run) nmi[0] <= 1;
	if (!latch[1] || !rst_n)     nmi[0] <= 0;
end

// Four interrupts per picture for the sound program, evenly spaced.
wire      tick_v = line_end && (v == 9'd223 || v == 9'd25 || v == 9'd91 || v == 9'd157);
`ifdef VERILATOR
wire      tick = tick_ext ? tick_in : tick_v;
`else
wire      tick = tick_v;
`endif
reg       snd_nmi_on = 0;
reg [9:0] snd_nmi_len = 0;
wire      snd_sel_3 = (a[1][15:12] == 4'h3);
always @(posedge clk) begin
	if (mem_wr[1] && snd_sel_3) snd_nmi_on <= d[1][0];
	if (snd_nmi_len != 0) snd_nmi_len <= snd_nmi_len - 1'd1;
	if (tick && snd_nmi_on && run) snd_nmi_len <= 10'd1023;
	nmi[1] <= (snd_nmi_len != 0);
	if (!rst_n) begin snd_nmi_on <= 0; snd_nmi_len <= 0; end
end

// ---------------------------------------------------------------- memories

wire [7:0] mrom_q, work_q, chr_q, col_q, obj_q;
wire [7:0] v_chr_q, v_col_q, v_obj_q;
wire [9:0] v_chr_a;
wire [6:0] v_col_a, v_obj_a;

dpram #(16) main_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr < 19'h0A000)), .a_dout(), .b_addr(ma), .b_dout(mrom_q));
dpram #(12) work_ram (.clk(clk), .a_addr(ma[11:0]), .a_din(mdo), .a_we(mwr & sel_work), .a_dout(work_q), .b_addr(12'd0), .b_dout());
dpram #(10) chr_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_chr),  .a_dout(chr_q),  .b_addr(v_chr_a), .b_dout(v_chr_q));
dpram #(7)  col_ram  (.clk(clk), .a_addr(ma[6:0]),  .a_din(mdo), .a_we(mwr & sel_col),  .a_dout(col_q),  .b_addr(v_col_a), .b_dout(v_col_q));
dpram #(8)  obj_ram  (.clk(clk), .a_addr(ma[7:0]),  .a_din(mdo), .a_we(mwr & sel_obj),  .a_dout(obj_q),  .b_addr({1'b0, v_obj_a}), .b_dout(v_obj_q));

reg [7:0] port;
always @(*) case (ma[2:0])
	3'd0:    port = in_p1;
	3'd1:    port = in_p2;
	3'd2:    port = in_system;
	3'd4:    port = dsw1;
	3'd5:    port = dsw2;
	default: port = 8'h00;
endcase

always @(posedge bus_clk) begin
	if (sel_rom)       di[0] <= mrom_q;
	else if (sel_work) di[0] <= work_q;
	else if (sel_chr)  di[0] <= chr_q;
	else if (sel_col)  di[0] <= col_q;
	else if (sel_obj)  di[0] <= obj_q;
	else if (sel_f8)   di[0] <= port;
	else               di[0] <= (ma == 16'hD900) ? 8'h51 : 8'h00;
end

// ---------------------------------------------------------------- sound processor
//   0000-0FFF program   2000-2FFF work memory   3000 command, interrupt switch
//   4000 5000 6000      AY-3-8910, address and data

wire [7:0] srom_q, sram_q;
dpram #(12) snd_rom (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:12] == 7'h0A)), .a_dout(), .b_addr(a[1][11:0]), .b_dout(srom_q));
dpram #(12) snd_ram (.clk(clk), .a_addr(a[1][11:0]), .a_din(d[1]), .a_we(mem_wr[1] & (a[1][15:12] == 4'h2)), .a_dout(sram_q), .b_addr(12'd0), .b_dout());
always @(posedge bus_clk) case (a[1][15:12])
	4'h0:    di[1] <= srom_q;
	4'h2:    di[1] <= sram_q;
	4'h3:    di[1] <= cmd;
	default: di[1] <= 8'h00;
endcase

wire       ay_reg = ~a[1][0];
wire [7:0] ay_d   = d[1];
wire [2:0] ay_on;
wire [9:0] ay_sound[3];
generate for (i = 0; i < 3; i = i + 1) begin : psg
	assign ay_on[i] = mem_wr[1] & (a[1][15:12] == 4'd4 + i);
	jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay
	(
		.rst_n(rst_n), .clk(ay_clk), .clk_en(ay_cen),
		.bdir(ay_on[i]), .bc1(ay_on[i] & ay_reg), .din(ay_d),
		.sel(1'b1), .dout(), .sound(ay_sound[i]), .A(), .B(), .C(), .sample(),
		.IOA_in(8'hFF), .IOA_out(), .IOA_oe(),
		.IOB_in(8'hFF), .IOB_out(), .IOB_oe()
	);
end endgenerate

// The first two chips play on the right, the third on the left, as in MAME.
// The amplifier is coupled through capacitors, so the level is centred slowly.
dc_block out_l (.clk(clk), .cen(ay_cen), .mute(~run), .in({4'd0, ay_sound[2], 4'd0}), .out(audio_l));
dc_block out_r (.clk(clk), .cen(ay_cen), .mute(~run), .in({4'd0, ay_sound[0], 4'd0} + {4'd0, ay_sound[1], 4'd0}), .out(audio_r));

// ---------------------------------------------------------------- picture

wire [23:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .h(h), .v(v),
	.flip_x(flip ^ latch[0]), .flip_y(flip ^ flip_y),
	.back_colour(back_colour), .road_colour(road_colour), .road_page(road_page[3:0]), .road_flip(road_page[7]),
	.chr_bank(latch[5:4]), .obj_bank(latch[6]),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.chr_a(v_chr_a), .chr_q(v_chr_q), .col_a(v_col_a), .col_q(v_col_q), .obj_a(v_obj_a), .obj_q(v_obj_q),
	.rgb(colour)
);

// The colour of a dot is ready one dot later.
reg hb1, vb1, hs1, vs1;
always @(posedge clk) if (ce_pix) begin
	{hb1, vb1, hs1, vs1} <= {hb, vb, hs, vs};
	{hblank, vblank, hsync, vsync} <= {hb1, vb1, hs1, vs1};
	rgb <= (hb1 | vb1) ? 24'd0 : colour;
end

endmodule


// Takes the constant part out of the sound, and what is far above hearing.
module dc_block
(
	input                clk,
	input                cen,       // 1.5 MHz
	input                mute,
	input  signed [17:0] in,
	output        [15:0] out
);
// The game leaves tones of period 0 on, 93.75 kHz. Nobody hears them, but what is left of them after the 48 kHz
// sampling could be. The mean of now and half a period ago takes them out (and 0.5 dB at 20 kHz).
reg  signed [17:0] past[0:7];
integer n;
always @(posedge clk) if (cen) begin
	past[0] <= in;
	for (n = 1; n < 8; n = n + 1) past[n] <= past[n-1];
end
wire signed [18:0] sum  = in + past[7];
wire signed [17:0] mean = sum[18:1];

reg  signed [35:0] level = 0;                               // about 7 Hz
wire signed [17:0] ac = mean - $signed(level[33:16]);
always @(posedge clk) if (cen) level <= level + ac;
assign out = mute ? 16'd0 : (ac > 18'sd32767) ? 16'h7FFF : (ac < -18'sd32768) ? 16'h8000 : ac[15:0];
endmodule
