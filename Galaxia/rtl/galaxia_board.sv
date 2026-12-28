//============================================================================
//  Zaccaria boards of 1979 and 1980: Galaxia and Astro Wars
//
//  Signetics 2650A, three 2636 (Astro Wars: one) for the objects and tones,
//  32 x 32 characters, one missile per line and a star field.
//
//  clk is 57.27 MHz, 4 times the crystal. Processor clk / 32, dots clk / 12.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module galaxia_board #(parameter MAME = 0)     // simulation only: whole screens and interrupts at MAME's times
(
	input             clk,
	input             reset,
	input             pause,

	input             astro,        // Astro Wars
	input             in0_mem,      // Galaxia set 2: first input port at 7214
	input             osd_flip,     // added: turn the picture
	input             fast,         // added: 284 instead of 312 lines
	input             short_line,   // added: shorter picture

	input             rom_wr,
	input      [14:0] rom_addr,     // 0000-3FFF program, 4000 characters, 4800 colour PROM
	input       [7:0] rom_data,

	input       [7:0] in0,
	input       [7:0] in1,
	input       [7:0] dsw0,
	input       [7:0] dsw1,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	input             sim_cpu,      // only with MAME = 1
	input             sim_raster,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output     [15:0] audio
);

reg rst = 1;
always @(posedge clk) rst <= reset;

// ---------------------------------------------------------------- raster
//
// The sync chip (2621) counts 227 periods of 16 clk per line. 44 of them are
// the horizontal reset; the picture ends where that starts.
//
//   clk in the line   0-2783 picture, 2880-3151 sync, back to 0 at 3632
//   lines             0-271 picture, 270-311 vertical reset, 282-285 sync

localparam [11:0] H_TOTAL = 12'd3632, H_PIC = 12'd2784, HS_START = 12'd2880, HS_LEN = 12'd272;
localparam  [8:0] V_PIC = 9'd272, V_RESET = 9'd270;

reg  [11:0] hc = 0;
reg   [8:0] v = 0;
wire        run_raster = (MAME == 0) || sim_raster;

// Pause and the added settings change at one place only, between the picture
// and the vertical sync. So the game goes on after a pause at the very point of
// the screen where it stopped, and no sync pulse is lost, doubled or cut.
reg         halt = 0, flip = 0, fewer = 1, shorten = 0;
reg   [3:0] h_pos = 0, v_pos = 0;
wire        settle = run_raster && (v == V_PIC + 1'd1) && (hc == H_PIC + 12'd16);
always @(posedge clk) begin
	if (settle) begin
		halt <= pause;
		flip <= osd_flip;
		fewer <= fast;
		shorten <= short_line;
		h_pos <= h_adj;
		v_pos <= v_adj;
	end
	if (rst) halt <= 0;
end

