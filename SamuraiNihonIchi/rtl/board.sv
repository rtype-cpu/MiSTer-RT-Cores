//============================================================================
//  Boards of Samurai Nihon-Ichi and its relatives (Kaneko / Taito / Wood Place)
//
//  kind 0  Samurai Nihon-Ichi, Lady Master of Kung Fu, Go Go Mr. Yamaguchi:
//          one Z80 for the game and the AY-3-8910, two Z80 that play samples
//          through a converter each.
//  kind 1  Mission 660, The Alphax Z: a fourth Z80 for the AY-3-8910, more
//          tiles and characters.
//  kind 2  VS Gong Fight, the older board: no tile layer, one sound Z80 with
//          the AY-3-8910 and one converter.
//
//  clk is 48 MHz, twice the crystal: 8 times the dot clock and 16 times the
//  clock of the processors.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,
	input             bus_clk,
	output      [3:0] count_o,
`endif
	input             reset,
	input             pause,
	input       [3:0] game,         // 1:0 kind of board, 3:2 answers of the protection chip

	// 00000 main program (48 KB)  0C000 sound 1 (16 KB)  10000 sound 2 (16 KB)
	// 14000 PROMs, 18000 sound 3 (32 KB), 20000 pictures, see video.sv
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

	output     [15:0] audio         // signed
);

wire m660 = (game[1:0] == 2'd1);
wire gong = (game[1:0] == 2'd2);

// ---------------------------------------------------------------- clocks

reg [3:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
`ifdef VERILATOR
assign count_o = count;
`endif
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Pause: the game stops at once and goes on when the beam is back at the same
// dot, so that the programs don't notice it. All that they can see stands still
// while run is 0.
reg         rst_n = 0;
reg         run = 1;
reg  [17:0] stopped = 0;
always @(posedge clk) begin
	if (count == 4'd15) begin
		if (run) begin
			stopped <= {h, v};
			run     <= ~pause;
		end
		else if (!pause && {h, v} == stopped) run <= 1;
	end
	if (!rst_n) run <= 1;
end
`ifndef VERILATOR
wire cen_p = (count == 4'd15) & run;
wire cen_n = (count == 4'd7)  & run;
wire cpu_clk = clk, bus_clk = clk;
`else
// The simulation runs the processors' clocks only when they have something to
// do, to be faster: see sim/top.sv.
reg  cen_p, cen_n;
always @(posedge bus_clk) begin cen_p <= count[3] & run; cen_n <= ~count[3] & run; end
`endif
wire ay_cen = (count == 4'd3) & run;

reg [5:0] rst_cnt = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (count == 4'd15 && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- processors
// 0 the game, 1 and 2 samples (1 is all of the sound of VS Gong Fight), 3 music of Mission 660

wire [15:0] a[4];
wire  [7:0] d[4];
reg   [7:0] di[4];
wire  [3:0] m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire  [3:0] mem_wr = ~mreq_n & ~wr_n;
wire  [3:0] io_wr  = ~iorq_n & ~wr_n & m1_n;
wire  [3:0] ack    = ~iorq_n & ~m1_n;
reg   [3:0] irq = 0, nmi = 0;
reg   [3:0] cpu_rst_n = 0, int_n = 4'hF, nmi_n = 4'hF;
always @(posedge bus_clk) begin
	cpu_rst_n <= {rst_n & m660, rst_n & ~gong, rst_n, rst_n};
	int_n     <= ~irq;
	nmi_n     <= ~nmi;
end

genvar i;
generate for (i = 0; i < 4; i = i + 1) begin : z80
	T80pa cpu
	(
		.RESET_n(cpu_rst_n[i]), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
		.WAIT_n(1'b1), .INT_n(int_n[i]), .NMI_n(nmi_n[i]), .BUSRQ_n(1'b1),
		.M1_n(m1_n[i]), .MREQ_n(mreq_n[i]), .IORQ_n(iorq_n[i]), .RD_n(rd_n[i]), .WR_n(wr_n[i]),
		.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
		.A(a[i]), .DI(di[i]), .DO(d[i]),
		.REG(), .DIRSet(1'b0), .DIR(212'd0),
		.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
	);
end endgenerate

// ---------------------------------------------------------------- main processor
//   C000-CFFF work memory
//   D000-D9FF protection chip, reads only. VS Gong Fight: A000-A1FF
//   E000-E3FF characters
//   E400-E7FF scroll and colour of the columns. VS Gong Fight: sprites
//   E800-EFFF tiles. VS Gong Fight: sound command
//   F000-F3FF sprites. VS Gong Fight: colour of the characters
//   F400      sound commands
//   F800      inputs, scroll, background colour
//   FC00      switches (74LS259)

wire [15:0] ma  = a[0];
wire  [7:0] mdo = d[0];
reg         mwr_old = 0;
wire        mwr = mem_wr[0] & ~mwr_old;                     // one clock per write
always @(posedge clk) mwr_old <= mem_wr[0];

wire sel_work = (ma[15:12] == 4'hC);
wire sel_chr  = (ma[15:10] == 6'b111000);
wire sel_e4   = (ma[15:10] == 6'b111001);
wire sel_e8   = (ma[15:11] == 5'b11101);
wire sel_f0   = (ma[15:10] == 6'b111100);
wire sel_f4   = (ma[15:10] == 6'b111101);
wire sel_f8   = (ma[15:10] == 6'b111110);
wire sel_fc   = (ma[15:10] == 6'b111111);
wire sel_col  = sel_e4 & ~gong;
wire sel_bg   = sel_e8 & ~gong;
wire sel_obj  = gong ? sel_e4 : sel_f0;

reg  [7:0] latch = 0;
reg  [7:0] scroll_x = 0, scroll_y = 0, back_colour = 0;
reg  [4:0] chr_colour = 0;
reg  [7:0] cmd1 = 0, cmd2 = 0, cmd3 = 0;
wire       nmi_on  = latch[1];
wire       flip_on = latch[0] & ~gong;
wire [1:0] bank    = gong ? {1'b0, latch[4]} : {latch[7], latch[2]};

always @(posedge clk) begin
	if (mwr) begin
		if (sel_fc) latch[ma[2:0]] <= mdo[0];
		if (sel_f8 && !gong) case (ma[1:0])
			2'd1: back_colour <= mdo;
			2'd2: scroll_y    <= mdo;
			2'd3: scroll_x    <= mdo;
			default: ;
		endcase
		if (sel_f0 && gong) chr_colour <= mdo[4:0];
	end
	if (!rst_n) begin latch <= 0; scroll_x <= 0; scroll_y <= 0; back_colour <= 0; chr_colour <= 0; end
end

// The picture has ended: the game's processor gets its interrupt, if it is on.
wire      vbl_start = ce_pix && (h == 9'd383) && (v == 9'd223);
reg [8:0] nmi_len = 0;                                      // about 10 us
always @(posedge clk) begin
	if (run) begin
		if (nmi_len != 0) nmi_len <= nmi_len - 1'd1;
		if (vbl_start && nmi_on) nmi_len <= 9'd511;
	end
	if (!nmi_on || !rst_n) nmi_len <= 0;
	nmi[0] <= (nmi_len != 0);
	irq[0] <= 0;
end

// ---------------------------------------------------------------- sound commands

wire cmd_gong = mwr & gong & (ma == 16'hE800);
wire cmd_a = mwr & sel_f4 & ~gong & (ma[9:2] == 0) & (ma[1:0] == 2'd1);
wire cmd_b = mwr & sel_f4 & ~gong & (ma[9:2] == 0) & (ma[1:0] == 2'd2);
wire cmd_c = mwr & sel_f4 &  m660 & (ma[9:2] == 0) & (ma[1:0] == 2'd3);

always @(posedge clk) begin
	if (ack[1]) irq[1] <= 0;
	if (ack[2]) irq[2] <= 0;
	if (ack[3]) irq[3] <= 0;
	if (m660 ? cmd_c : cmd_a) begin cmd1 <= mdo; irq[1] <= 1; end
	if (cmd_b)                begin cmd2 <= mdo; irq[2] <= 1; end
	if (m660 & cmd_a)         begin cmd3 <= mdo; irq[3] <= 1; end
	if (cmd_gong)             cmd1 <= mdo;
	if (!rst_n) begin irq[3:1] <= 0; cmd1 <= 0; cmd2 <= 0; cmd3 <= 0; end
end

// VS Gong Fight: each command and a clock of about 180 Hz interrupt the sound
// program. The source of that clock on the board is not known. Here it is every
// 88th line, three times per picture. A free clock would now and then meet a
// command, and the program loses the one that comes second.
// Mission 660: the end of the picture interrupts the music program.
wire       tick = ce_pix && (h == 9'd383) && (v == 9'd223 || v == 9'd135 || v == 9'd47);
reg        tick_on = 0;
reg  [9:0] snd_nmi_len = 0;
wire       gong_wr = mem_wr[1] & gong;
always @(posedge clk) begin
	if (gong_wr && a[1][15:13] == 3'b100) tick_on <= (d[1] != 0);
	if (snd_nmi_len != 0 && run) snd_nmi_len <= snd_nmi_len - 1'd1;
	if (cmd_gong || (tick && tick_on && run)) snd_nmi_len <= 10'd511;
	nmi[1] <= (snd_nmi_len != 0) & gong;
	nmi[2] <= 0;
	if (run) nmi[3] <= vb & m660;
	if (!rst_n) begin tick_on <= 0; snd_nmi_len <= 0; end
end

// ---------------------------------------------------------------- memories

wire [7:0] mrom_q, work_q, chr_q, col_q, bg_q, obj_q;
wire [7:0] v_chr_q, v_col_q, v_bg_q, v_obj_q;
wire [9:0] v_chr_a, v_col_a, v_obj_a;
wire [10:0] v_bg_a;

dpram #(16) main_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr < 19'h0C000)), .a_dout(), .b_addr(ma), .b_dout(mrom_q));
dpram #(12) work_ram (.clk(clk), .a_addr(ma[11:0]), .a_din(mdo), .a_we(mwr & sel_work), .a_dout(work_q), .b_addr(12'd0), .b_dout());
dpram #(10) chr_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_chr),  .a_dout(chr_q),  .b_addr(v_chr_a), .b_dout(v_chr_q));
dpram #(10) col_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_col),  .a_dout(col_q),  .b_addr(v_col_a), .b_dout(v_col_q));
dpram #(11) bg_ram   (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_bg),   .a_dout(bg_q),   .b_addr(v_bg_a),  .b_dout(v_bg_q));
dpram #(10) obj_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_obj),  .a_dout(obj_q),  .b_addr(v_obj_a), .b_dout(v_obj_q));

// The protection chip always gives the same answers, as far as the programs show.
reg [7:0] prot;
always @(*) begin
	prot = 8'h00;
	if (gong) case (ma)
		16'hA006: prot = (game[3:2] == 2'd2) ? 8'hC0 : 8'h80;
		16'hA100: prot = (game[3:2] == 2'd2) ? 8'h6A : (game[3:2] == 2'd1) ? 8'h63 : 8'hAA;
		default: ;
	endcase
	else case (ma)
		16'hD803: prot = (m660 && game[3:2] == 2'd0) ? 8'h53 : 8'h6B;
		16'hD806: prot = 8'h40;
		16'hD900: prot = 8'h6A;
		16'hD938: prot = 8'hFB;
		default: ;
	endcase
end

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
	if (!iorq_n[0])             di[0] <= m1_n[0] ? 8'h00 : 8'hFF;
	else if (ma < (gong ? 16'h8000 : 16'hC000)) di[0] <= mrom_q;
	else if (sel_work)          di[0] <= work_q;
	else if (sel_chr)           di[0] <= chr_q;
	else if (sel_obj)           di[0] <= obj_q;
	else if (sel_col)           di[0] <= col_q;
	else if (sel_bg)            di[0] <= bg_q;
	else if (sel_f8)            di[0] <= port;
	else                        di[0] <= prot;
end

// ---------------------------------------------------------------- sound processors
//             program    memory     command  converter
// kind 0      0000-3FFF  7F00-7FFF  6000     6002
// Mission 660 0000-3FFF  8000-87FF  C000     C002    (3: 0000-7FFF, no converter, 4 bytes at FFFC)
// VS Gong F.  0000-3FFF  6000-63FF  8000     A000

wire [7:0] srom_q[4], sram_q[4];
dpram #(14) rom1 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:14] == 5'd3)), .a_dout(), .b_addr(a[1][13:0]), .b_dout(srom_q[1]));
dpram #(14) rom2 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:14] == 5'd4)), .a_dout(), .b_addr(a[2][13:0]), .b_dout(srom_q[2]));
dpram #(15) rom3 (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[18:15] == 4'd3)), .a_dout(), .b_addr(a[3][14:0]), .b_dout(srom_q[3]));
assign srom_q[0] = 0;
assign sram_q[0] = 0;

reg  [7:0] dac1 = 0, dac2 = 0;
wire [3:1] s_ram, s_cmd, s_dac;
generate for (i = 1; i < 4; i = i + 1) begin : snd
	assign s_ram[i] = m660 ? (a[i][15:11] == 5'b10000) || (i == 3 && &a[i][15:2]) :
	                  gong ? (a[i][15:10] == 6'b011000) : (a[i][15:8] == 8'h7F);
	assign s_cmd[i] = (a[i] == (m660 ? 16'hC000 : gong ? 16'h8000 : 16'h6000));
	assign s_dac[i] = (a[i] == (m660 ? 16'hC002 : gong ? 16'hA000 : 16'h6002));
	// the four bytes at FFFC get a place of their own above the 2 KB
	wire [11:0] ra = {m660 & a[i][14], a[i][10:0]};
	dpram #(i == 3 ? 12 : 11) ram (.clk(clk), .a_addr(ra), .a_din(d[i]), .a_we(mem_wr[i] & s_ram[i]), .a_dout(sram_q[i]), .b_addr(12'd0), .b_dout());
	wire [7:0] cmd = (i == 1) ? cmd1 : (i == 2) ? cmd2 : cmd3;
	always @(posedge bus_clk)
		di[i] <= !iorq_n[i] ? (m1_n[i] ? 8'h00 : 8'hFF) :
		         (a[i][15:14] == 2'b00 || (i == 3 && !a[i][15])) ? srom_q[i] :
		         s_ram[i] ? sram_q[i] : s_cmd[i] ? cmd : 8'h00;
end endgenerate

always @(posedge clk) begin
	if (mem_wr[1] & s_dac[1]) dac1 <= d[1];
	if (mem_wr[2] & s_dac[2]) dac2 <= d[2];
	if (!rst_n) begin dac1 <= 0; dac2 <= 0; end
end

// Port 0 address, port 1 data
wire       ay_wr   = m660 ? io_wr[3] : gong ? io_wr[1] : io_wr[0];
wire [7:0] ay_port = m660 ? a[3][7:0] : gong ? a[1][7:0] : ma[7:0];
wire [7:0] ay_d    = m660 ? d[3] : gong ? d[1] : mdo;
wire       ay_on   = ay_wr & (ay_port[7:1] == 0);
wire       ay_reg  = ~ay_port[0];
wire [9:0] ay_sound;

// The chip plays period 0 like period 1. VS Gong Fight uses it for noise, jt49's default mutes it.
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_on), .bc1(ay_on & ay_reg), .din(ay_d),
	.sel(1'b1), .dout(), .sound(ay_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(),
	.IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// Balance as in MAME: the full range of a converter is four times one voice of
// the AY. The amplifier is coupled through capacitors, so the level is centred
// slowly.
wire signed [17:0] raw = $signed({4'd0, ay_sound, 4'd0}) + $signed({4'd0, dac1, 6'd0}) + $signed({4'd0, dac2, 6'd0});
reg  signed [35:0] level = 0;                               // about 7 Hz
wire signed [17:0] ac  = raw - $signed(level[33:16]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = !run ? 16'd0 : (ac > 18'sd32767) ? 16'h7FFF : (ac < -18'sd32768) ? 16'h8000 : ac[15:0];

// ---------------------------------------------------------------- picture

wire [23:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .gong(gong), .big(m660), .flip(flip ^ flip_on), .h(h), .v(v),
	.scroll_x(scroll_x), .scroll_y(scroll_y), .back_colour(back_colour), .chr_bank(bank), .chr_colour(chr_colour),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.chr_a(v_chr_a), .chr_q(v_chr_q), .col_a(v_col_a), .col_q(v_col_q), .bg_a(v_bg_a), .bg_q(v_bg_q), .obj_a(v_obj_a), .obj_q(v_obj_q),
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
