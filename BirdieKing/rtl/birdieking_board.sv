//============================================================================
//  Taito Birdie King, Birdie King 2 and Birdie King 3
//
//  Follows the schematics of Birdie King II. Registers and the Birdie King 3
//  sub board as documented by MAME (bking.cpp, taito68705.cpp).
//
//  Main CPU: 0000-7FFF ROM, 8000-8FFF RAM (1 KB), 9000-97FF background tiles
//
//  ROM image: 00000 main CPU, 08000 sound CPU, 0B000 extra ROM (game 3),
//  0C000 tiles, 12000 crow, 12800 ball 1, 13000 ball 2, 13800 MCU (game 3),
//  14000 colours, 14200 collisions
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Tile, balls and crow go to the colour PROM together, so it decides the colour where they
// overlap, from the schematics; this differs from MAME, which draws them one over the other.
//
// The processor waits for the tile RAM, from the schematics of Birdie King II; MAME does not
// model this.
module birdieking_board #(parameter MAME_TIMING = 0, FAST = 0)   // both for the simulation only
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,       // taken and released at one place of the picture
	output reg        stop,        // the board is paused, for whole pictures. The picture goes on
	input             game3,

	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,         // coin slots 1 and 2, active high
	input       [7:0] in1,         // start, service, tilt, active low
	input       [7:0] dsw_a,
	input       [7:0] dsw_b,
	input       [7:0] dsw_c,
	input       [7:0] track_x0,    // trackball counters of player 1 and 2
	input       [7:0] track_y0,
	input       [7:0] track_x1,
	input       [7:0] track_y1,

	input             sound_raw,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,
	output     [15:0] audio
);