reg   [1:0] sub = 0;                // third of a dot
reg   [7:0] x = 0;
wire        tick = run_raster && (hc[1:0] == 2'd3);   // 14.3 MHz
wire        h_end = (hc == H_TOTAL - 1'd1);
wire  [8:0] v_total = fewer ? 9'd284 : 9'd312;
wire  [8:0] v_next = (v >= v_total - 1'd1) ? 9'd0 : v + 1'd1;
wire        hb = (hc >= H_PIC);
wire        vb = (v >= V_PIC);

always @(posedge clk) if (run_raster) begin
	hc <= h_end ? 12'd0 : hc + 1'd1;
	if (h_end) begin v <= v_next; sub <= 0; x <= 0; end
	else if (tick) begin
		sub <= (sub == 2'd2) ? 2'd0 : sub + 1'd1;
		if (sub == 2'd2) x <= x + 1'd1;
	end
end

// The dots of the object chip in Astro Wars are 4/3 as wide as the others,
// so its picture needs three samples per dot.
wire ce_dot = tick && (astro || sub == 2'd2);

wire vrst = (v >= V_RESET);
// The programs look for this level after their interrupt routine. With fewer
// lines it still has to last as long as on the board (42 lines).
wire sense = vrst || (fewer && v < 9'd28);
reg  vrst_old;
always @(posedge clk) vrst_old <= vrst;

// position in the picture before turning
wire [7:0] sx = flip ? 8'd231 - x : x;
wire [8:0] sy = flip ? 9'd271 - v : v;
wire [1:0] ss = flip ? 2'd2 - sub : sub;
wire [8:0] ny = flip ? 9'd271 - v_next : v_next;
wire [9:0] u  = {1'b0, sx, 1'b0} + {2'b00, sx} + ss;             // thirds of a dot

wire line_prep = run_raster && (hc == H_PIC + 12'd8);

// ---------------------------------------------------------------- processor

reg  [4:0] cdiv;
reg        ce_cpu;
always @(posedge clk) begin
	if (MAME == 0) begin
		if (~halt) cdiv <= cdiv + 1'd1;
		ce_cpu <= (cdiv == 5'd31) & ~halt;
	end
	else begin
		cdiv <= sim_cpu ? ((cdiv == 5'd3) ? 5'd0 : cdiv + 1'd1) : cdiv;
		ce_cpu <= sim_cpu && cdiv == 5'd3;
	end
end

wire [14:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        cpu_rd, cpu_wr, cpu_mem, cpu_ext, cpu_dc, inta, flag, opcode;
reg         irq;
s2650 #(.RETC_LONG(MAME)) cpu
(
	.clk(clk), .reset(rst), .ce(ce_cpu),
	.addr(a), .dout(cpu_do), .din(cpu_di), .rd(cpu_rd), .wr(cpu_wr),
	.mem(cpu_mem), .ext(cpu_ext), .dc(cpu_dc), .opcode(opcode),
	.int_req(irq), .inta(inta), .sense(sense), .flag(flag)
);

always @(posedge clk) begin
	if (rst || (inta && cpu_rd)) irq <= 0;
	if (vrst && !vrst_old && !rst && !halt) irq <= 1;
end

// ---------------------------------------------------------------- memory
//
//            Galaxia            Astro Wars
//   1400     missiles           work RAM
//   1500     object chip 1      object chip
//   1600     object chip 2
//   1700     object chip 3
//   1800     colours, or characters with FLAG on
//   1C00     work RAM           missiles

wire mem_wr = cpu_wr & cpu_mem & ~inta;
wire mem_rd = cpu_rd & cpu_mem & ~inta;
wire upper  = (a[12:10] >= 3'd5);                    // 1400-1FFF of every 8K
wire rom_sel = ~upper & ~a[14];
wire s14 = upper & (a[11:8] == 4'h4);
wire [2:0] pvi_sel;
assign pvi_sel[0] = upper & (a[11:8] == 4'h5);
assign pvi_sel[1] = upper & (a[11:8] == 4'h6) & ~astro;
assign pvi_sel[2] = upper & (a[11:8] == 4'h7) & ~astro;
wire scr_sel = upper & (a[11:10] == 2'b10);
wire s1c = upper & (a[11:10] == 2'b11) & (~astro | (a[9:8] == 2'b00));
wire ram_sel = astro ? s14 : s1c;
wire mis_sel = astro ? s1c : s14;

wire [7:0] rom_q, ram_q, mis_q, chr_q, col_q;
wire [7:0] pvi_q[0:2];
wire [7:0] v_mis, v_chr, v_col;

dpram #(14) rom
(
	.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[14]), .a_dout(),
	.b_addr(a[13:0]), .b_dout(rom_q)
);
dpram #(10) ram
(
	.clk(clk), .a_addr({a[9:8] & {2{~astro}}, a[7:0]}), .a_din(cpu_do), .a_we(mem_wr & ram_sel), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);
dpram #(8) missiles
(
	.clk(clk), .a_addr(a[7:0]), .a_din(cpu_do), .a_we(mem_wr & mis_sel), .a_dout(mis_q),
	.b_addr(sy[7:0]), .b_dout(v_mis)
);

wire       scrolled = (sx[7:5] != 3'd0) && (sx[7:5] <= 3'd5);
reg  [7:0] scroll;
wire [7:0] ty = sy[7:0] + (scrolled ? scroll : 8'd0);
dpram #(10) characters
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & scr_sel & flag), .a_dout(chr_q),
	.b_addr({ty[7:3], sx[7:3]}), .b_dout(v_chr)
);
dpram #(10) colours
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & scr_sel & ~flag), .a_dout(col_q),
	.b_addr({ty[7:3], sx[7:3]}), .b_dout(v_col)
);

// Galaxia set 2 counts a coin on every screen on which the contact is closed.
// So there each press closes it for one screen of the game, however long it is.
reg  [1:0] coin_old = 0, coin_wait = 0, coin = 0;
always @(posedge clk) begin
	coin_old <= in0[3:2];
	coin_wait <= coin_wait | (in0[3:2] & ~coin_old);
	if (settle && !pause) begin
		coin <= coin_wait;
		coin_wait <= in0[3:2] & ~coin_old;
	end
	if (rst) begin coin <= 0; coin_wait <= 0; end
end
wire [7:0] in0_set2 = (MAME != 0) ? in0 : {in0[7:4], coin, in0[1:0]};

wire in0_here = in0_mem & (a == 15'h7214);
reg [7:0] coll;
always @(posedge clk) begin
	if (inta)           cpu_di <= 8'h03;
	else if (!cpu_mem) begin
		if (cpu_ext) case (a[2:0])
			3'd0: cpu_di <= in0_mem ? 8'h00 : in0;
			3'd2: cpu_di <= in1;
			3'd5: cpu_di <= 8'hFF;
			3'd6: cpu_di <= dsw0;
			3'd7: cpu_di <= dsw1;
			default: cpu_di <= 8'h00;
		endcase
		else cpu_di <= cpu_dc ? 8'h00 : coll;
	end
	else if (in0_here)   cpu_di <= in0_set2;
	else if (rom_sel)    cpu_di <= rom_q;
	else if (ram_sel)    cpu_di <= ram_q;
	else if (mis_sel)    cpu_di <= mis_q;
	else if (scr_sel)    cpu_di <= flag ? chr_q : col_q;
	else if (pvi_sel[0]) cpu_di <= pvi_q[0];
	else if (pvi_sel[1]) cpu_di <= pvi_q[1];
	else if (pvi_sel[2]) cpu_di <= pvi_q[2];
	else                 cpu_di <= 8'h00;
end

reg [7:0] ctrl, snd;                // ctrl: 5 stars, 4-3 sound, 2-0 coin counters. snd: 5-0 sound
always @(posedge clk) begin
	if (rst) begin ctrl <= 0; snd <= 0; scroll <= 0; end
	else if (cpu_wr && !cpu_mem) begin
		if (cpu_ext) begin if (a[2:0] == 3'd0) scroll <= cpu_do; end
		else if (cpu_dc) snd <= cpu_do;
		else ctrl <= cpu_do;
	end
end

// ---------------------------------------------------------------- objects

// In Astro Wars the chip has a clock of its own, 3.58 MHz, so its dots are
// 4/3 as wide. MAME takes 256/196 and paints some of them twice; the
// simulation can do the same to compare the pictures.
wire [16:0] mame_lo = {1'b0, sx, 1'b0} * 17'd98 + 17'd157;
wire [16:0] mame_hi = ({9'd0, sx} + 17'd1) * 17'd196 - 17'd1;
wire  [8:0] mame_x  = (sub == 0) ? {1'b0, mame_lo[15:8]} : {1'b0, mame_hi[15:8]};
wire [8:0] pvi_x = !astro ? {1'b0, sx} + 9'd26 : (MAME != 0) ? mame_x + 9'd8 : 9'((u + 10'd32) >> 2);
wire       in_picture = tick & ~hb & ~vb & ~halt;      // collisions count
wire [2:0] drawn, tone;
wire [2:0] pcol[0:2];
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : pvi
	s2636 #(.VRLE(MAME == 0)) chip
	(
		.clk(clk), .reset(rst), .pause(halt),
		.addr(a[7:0]), .din(cpu_do), .dout(pvi_q[g]), .wr(mem_wr & pvi_sel[g]), .rd(mem_rd & pvi_sel[g]),
		.vrst(vrst), .line_prep(line_prep), .first(v_next == 9'd3), .line_off(ny < 9'd3 || v_next >= V_PIC),
		.flip(flip), .line(ny),
		.px(pvi_x), .ce(in_picture), .drawn(drawn[g]), .color(pcol[g]), .tone(tone[g])
	);
end endgenerate

// ---------------------------------------------------------------- stars

reg [8:0] star_x;
always @(posedge clk) begin
	if (rst) star_x <= 0;
	else if (run_raster && h_end && v == V_PIC - 9'd1 && !halt) star_x <= (star_x == 9'd479) ? 9'd0 : star_x + 1'd1;
end
wire       star;
wire [5:0] star_col;
stars stars
(
	.clk(clk), .reset(rst), .line_prep(line_prep), .y(ny), .scroll(star_x),
	.x(sx), .star(star), .color(star_col)
);
wire star_on = star & ctrl[5] & (sy[4] ^ sy[8] ^ sx[5]);

// ---------------------------------------------------------------- characters
//
// sx and sy change on a tick; the character is there one clk later, its dots
// after two, all in time for the next tick.

wire [7:0] gfx1_q, gfx2_q;
wire [9:0] gfx_a = {v_chr[6:0], ty[2:0]};
dpram #(10) gfx1
(
	.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:10] == 5'b10000), .a_dout(),
	.b_addr(gfx_a), .b_dout(gfx1_q)
);
dpram #(10) gfx2
(
	.clk(clk), .a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[14:10] == 5'b10001), .a_dout(),
	.b_addr(gfx_a), .b_dout(gfx2_q)
);

wire       below = sy[8];                                  // no characters under line 255
wire [2:0] bitn  = ~sx[2:0];
wire [1:0] dot   = below ? 2'b00
                 : astro ? {1'b0, v_chr[7] ? gfx2_q[bitn] : gfx1_q[bitn]}
                 :         {gfx2_q[bitn], gfx1_q[bitn]};

// Two readings of the colour PROM are kept in registers.
reg [2:0] pal_bg[0:15], pal_ob[0:15];
always @(posedge clk) if (rom_wr && rom_addr[14:9] == 6'b100100) begin
	if (rom_addr[4:0] == 0) pal_bg[{rom_addr[5], rom_addr[6], rom_addr[7], rom_addr[8]}] <= rom_data[2:0];
	if (rom_addr[8:4] == 0) pal_ob[rom_addr[3:0]] <= ~rom_data[2:0];
end

wire [7:0] m_at  = ~v_mis - 8'd8;                          // the missile covers the 4 dots up to here
wire [7:0] m_d   = m_at - sx;
wire       missile = ~below && (v_mis != 0) && ~(m_at >= 8'd248) && (m_d < 8'd4) && (sx <= m_at);

wire       any  = |drawn;
wire [2:0] ocol = ({3{drawn[0]}} & pcol[0]) | ({3{drawn[1]}} & pcol[1]) | ({3{drawn[2]}} & pcol[2]);
wire [2:0] bg3  = astro ? ~v_col[2:0] : {pal_bg[{v_col[1:0], dot}][0], pal_bg[{v_col[1:0], dot}][1], pal_bg[{v_col[1:0], dot}][2]};
wire [2:0] ob3  = astro ? {ocol[0], ocol[1], ocol[2]} : pal_ob[{1'b0, ocol}];     // red, green, blue

reg [23:0] rgb_i;
reg        hs, vs;
always @(posedge clk) if (tick) begin
	if (hb | vb | vs)   rgb_i <= 24'd0;
	else if (any)       rgb_i <= {{8{ob3[2]}}, {8{ob3[1]}}, {8{ob3[0]}}};
	else if (missile)   rgb_i <= 24'hFFFFFF;
	else if (dot != 0)  rgb_i <= {{8{bg3[2]}}, {8{bg3[1]}}, {8{bg3[0]}}};
	else if (star_on)   rgb_i <= {{4{star_col[5:4]}}, {4{star_col[3:2]}}, {4{star_col[1:0]}}};
	else                rgb_i <= 24'd0;
end

// Collisions stay until the program reads the data port.
wire hit_bg = (dot != 0);
wire [7:0] coll_now = astro
	? {6'd0, missile & hit_bg, drawn[0] & hit_bg}
	: {missile & hit_bg, drawn[2] & hit_bg, drawn[1] & hit_bg, 1'b0, any & missile,
	   drawn[2] & drawn[0], drawn[1] & drawn[2], drawn[0] & drawn[1]};
always @(posedge clk) begin
	if (rst || (cpu_rd && !cpu_mem && !cpu_ext && cpu_dc)) coll <= in_picture ? coll_now : 8'd0;
	else if (in_picture) coll <= coll | coll_now;
end

// ---------------------------------------------------------------- blanking and sync

wire [11:0] hs_at = HS_START - {{5{h_pos[3]}}, h_pos, 3'd0};
// With 284 lines tubes don't show all 272 of the picture. The games use lines 16
// to 255, and the sync just before line 0 brings those close to the middle.
wire  [8:0] vs_line = (fewer ? 9'd280 : 9'd282) - {{5{v_pos[3]}}, v_pos};
wire  [8:0] vs_at = (vs_line >= v_total) ? vs_line - v_total : vs_line;
reg   [8:0] hs_cnt;
reg   [1:0] vs_cnt;
always @(posedge clk) if (run_raster) begin
	if (hc == hs_at) begin
		hs <= 1; hs_cnt <= HS_LEN[8:0] - 1'd1;
		if (v == vs_at) begin vs <= 1; vs_cnt <= fewer ? 2'd2 : 2'd3; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vs <= 0;
	end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hs <= 0;
end
reg hblank_i, vblank_i, hsync_i, vsync_i;
always @(posedge clk) if (tick) begin
	hblank_i <= hb;
	vblank_i <= vb;
	hsync_i  <= hs;
	vsync_i  <= vs;
end

shorter shorter
(
	.clk(clk), .enable(shorten), .thirds(astro),
	.ce_in(ce_dot), .rgb_in(rgb_i), .hblank_in(hblank_i), .vblank_in(vblank_i), .hsync_in(hsync_i), .vsync_in(vsync_i),
	.ce_out(ce_pix), .rgb_out(rgb), .hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);

// ---------------------------------------------------------------- sound

// Only the first object chip is wired to the sound board. Its line counter
// also gives the time for the noise.
sound sound
(
	.clk(clk), .reset(rst), .pause(halt), .line(line_prep), .tone(tone[0]), .ctrl(snd[5:0]), .audio(audio)
);

endmodule
