//============================================================================
//  EFO Magnet System (Cedar hardware, 1987)
//
//  Main board, two picture boards, object board and sound board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cedarmagnet #(parameter EXTRA = 0, MAMECHECK = 0)
(
	input             clk,           // 40 MHz
	input             clk_ram,       // 80 MHz
	input             pll_locked,
	input             reset,
	input             pause,

	// loading: 00000 disk (f0000), f0000 boot ROM (2000)
	input             dl_wr,
	input      [20:0] dl_addr,
	input       [7:0] dl_data,
	output            dl_wait,
	output            ram_ready,

	// sectors that the programs wrote: 0000..0007 numbers, 0400..13FF their data. See SAVED SECTORS.
	input             nv_wr,         // only during reset
	input      [12:0] nv_addr,
	input       [7:0] nv_din,
	output reg  [7:0] nv_q,
	output reg        stopped = 0,   // the pause has begun
	output            saved,         // one clock, the program wrote a sector

	input       [7:0] in_p1, in_p2,  // active low
	input             coin1, coin2,  // active high
	input             test,          // active high
	output            test_rd,       // the program looks at it

	input             slow_video,    // 312 lines
	input       [1:0] shorter,       // 0 off, 1 6 %, 2 12 % shorter
	input             real_speed,    // 50 interrupts a second also with 282 lines
	input             turn,          // added: picture upside down
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output     [11:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   VIDEO TIMING   ////////////////////

reg [2:0] pdiv = 0;
wire      ce5 = pdiv == 3'd7;
always @(posedge clk) pdiv <= pdiv + 1'd1;

wire [8:0] h, v;
wire       hb, vb, hs, vs, line_end;
video_timing #(EXTRA) timing
(
	.clk(clk), .ce_pix(ce5), .slow(slow_video), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs), .line_end(line_end)
);
wire vbl_tick = line_end & (v == 9'd191);

// A pause begins and ends at the start of the vertical blanking, just after the interrupt of that picture.
// So the time between two interrupts stays the same for the processors, and none is lost or added.
always @(posedge clk) if (reset) stopped <= 0; else if (vbl_tick) stopped <= pause;

// With 282 lines, 282 of 312.x pictures get no interrupt of their own: the board runs at 50.08 Hz
reg  [8:0] phase = 0;
wire [9:0] phase_n = {1'b0, phase} + 10'd282;
wire       skip = real_speed & ~slow_video & (phase_n < 10'd312);
always @(posedge clk) if (vbl_tick & ~stopped) phase <= phase_n >= 10'd312 ? 9'(phase_n - 10'd312) : phase_n[8:0];
wire irq_tick = vbl_tick & ~skip & ~stopped;

// The vertical blanking as the main processor sees it, low. A picture without an interrupt does not show it either.
reg        skipped = 0;
always @(posedge clk) if (reset) skipped <= 0; else if (vbl_tick & ~stopped) skipped <= skip;
wire       blank_n = ~(v >= 9'd192) | skipped;

// The programs count on the time for one picture and on that of the vertical blanking. With 282 lines both are
// shorter, 90 lines of blanking instead of 120. So with 55 interrupts the main processor runs at 4.44 MHz and has
// the same time for each picture. The picture boards (6.67 MHz) and the object board (5.71 MHz), which only do
// what they are told, finish before the beam comes as they do with 312 lines. The sound board stays at 4 MHz.
wire [3:0] rate_m = ~slow_video & ~real_speed ? 4'd8 : 4'd9;
wire [3:0] rate_p = slow_video ? 4'd9 : 4'd5;
wire [3:0] rate_s = slow_video ? 4'd9 : 4'd6;

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        io_rd, io_wr_stb, io_rd_end, mem_rd, mem_wr, mem_wr_stb, mem_start, inta_end, fetch_end;
reg         irq = 0;
wire        main_late;
reg   [7:0] din;

cpu maincpu
(
	.clk(clk), .reset(reset), .pause(stopped), .rate(rate_m), .hold(main_late), .irq(irq), .wait_n(1'b1), .busrq(1'b0), .busak(),
	.a(a), .dout(dout), .din(din), .mem_rd(mem_rd), .mem_wr(mem_wr), .io_rd(io_rd), .io_wr(), .inta(),
	.mem_start(mem_start), .io_wr_stb(io_wr_stb), .mem_wr_stb(mem_wr_stb), .io_rd_end(io_rd_end), .inta_end(inta_end), .fetch_end(fetch_end), .ce()
);
always @(posedge clk) begin
	if (irq_tick) irq <= 1;
	if (inta_end | reset) irq <= 0;
end

////////////////////   PIO   ////////////////////

wire [7:0] pio0_q, pio1_q, pa48, pb48, pb49;
wire       run_p0, run_p1, run_sp, run_sn;
z80pio ic48
(
	.clk(clk), .reset(reset), .wr(io_wr_stb & a[7:2] == 6'b001000), .addr(a[1:0]), .din(dout), .dout(pio0_q),
	.pa_i({3'b111, blank_n, coin1, 2'b11, run_p0}), .pb_i({coin2, 2'b11, run_sp, 3'b111, run_p1}),
	.pa_o(pa48), .pb_o(pb48), .pa_wr(), .pb_wr()
);
z80pio ic49
(
	.clk(clk), .reset(reset), .wr(io_wr_stb & a[7:2] == 6'b010000), .addr(a[1:0]), .din(dout), .dout(pio1_q),
	.pa_i(8'hFF), .pb_i({3'b111, run_sn, 4'hF}), .pa_o(), .pb_o(pb49), .pa_wr(), .pb_wr()
);
// of each group of three: bit 0 runs (input), bit 1 let it run, bit 2 reset
wire [1:0] map = pa48[6:5];

////////////////////   MEMORY MAP   ////////////////////

reg  [7:0] port70 = 8'h03;
wire       sel_win = (map == 2'd2) & (a[15:14] == 2'b11);
wire       sel_rom = (map == 2'd3) | ((map == 2'd1) & (a[15:13] == 3'b111));
wire       sel_ram = ~sel_win & ~sel_rom;
wire       win_p0 = pa48[2:1] == 0, win_p1 = pb48[2:1] == 0, win_sp = pb48[6:5] == 0, win_sn = pb49[6:5] == 0;
wire [15:0] win_a = {pb49[3:2], a[13:0]};
wire  [1:0] sp_bank;
wire  [7:0] q_p0, q_p1, q_sn, q_ram, rom_q;

dpram #(13) bootrom
(
	.clk(clk), .a_addr(a[12:0]), .a_din(8'd0), .a_we(1'b0), .a_q(rom_q),
	.b_addr(dl_addr[12:0]), .b_din(dl_data), .b_we(dl_wr & (dl_addr[20:13] == 8'h78)), .b_q()
);

////////////////////   PROTECTION   ////////////////////

// A 7 bit shift register: every write to FFFF moves it on, a write to FF1A gets it out of zero
reg [6:0] lfsr = 0;
always @(posedge clk) begin
	if (mem_wr_stb & a == 16'hFFFF) lfsr <= {lfsr[5:0], lfsr[6] ^ lfsr[2]};
	if (mem_wr_stb & a == 16'hFF1A) lfsr <= lfsr | 7'd1;
	if (reset) lfsr <= 0;
end

////////////////////   PORTS   ////////////////////

wire [7:0] fdc_q;
always @* begin
	din = 8'h00;
	if (io_rd) casez (a[7:0])
		8'h19: din = 8'h04;
		8'b001000??: din = pio0_q;
		8'b010000??: din = pio1_q;
		8'b011000??: din = fdc_q;
		8'h64: din = in_p1;
		8'h68: din = in_p2;
		8'h6C: din = {~test, 7'h7F};
		8'h7C: din = MAMECHECK ? 8'h01 : {1'b0, lfsr};
		default: din = 8'h00;
	endcase
	else if (sel_rom) din = rom_q;
	else if (sel_win) din = (win_p0 ? q_p0 : 8'h00) | (win_p1 ? q_p1 : 8'h00) | (win_sp ? q_ram : 8'h00) | (win_sn ? q_sn : 8'h00);
	else din = q_ram;
end

reg [7:0] pal_addr = 0;
always @(posedge clk) begin
	if (io_wr_stb & a[7:0] == 8'h70) port70 <= dout;
	if (io_wr_stb & a[7:0] == 8'h78) pal_addr <= dout;
	if (reset) begin port70 <= 8'h03; pal_addr <= 0; end
end

////////////////////   OTHER BOARDS   ////////////////////

wire [7:0] hp = turn ? 8'd247 - h[7:0] : h[7:0];
wire [7:0] vp = turn ? 8'd191 - v[7:0] : v[7:0];
wire [7:0] pix_p0, pix_p1, pix_sp;
wire [2:0] lev_p0, lev_p1, lev_sp;
wire       win_we = mem_wr_stb & sel_win;

plane plane0
(
	.clk(clk), .reset(reset), .pause(stopped), .rate(rate_p), .irq_set(irq_tick), .cpu_reset(pa48[2]), .run(pa48[1]), .running(run_p0),
	.win_addr(win_a), .win_din(dout), .win_we(win_we & win_p0), .win_q(q_p0), .h(hp), .v(vp), .pix(pix_p0), .level(lev_p0)
);
plane plane1
(
	.clk(clk), .reset(reset), .pause(stopped), .rate(rate_p), .irq_set(irq_tick), .cpu_reset(pb48[2]), .run(pb48[1]), .running(run_p1),
	.win_addr(win_a), .win_din(dout), .win_we(win_we & win_p1), .win_q(q_p1), .h(hp), .v(vp), .pix(pix_p1), .level(lev_p1)
);

wire        sp_start, sp_we, sp_late, blt_req, blt_ok;
wire [17:0] sp_addr;
wire  [7:0] sp_din, sp_q;
wire [14:0] blt_addr;
wire [63:0] blt_q;
sprite sprite
(
	.clk(clk), .reset(reset), .pause(stopped), .rate(rate_s), .irq_set(irq_tick), .cpu_reset(pb48[6]), .run(pb48[5]), .running(run_sp), .bank(sp_bank),
	.mem_start(sp_start), .mem_we(sp_we), .mem_addr(sp_addr), .mem_din(sp_din), .mem_q(sp_q), .mem_late(sp_late),
	.blt_req(blt_req), .blt_addr(blt_addr), .blt_q(blt_q), .blt_ok(blt_ok), .h(hp), .v(vp), .pix(pix_sp), .level(lev_sp)
);
sound sound
(
	.clk(clk), .reset(reset), .pause(stopped), .cpu_reset(pb49[6]), .run(pb49[5]), .running(run_sn),
	.win_addr(win_a), .win_din(dout), .win_we(win_we & win_sn), .win_q(q_sn),
	.cmd_wr(io_wr_stb & a[7:0] == 8'hFF), .cmd(dout), .audio(audio)
);

////////////////////   DISK   ////////////////////

reg  [9:0] bad_block = 0;
always @(posedge clk) begin
	if (dl_wr & dl_addr == 21'h333) bad_block[7:0] <= dl_data;
	if (dl_wr & dl_addr == 21'h334) bad_block[9:8] <= dl_data[1:0];
end
wire        fd_req, fd_we;
wire [19:0] fd_addr;
wire  [7:0] fd_din, dsk_q;
wire  [3:0] ram_ok, ram_busy;
fdc fdc
(
	.clk(clk), .reset(reset), .wr(io_wr_stb & a[7:2] == 6'b011000), .rd_end(io_rd_end & a[7:2] == 6'b011000), .addr(a[1:0]), .din(dout), .dout(fdc_q),
	.bad_block(MAMECHECK ? 10'd0 : bad_block),
	.mem_req(fd_req), .mem_we(fd_we), .mem_addr(fd_addr), .mem_din(fd_din), .mem_q(dsk_q), .mem_ok(ram_ok[2]), .saved(saved)
);

////////////////////   SAVED SECTORS   ////////////////////

// The programs keep scores and settings on the disk. The first four different sectors that they write
// get a place in this memory, which MiSTer saves. When it is loaded the sectors go back onto the disk.
reg  [10:0] slot [0:3];             // bit 10: in use, sector number
reg   [1:0] nv_slot, slot_new;
reg         slot_hit;
always @* begin
	slot_hit = 1; nv_slot = 0; slot_new = 0;
	if      (slot[0] == {1'b1, fd_addr[19:10]}) nv_slot = 2'd0;
	else if (slot[1] == {1'b1, fd_addr[19:10]}) nv_slot = 2'd1;
	else if (slot[2] == {1'b1, fd_addr[19:10]}) nv_slot = 2'd2;
	else if (slot[3] == {1'b1, fd_addr[19:10]}) nv_slot = 2'd3;
	else slot_hit = 0;
	slot_new = ~slot[0][10] ? 2'd0 : ~slot[1][10] ? 2'd1 : ~slot[2][10] ? 2'd2 : 2'd3;
end
wire        fd_wr = fd_req & fd_we;
reg         fd_wr_d = 0;
wire        nv_data_wr = nv_wr & (nv_addr >= 13'h400) & (nv_addr < 13'h1400);
wire [12:0] nv_off = nv_addr - 13'h400;
wire [10:0] nv_sec = slot[nv_off[11:10]];
wire        nv_ld  = nv_data_wr & nv_sec[10] & (nv_sec[9:0] < 10'd960);
wire  [7:0] nv_mq;
dpram #(12) nvmem
(
	.clk(clk), .a_addr({nv_slot, fd_addr[9:0]}), .a_din(fd_din), .a_we(fd_wr_d & slot_hit), .a_q(),
	.b_addr(nv_off[11:0]), .b_din(nv_din), .b_we(nv_data_wr), .b_q(nv_mq)
);
always @(posedge clk) begin
	fd_wr_d <= fd_wr;
	if (fd_wr & ~slot_hit & ~slot[slot_new][10]) slot[slot_new] <= {1'b1, fd_addr[19:10]};
	if (nv_wr & (nv_addr < 13'd8)) begin
		if (nv_addr[0]) slot[nv_addr[2:1]][10:8] <= {nv_din[7], nv_din[1:0]};
		else slot[nv_addr[2:1]][7:0] <= nv_din;
	end
	nv_q <= nv_addr >= 13'h400 ? nv_mq : nv_addr >= 13'd8 ? 8'h00 :
	        nv_addr[0] ? {slot[nv_addr[2:1]][10], 5'd0, slot[nv_addr[2:1]][9:8]} : slot[nv_addr[2:1]][7:0];
	if (dl_wr) begin slot[0] <= 0; slot[1] <= 0; slot[2] <= 0; slot[3] <= 0; end    // another disk
end

////////////////////   SDRAM   ////////////////////

// After loading, the memory of the processors is cleared once
reg        clearing = 1, clr_req = 0;
reg [18:0] clr_addr = 0;
wire       ld_req = dl_wr & (dl_addr < 21'hF0000);
wire       sd_ready;
always @(posedge clk) begin
	clr_req <= 0;
	if (clearing & sd_ready & ~ram_busy[3] & ~clr_req & ~ld_req) begin
		clr_req <= 1; clr_addr <= clr_addr + 1'd1;
		if (&clr_addr) clearing <= 0;
	end
end
assign test_rd = io_rd & (a[7:0] == 8'h6C);
assign ram_ready = ~clearing & sd_ready;

assign dl_wait = ram_busy[3] | clearing;

wire        m_req  = mem_start & (mem_wr ? sel_ram | (sel_win & win_sp) : 1'b1);
wire [23:0] m_addr = sel_win ? {2'd1, 4'd0, sp_bank, win_a} : {2'd0, 4'd0, port70[1:0], a};

sdram sdram
(
	.clk(clk_ram), .clk_sys(clk), .init(~pll_locked), .ready(sd_ready),
	.req({ld_req | clr_req | nv_ld, fd_req, sp_start, m_req}),
	.we({1'b1, fd_we, sp_we, mem_wr}),
	.addr0(m_addr), .addr1({2'd1, 4'd0, sp_addr}), .addr2({2'd2, 2'd0, fd_addr}),
	.addr3(clr_req ? {1'b0, clr_addr[18], 4'd0, clr_addr[17:0]} : {2'd2, 2'd0, nv_ld ? {nv_sec[9:0], nv_off[9:0]} : dl_addr[19:0]}),
	.din0(dout), .din1(sp_din), .din2(fd_din), .din3(clr_req ? 8'd0 : nv_ld ? nv_din : dl_data),
	.q0(q_ram), .q1(sp_q), .q2(dsk_q), .busy(ram_busy), .ok(ram_ok),
	.blt_req(blt_req), .blt_addr({blt_addr, 3'd0}), .blt_q(blt_q), .blt_ok(blt_ok),
	.SDRAM_DQ(SDRAM_DQ), .SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

// A processor reads its byte 15 clocks after the start of the access at 4 MHz, 13 at 4.44, 10 at 5.71. Only when the memory is later than
// that, the processor is held.
reg [3:0] age0 = 0, age1 = 0;
wire [3:0] max0 = rate_m == 4'd9 ? 4'd12 : 4'd10, max1 = rate_s == 4'd9 ? 4'd12 : 4'd7;
always @(posedge clk) begin
	age0 <= mem_start ? 4'd0 : (age0 >= max0 ? age0 : age0 + 1'd1);
	age1 <= sp_start  ? 4'd0 : (age1 >= max1 ? age1 : age1 + 1'd1);
end
assign main_late = ram_busy[0] & age0 >= max0;
assign sp_late   = ram_busy[1] & age1 >= max1;

////////////////////   PICTURE   ////////////////////

// Objects are in front, then picture board 0, then 1. The colour memory is addressed upside down.
wire [7:0] top = pix_sp != 0 ? pix_sp : pix_p0 != 0 ? pix_p0 : pix_p1;
wire [3:0] r, g, b;
wire [9:0] cw = {port70[7:6], pal_addr};
wire       pw = io_wr_stb & (a[7:0] == 8'h74) & port70[5];
reg  [7:0] top_r;
always @(posedge clk) top_r <= top;
wire [9:0] cr = {port70[7:6], ~top_r};
dpram #(10, 4) pal_r (.clk(clk), .a_addr(cw), .a_din(dout[3:0]), .a_we(pw & port70[2]), .a_q(), .b_addr(cr), .b_din(4'd0), .b_we(1'b0), .b_q(r));
dpram #(10, 4) pal_g (.clk(clk), .a_addr(cw), .a_din(dout[3:0]), .a_we(pw & port70[3]), .a_q(), .b_addr(cr), .b_din(4'd0), .b_we(1'b0), .b_q(g));
dpram #(10, 4) pal_b (.clk(clk), .a_addr(cw), .a_din(dout[3:0]), .a_we(pw & port70[4]), .a_q(), .b_addr(cr), .b_din(4'd0), .b_we(1'b0), .b_q(b));

// h changes at ce5; the colour is there 5 clocks later and goes out with the next ce5,
// together with the blanking that belongs to it
reg        ce_b = 0, hb_b = 1, vb_b = 1, hs_b = 0, vs_b = 0;
reg [11:0] rgb_b = 0;
always @(posedge clk) begin
	ce_b <= ce5;
	if (ce5) begin
		rgb_b <= top_r != 0 ? {r, g, b} : 12'd0;
		hb_b <= h >= 9'd248; vb_b <= v >= 9'd192;
		hs_b <= hs; vs_b <= vs;
	end
end
shorter shorter_i
(
	.clk(clk), .mode(shorter), .ce_in(ce_b), .rgb_in(rgb_b), .hb_in(hb_b), .vb_in(vb_b), .hs_in(hs_b), .vs_in(vs_b),
	.ce_out(ce_pix), .rgb(rgb), .hb(hblank), .vb(vblank), .hs(hsync), .vs(vsync)
);
endmodule