// ---------------------------------------------------------------- clocks
reg [5:0] div = FAST ? 6'd3 : 6'd0;                  // FAST: clk is 12 MHz
always @(posedge clk) div <= div + (FAST ? 6'd4 : 6'd1);
assign ce_pix  = &div[2:0];                          // 6 MHz
wire cpu_cen_p = ~stop & (div[3:0] == 4'd15);       // 3 MHz, two phases
wire cpu_cen_n = ~stop & (div[3:0] == 4'd7);
wire cen_1m5   = ~stop & (div[4:0] == 5'd31);
wire cen_mcu   = ~stop & (div[5:0] == 6'd63);       // 750 kHz

wire [8:0] h, v;
wire       visible, line_end, vblank_start, pause_point;
video_timing #(MAME_TIMING) timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .visible(visible), .line_end(line_end), .vblank_start(vblank_start), .pause_point(pause_point),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
wire frame = ce_pix & vblank_start & ~stop;

// A pause lasts whole pictures, so everything goes on as if it had not been there.
always @(posedge clk)
	if (reset) stop <= 0;
	else if (ce_pix & pause_point) stop <= pause;
wire pause_fix = ce_pix & pause_point & stop;

// ---------------------------------------------------------------- watchdog
reg  [6:0] wd_count;
reg  [7:0] wd_reset = 0;
wire       wd_wr;
always @(posedge clk) begin
	if (|wd_reset) wd_reset <= wd_reset - 1'd1;
	if (frame) begin
		wd_count <= wd_count + 1'd1;
		if (&wd_count) wd_reset <= 8'hFF;
	end
	if (wd_wr | reset) wd_count <= 0;
end
reg rst;
always @(posedge clk) rst <= reset | (|wd_reset);

// ---------------------------------------------------------------- main CPU
wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        mreq_n, iorq_n, rd_n, wr_n, m1_n, rfsh_n;
wire        wait_n;
reg         int_n;

always @(posedge clk) begin
	if (frame) int_n <= 0;
	if (~m1_n & ~iorq_n) int_n <= 1;
	if (rst) int_n <= 1;
end

T80pa cpu
(
	.RESET_n(~rst), .CLK(clk), .CEN_p(cpu_cen_p), .CEN_n(cpu_cen_n),
	.WAIT_n(wait_n), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(rfsh_n),
	.HALT_n(), .BUSAK_n(), .OUT0(1'b0), .A(a), .DI(din), .DO(dout),
	.R800_mode(1'b0), .REG(), .DIRSet(1'b0), .DIR(212'd0)
);

wire mem     = ~mreq_n & rfsh_n;
wire rom_cs  = mem & ~a[15];
wire ram_cs  = mem & (a[15:12] == 4'h8);
wire vram_cs = mem & (a[15:11] == 5'b10010);

// The video circuit has the tile RAM for 8 pixels at a time. The CPU waits
// for the next change. No new wait can start for 8 pixels after that.
reg       waiting, vram_old;
reg [3:0] hold;
always @(posedge clk) begin
	if (!stop) begin
	vram_old <= vram_cs;
	if (ce_pix && |hold) hold <= hold - 1'd1;
	if (vram_cs & ~vram_old & ~|hold) waiting <= 1;
	if (waiting & ce_pix & (h[2:0] == 3'd7)) begin
		waiting <= 0;
		hold    <= 4'd8;
	end
	end
	if (rst) {waiting, vram_old, hold} <= 0;
end
assign wait_n = MAME_TIMING || !(waiting | (vram_cs & ~vram_old & ~|hold));

// ---------------------------------------------------------------- ports
wire io    = ~iorq_n & m1_n;
wire io_wr = io & ~wr_n;
wire io_rd = io & ~rd_n;
reg  io_wr_old, io_rd_old;
always @(posedge clk) {io_wr_old, io_rd_old} <= {io_wr, io_rd};
wire out = io_wr & ~io_wr_old;                       // one pulse per access
wire in_end = io_rd_old & ~io_rd;

wire low  = out & (a[7:4] == 4'h0);
wire xld1 = low & (a[3:0] == 4'h0);
wire yld1 = low & (a[3:0] == 4'h1);
wire xld2 = low & (a[3:0] == 4'h2);
wire yld2 = low & (a[3:0] == 4'h3);
wire xld3 = low & (a[3:0] == 4'h4);
wire yld3 = low & (a[3:0] == 4'h5);
wire msk  = low & (a[3:0] == 4'h6);
assign wd_wr = low & (a[3:0] == 4'h7);
wire hclr = low & (a[3:0] == 4'hD);

reg [7:0] cont1, cont2, cont3;
reg [7:0] extra_lo, extra_hi;
reg [7:0] a_out;
always @(posedge clk) begin
	if (low) case (a[3:0])
		4'h8: cont1 <= dout;
		4'h9: cont2 <= dout;
		4'hA: cont3 <= dout;
		default: ;
	endcase
	if (out & game3 & (a[7:0] == 8'h8F)) extra_lo <= dout;
	if (out & game3 & (a[7:0] == 8'h6F)) extra_hi <= dout;
	if (io_rd) a_out <= a[7:0];
	if (rst) {cont1, cont2, cont3, extra_lo, extra_hi} <= 0;
end

wire       coin_on = cont1[0];     // COIN LOCK: 0 = no coins. The second slot also needs SW C 8 on 2 way (gates 5F, 6F)
wire       player2 = cont1[1];
wire [3:0] crow_pic = cont1[7:4];
wire       crow_inv = cont3[0];
wire [1:0] colour   = cont3[2:1];

// the picture turns only at the start of the vertical blanking
reg flip;
always @(posedge clk) if (rst) flip <= 0; else if (frame) flip <= cont1[2];

// ---------------------------------------------------------------- Birdie King 3 sub board
wire  [7:0] mcu_q, extra_q, mcu_rom_q;
wire  [1:0] mcu_status;
wire [10:0] mcu_a;
mcu mcu
(
	.clk(clk), .ce(cen_mcu), .reset(rst | ~game3),
	.host_wr(out & (a[7:0] == 8'h2F)), .host_rd(in_end & (a_out == 8'h2F)),
	.host_din(dout), .host_dout(mcu_q), .status(mcu_status),
	.rom_addr(mcu_a), .rom_data(mcu_rom_q)
);

// ---------------------------------------------------------------- memory
function automatic load(input [16:0] first, input [16:0] size);
	load = rom_wr && rom_addr >= first && rom_addr < first + size;
endfunction

wire  [7:0] main_q, ram_q, vram_q0, sound_q;
wire  [3:0] vram_q1;
wire [13:0] sound_a;
wire  [9:0] tile_pos;
wire  [7:0] tile_lo;
wire  [3:0] tile_hi;

dpram #(15) main_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(load(17'h00000, 17'h8000)), .a_dout(), .b_addr(a[14:0]), .b_dout(main_q));
dpram #(10) work_ram (.clk(clk), .a_addr(a[9:0]), .a_din(dout), .a_we(ram_cs & ~wr_n), .a_dout(ram_q), .b_addr(10'd0), .b_dout());
dpram #(10) vram_0 (.clk(clk), .a_addr(a[10:1]), .a_din(dout), .a_we(vram_cs & ~wr_n & ~a[0]), .a_dout(vram_q0), .b_addr(tile_pos), .b_dout(tile_lo));
dpram #(10, 4) vram_1 (.clk(clk), .a_addr(a[10:1]), .a_din(dout[3:0]), .a_we(vram_cs & ~wr_n & a[0]), .a_dout(vram_q1), .b_addr(tile_pos), .b_dout(tile_hi));

// ROMs of the other processors
wire [13:0] low_a = rom_addr[13:0];
dpram #(14) sound_rom (.clk(clk), .a_addr(low_a), .a_din(rom_data), .a_we(load(17'h08000, 17'h3000)), .a_dout(), .b_addr(sound_a), .b_dout(sound_q));
dpram #(12) extra_rom (.clk(clk), .a_addr(low_a[11:0]), .a_din(rom_data), .a_we(load(17'h0B000, 17'h1000)), .a_dout(), .b_addr({extra_hi[3:0], extra_lo}), .b_dout(extra_q));
dpram #(11) mcu_rom (.clk(clk), .a_addr(low_a[10:0]), .a_din(rom_data), .a_we(load(17'h13800, 17'h0800)), .a_dout(), .b_addr(mcu_a), .b_dout(mcu_rom_q));

wire [3:0] hit_q;
always @(*) begin
	din = 8'hFF;
	if (rom_cs)  din = main_q;
	if (ram_cs)  din = ram_q;
	if (vram_cs) din = a[0] ? {4'hF, vram_q1} : vram_q0;
	if (io) begin
		if (a[7:5] == 3'b000) case (a[4:0])
			5'h00: din = {6'd0, in0[1] & coin_on & dsw_c[7], in0[0] & coin_on};
			5'h01: din = in1;
			5'h02: din = dsw_a;
			5'h03: din = dsw_b;
			5'h04: din = dsw_c;
			5'h05: din = player2 ? track_x1 : track_x0;
			5'h06: din = player2 ? track_y1 : track_y0;
			default: din = {hit_q, 4'h0};
		endcase
		if (game3) case (a[7:0])
			8'h2F: din = mcu_q;
			8'h4F: din = {6'd0, mcu_status};
			8'h60: din = extra_q;
			8'h6F: din = 8'h31;                      // both ROM checks good
			default: ;
		endcase
	end
end

// ---------------------------------------------------------------- background
// Fetched for the 8 pixels of the current H, seen 8 pixels later.
wire [7:0] hf = h[7:0] ^ {8{flip}};
wire [7:0] vf = v[7:0] ^ {8{flip}};
assign tile_pos = {vf[7:3], hf[7:3]};
wire [12:0] tile_a = {tile_hi[1:0], tile_lo, vf[2:0] ^ {3{tile_hi[3]}}};
wire  [7:0] tile_q2, tile_q1, tile_q0;
dpram #(13) tiles_2 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(load(17'h0C000, 17'h2000)), .a_dout(), .b_addr(tile_a), .b_dout(tile_q2));
dpram #(13) tiles_1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(load(17'h0E000, 17'h2000)), .a_dout(), .b_addr(tile_a), .b_dout(tile_q1));
dpram #(13) tiles_0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(load(17'h10000, 17'h2000)), .a_dout(), .b_addr(tile_a), .b_dout(tile_q0));

reg [7:0] row2, row1, row0;
reg       row_flip;
always @(posedge clk) if (ce_pix && h[2:0] == 3'd7) begin
	{row2, row1, row0} <= {tile_q2, tile_q1, tile_q0};
	row_flip <= tile_hi[2] ^ flip;
end
wire [2:0] px   = h[2:0] ^ {3{row_flip}};
wire [2:0] tile = {row2[px], row1[px], row0[px]};

// ---------------------------------------------------------------- balls and crow
wire [3:0] row_1, row_2;
wire [7:0] ball_q1, ball_q2, crow_q;
wire [6:0] crow_a;
wire       ball1, ball2;
wire [1:0] crow_px;

// only the first 128 bytes of the ball ROMs are connected
dpram #(7) ball_rom1 (.clk(clk), .a_addr(rom_addr[6:0]), .a_din(rom_data), .a_we(load(17'h12800, 17'h80)), .a_dout(), .b_addr({cont2[2:0], row_1}), .b_dout(ball_q1));
dpram #(7) ball_rom2 (.clk(clk), .a_addr(rom_addr[6:0]), .a_din(rom_data), .a_we(load(17'h13000, 17'h80)), .a_dout(), .b_addr({cont2[5:3], row_2}), .b_dout(ball_q2));
dpram #(11) crow_rom (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(load(17'h12000, 17'h800)), .a_dout(), .b_addr({crow_pic, crow_a}), .b_dout(crow_q));

ball b1 (.clk(clk), .ce_pix(ce_pix), .visible(visible), .line_end(line_end), .pause_fix(pause_fix), .x_wr(xld1), .y_wr(yld1), .din(dout), .row(row_1), .rom(ball_q1), .pixel(ball1));
ball b2 (.clk(clk), .ce_pix(ce_pix), .visible(visible), .line_end(line_end), .pause_fix(pause_fix), .x_wr(xld2), .y_wr(yld2), .din(dout), .row(row_2), .rom(ball_q2), .pixel(ball2));
crow c  (.clk(clk), .ce_pix(ce_pix), .visible(visible), .line_end(line_end), .pause_fix(pause_fix), .x_wr(xld3), .y_wr(yld3), .din(dout), .inv(crow_inv),
	.rom_addr(crow_a), .rom(crow_q), .pixel(crow_px));

// ---------------------------------------------------------------- collisions
wire [7:0] hit_rom;
dpram #(5) hit_prom (.clk(clk), .a_addr(rom_addr[4:0]), .a_din(rom_data), .a_we(load(17'h14200, 17'h20)), .a_dout(), .b_addr({cont2[7:6], tile}), .b_dout(hit_rom));
pc3259 pc3259
(
	.clk(clk), .reset(rst), .ce_pix(ce_pix), .visible(visible & ~stop),
	.msk_wr(msk), .clr_wr(hclr), .ball1(ball1), .ball2(ball2), .colour_hit(hit_rom[0]),
	.h_tile(hf[7:3]), .v_tile(vf[7:3]), .sel(a[4:3]), .dout(hit_q)
);

// ---------------------------------------------------------------- colours
wire [7:0] pal;
dpram #(9) palette (.clk(clk), .a_addr(rom_addr[8:0]), .a_din(rom_data), .a_we(load(17'h14000, 17'h200)), .a_dout(), .b_addr({colour, crow_px, ball2, ball1, tile}), .b_dout(pal));

// 220, 390 and 820 ohm. Blue has no third bit and the same weights.
function automatic [7:0] level(input [2:0] b);
	level = (b[0] ? 8'd139 : 8'd0) + (b[1] ? 8'd79 : 8'd0) + (b[2] ? 8'd37 : 8'd0);
endfunction
always @(posedge clk) if (ce_pix)
	rgb <= visible ? {level(pal[2:0]), level(pal[5:3]), level({1'b0, pal[7:6]})} : 24'd0;

// ---------------------------------------------------------------- sound
sound_board #(MAME_TIMING) sound
(
	.clk(clk), .reset(rst), .cen_p(cpu_cen_p), .cen_n(cpu_cen_n), .cen_1m5(cen_1m5),
	.cmd_wr(low & (a[3:0] == 4'hB)), .cmd(dout), .mute(cont3[3]), .stop(stop), .raw(sound_raw),
	.rom_addr(sound_a), .rom_data(sound_q), .audio(audio)
);

endmodule
