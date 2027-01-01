//============================================================================
//  Nichibutsu Wiping board and the two boards of Graphic Research that
//  followed it
//
//  game 0  Wiping, Rug Rats (Nichibutsu, 1982-83)
//  game 1  Alone Shettle Crew (New Digimatic, 1984)
//  game 2  Fire Battle (Wood Place / Taito, 1984)
//
//  Two Z80, 36 x 28 characters, 64 sprites and eight voices of sampled sound.
//  Fire Battle has two scrolling backgrounds as well.
//
//  Interrupts, watchdog, sync pulses and the audio filter of Wiping and Rug Rats
//  are from the Rug Rats schematics (Nichibutsu WP-1 and WP-2, 1983). None are
//  known for the other two boards, whose interrupts are MAME's.
//
//  clk is 49.152 MHz, 8 times the pixel clock and 16 times the CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The main interrupt comes at the end of the vertical blanking, where VBLK falls at 5F, from
// the Rug Rats schematics (WP-1); this differs from MAME, which has its start.
//
// The sound interrupt comes every 137 lines, 116.8 Hz, from the counters 6F and 7F in the Rug
// Rats schematics (WP-1); this differs from MAME, which has 120 Hz.
//
// Only the latch ends an interrupt, from the Rug Rats schematics (WP-1); this differs from
// MAME, where the processor does.
//
// The sound goes through a 4.2 kHz filter of 15k, 5k and 10 nF, from the Rug Rats schematics
// (WP-1); MAME does not model it.
//
// The watchdog counts 8 frames, from the Rug Rats schematics (WP-1, counter 9F).
module wiping_board
(
	input             clk,
	input             reset,
	input             pause,
	input       [1:0] game,

	// 00000 main program    08000 sound program   0A000 characters
	// 0C000 samples         10000 sprites         18000 background
	// 20000 PROMs, see below
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input      [63:0] ports,        // input port n is ports[8n+7:8n]

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio,        // signed
	output            flip_latch
);

wire wiping = (game == 2'd0), shettle = (game == 2'd1), fire = (game == 2'd2);

// ---------------------------------------------------------------- clocks

reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
reg       run = 0;
always @(posedge clk) if (ce_pix && h[0]) run <= ~pause;
wire cen_p = ce_pix &  h[0] & run;
wire cen_n = ce_pix & ~h[0] & run;

// The simulation stops the processors' clock between their steps, to be faster.
`ifdef VERILATOR
reg    cpu_en;
always @(*) if (!clk) cpu_en = cen_p | cen_n | ~rst_n;
wire   cpu_clk = clk & cpu_en;
`else
wire   cpu_clk = clk;
`endif

// ---------------------------------------------------------------- reset and watchdog

wire       line_start = ce_pix && (h == 9'd383);
wire       vbl_start  = line_start && (v == 9'd223);
wire       half       = line_start && (v == 9'd95);

// Wiping and Rug Rats: the main interrupt flip-flop 5F works on the falling edge of VBLK.
wire       vbl_end    = ce_pix && (h == 9'd344) && (v == 9'd263);
// The sound interrupt comes from the counters 6F and 7F, which are loaded with 77h and
// step once per line. It is not tied to the picture.
reg  [7:0] snd_line = 8'h77;
wire       snd_step   = ce_pix && (h == 9'd263) && run;
wire       snd_137    = snd_step && (&snd_line);
always @(posedge clk) if (snd_step) snd_line <= (&snd_line) ? 8'h77 : snd_line + 1'd1;
`ifdef VERILATOR
// simulation only: the test bench can give the interrupts of the sound CPU at its own times
reg        snd_free /*verilator public_flat_rw*/ = 0;
reg        snd_tick /*verilator public_flat_rw*/ = 0;
wire       snd_int = snd_free ? snd_tick : wiping ? snd_137 : (vbl_start || half);
// and keep an interrupt that waits while the program switches interrupts off
reg        int_hold /*verilator public_flat_rw*/ = 0;
`else
wire       snd_int = wiping ? snd_137 : (vbl_start || half);
wire       int_hold = 1'b0;
`endif

// The program of Wiping has to write to B800 at least every 8 frames.
// The reset then lasts for 8 frames.
reg  [3:0] wd_cnt;
wire       wd_clear;
wire       wd_reset = wd_cnt[3];
always @(posedge clk) begin
	if (reset || wd_clear || !wiping) wd_cnt <= 0;
	else if (vbl_start && run) wd_cnt <= wd_cnt + 1'd1;
end

always @(posedge clk) begin
	if (reset || wd_reset) rst_cnt <= 0;
	else if (cen_p && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- the two CPUs

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_wr_n, s_m1_n, s_mreq_n, s_iorq_n, s_wr_n;
reg         m_int_n, s_int_n;
wire        s_rst_n;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(m_int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(rst_n & s_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(s_int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr = ~m_mreq_n & ~m_wr_n;
wire swr = ~s_mreq_n & ~s_wr_n;
reg  mwr_old, swr_old;
always @(posedge clk) begin mwr_old <= mwr; swr_old <= swr; end
wire mwr_new = mwr & ~mwr_old, swr_new = swr & ~swr_old;

// ---------------------------------------------------------------- latch (74LS259)
// Both CPUs can write to it at A000-A007.
//                 0            1          2     3            4
//   Wiping        main int     sound int  flip  sound runs
//   the others    sound runs   main int         sound int    flip

reg [7:0] latch;
wire m_latch = (ma[15:3] == 13'b1010_0000_0000_0);
wire s_latch = (sa[15:3] == 13'b1010_0000_0000_0);
always @(posedge clk) begin
	if (swr_new && s_latch) latch[sa[2:0]] <= sdo[0];
	if (mwr_new && m_latch) latch[ma[2:0]] <= mdo[0];
	if (!rst_n) latch <= 0;
end
wire   m_mask     = wiping ? latch[0] : latch[1];
wire   s_mask     = wiping ? latch[1] : latch[3];
assign s_rst_n    = wiping ? latch[3] : latch[0];
assign flip_latch = wiping ? latch[2] : latch[4];

always @(posedge clk) begin
	// On Wiping and Rug Rats only the latch takes an interrupt back, not the processor.
	if (!rst_n || (!m_mask && !int_hold) || (!wiping && !m_iorq_n && !m_m1_n)) m_int_n <= 1;
	else if ((wiping ? vbl_end : vbl_start) && m_mask) m_int_n <= 0;
	if (!rst_n || (!s_mask && !int_hold) || !s_rst_n || (!wiping && !s_iorq_n && !s_m1_n)) s_int_n <= 1;
	else if (snd_int && s_mask) s_int_n <= 0;
end

// ---------------------------------------------------------------- program ROMs

wire [7:0] mrom_q, srom_q;
dpram #(15) main_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:15] == 3'd0), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(mrom_q)
);
dpram #(13) sound_rom
(
	.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:13] == 5'b00100), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);

// ---------------------------------------------------------------- memory of the CPUs
// Address           Wiping            Alone Shettle Crew   Fire Battle
//   8000 characters, 8400 colours     the same             work RAM
//   8800 sprites                      8E00 sprites         work RAM
//   9000, 9800      shared RAM        9600 shared RAM      9600 shared RAM, 9E00 sprites
//   A800                                                   A800 characters, AC00 colours
//   B000            work RAM                               scroll, bank
//   C000                                                   background
//
// "work" is 8000-9FFF as one memory of which every board uses its part. The
// sound CPU has the second port. Wiping's B000-B7FF lies in its unused part.

wire m_b000 = wiping && (ma[15:11] == 5'b10110);
wire m_work = (ma[15:13] == 3'b100) | m_b000;
wire s_work = (sa[15:13] == 3'b100) && (wiping ? (sa[12] && !sa[10]) : (sa[12:9] == 4'b1011));

// Wiping's sound CPU sees 9000-93FF and 9800-9BFF, so B000-B7FF can go to
// 8C00-8FFF and 9400-97FF.
wire [12:0] mwa = m_b000 ? {ma[10], ~ma[10], 1'b1, ma[9:0]} : ma[12:0];

wire [7:0] mwork_q, swork_q;
dpram2 #(13) work
(
	.clk(clk),
	.a_addr(mwa), .a_din(mdo), .a_we(mwr & m_work), .a_dout(mwork_q),
	.b_addr(sa[12:0]), .b_din(sdo), .b_we(swr & s_work), .b_dout(swork_q)
);

// screen memories, each a copy that the video side reads
wire        m_char = fire ? (ma[15:11] == 5'b10101) : (ma[15:11] == 5'b10000);
wire        m_spr  = wiping ? (ma[15:10] == 6'b100010) : shettle ? (ma[15:9] == 7'b1000111) : (ma[15:9] == 7'b1001111);
wire        m_back = fire && (ma[15:11] == 5'b11000);
wire [7:0] mchar_q, mattr_q, mback_q, code_q, attr_q, spr_q, back_q;
wire [9:0] char_a;
reg  [9:0] spr_a;
reg [10:0] back_a;
dpram #(10) char_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & m_char & ~ma[10]), .a_dout(mchar_q), .b_addr(char_a), .b_dout(code_q));
dpram #(10) attr_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & m_char &  ma[10]), .a_dout(mattr_q), .b_addr(char_a), .b_dout(attr_q));
dpram #(10) spr_ram
(
	.clk(clk), .a_addr({ma[9] & wiping, ma[8:0]}), .a_din(mdo), .a_we(mwr & m_spr), .a_dout(),
	.b_addr(spr_a), .b_dout(spr_q)
);
// Fire Battle never writes most of the back layer. With 0 in it dark spots show through the front one,
// F0 gives the plain grey seen on a real board.
dpram #(.AW(11), .START(8'hF0)) back_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & m_back), .a_dout(mback_q), .b_addr(back_a), .b_dout(back_q));

reg [8:0] scroll;
reg [3:0] bank;
always @(posedge clk) begin
	if (mwr && fire && ma[15:2] == 14'h2C00) case (ma[1:0])
		2'd0: scroll[7:0] <= mdo;
		2'd1: scroll[8]   <= mdo[0];
		2'd2: bank        <= mdo[3:0];
		default: ;
	endcase
	if (!rst_n) begin scroll <= 0; bank <= 0; end
end

assign wd_clear = mwr & wiping & (ma == 16'hB800);

// ---------------------------------------------------------------- CPU reads
// A read of the input ports gives one bit of every port.

wire m_port = wiping ? (ma[15:3] == 13'b1010_1000_0000_0) : (ma[15:3] == 13'b1010_0001_0000_0);
wire [7:0] port_q;
genvar p;
generate for (p = 0; p < 8; p = p + 1) begin : g_port
	assign port_q[p] = ports[{p[2:0], ma[2:0]}];
end endgenerate

always @(posedge clk) begin
	if      (!m_iorq_n)      mdi <= 8'hFF;
	else if (~ma[15])        mdi <= mrom_q;
	else if (m_work)         mdi <= mwork_q;
	else if (m_port)         mdi <= port_q;
	else if (m_char && fire) mdi <= ma[10] ? mattr_q : mchar_q;
	else if (m_back)         mdi <= mback_q;
	else                     mdi <= 8'h00;

	if      (!s_iorq_n)            sdi <= 8'hFF;
	else if (sa[15:13] == 3'b000)  sdi <= srom_q;
	else if (s_work)               sdi <= swork_q;
	else                           sdi <= 8'h00;
end

// ---------------------------------------------------------------- picture memories
// PROMs: 20000 palette (red), 20100 green, 20200 blue, 20300 characters,
//        20400 sprites (Wiping) or characters low half (Fire Battle),
//        20A00 and 20B00 sound level low and high half
// Alone Shettle Crew and Fire Battle have their graphics ROMs upside down.

wire        p_wr = rom_wr && rom_addr[17:12] == 6'b100000;
reg  [11:0] cr_a;
reg  [14:0] sr_a, br_a;
wire  [7:0] cr_q, srl_q, srh_q, brl_q, brh_q;
dpram #(12) char_rom (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:12] == 6'b001010), .a_dout(), .b_addr(cr_a), .b_dout(cr_q));
dpram #(14) spr_rom_l (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:14] == 4'b0100), .a_dout(), .b_addr(sr_a[13:0]), .b_dout(srl_q));
dpram #(14) spr_rom_h (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:14] == 4'b0101), .a_dout(), .b_addr(sr_a[13:0]), .b_dout(srh_q));
dpram #(14) back_rom_l (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:14] == 4'b0110), .a_dout(), .b_addr(br_a[13:0]), .b_dout(brl_q));
dpram #(14) back_rom_h (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:14] == 4'b0111), .a_dout(), .b_addr(br_a[13:0]), .b_dout(brh_q));

reg  [7:0] pal_a, cl_a, sl_a;
wire [7:0] pr_q, pg_q, pb_q, cl_q, cl2_q, sl_q;
dpram #(8) prom_r  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd0), .a_dout(), .b_addr(pal_a), .b_dout(pr_q));
dpram #(8) prom_g  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd1), .a_dout(), .b_addr(pal_a), .b_dout(pg_q));
dpram #(8) prom_b  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd2), .a_dout(), .b_addr(pal_a), .b_dout(pb_q));
dpram #(8) prom_c  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd3), .a_dout(), .b_addr(cl_a), .b_dout(cl_q));
dpram #(8) prom_c2 (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd4), .a_dout(), .b_addr(cl_a), .b_dout(cl2_q));
dpram #(8) prom_s  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd4), .a_dout(), .b_addr(sl_a), .b_dout(sl_q));

// ---------------------------------------------------------------- characters and backgrounds
// Everything one pixel needs is read during its 8 clocks. The two columns at
// each side of the screen come from the rows that are off the screen.
// osd_flip turns the finished picture, the board's own flip follows the
// circuit: the program places the sprites for it.

wire [8:0] px = osd_flip ? 9'd287 - h : h;
wire [7:0] py = osd_flip ? 8'd223 - v[7:0] : v[7:0];
wire       bf = flip_latch;
wire [8:0] cx = bf ? 9'd287 - px : px;
wire [7:0] cy = (bf ? 8'd223 - py : py) + 8'd16;
wire       side_r = (cx[8:3] >= 6'd34), side_l = (cx[8:3] < 6'd2);
wire [5:0] col = cx[8:3] - 6'd2;
assign char_a = side_l ? {4'b1111, cx[3], cy[7:3]} : side_r ? {4'b0000, cx[3], cy[7:3]} : {cy[7:3], col[4:0]};

wire [8:0] bx = bf ? 9'd466 + scroll - px : px + scroll + 9'd42;
wire [7:0] by = bf ? 8'd238 - py : py + 8'd16;

// 4 pixels in a byte, the high half has the upper bit of each
function [1:0] two(input [7:0] d, input [1:0] x);
	two = {d[3'd7 - {1'b0, x}], d[3'd3 - {1'b0, x}]};
endfunction

reg  [7:0] attr;
reg  [3:0] back0;
reg  [1:0] cpix;
wire [1:0] cr_two = two(cr_q, cx[1:0]);
wire [3:0] br_pix = ~{two(brh_q, bx[1:0]), two(brl_q, bx[1:0])};
wire [8:0] lb_q;
wire [7:0] char_col = fire ? {cl_q[3:0], cl2_q[3:0]} : {4'd0, cl_q[3:0]};
wire       char_top = fire ? (char_col != 8'h0F) : wiping ? attr[7] : 1'b0;

always @(posedge clk) case (div)
	3'd0: back_a <= {by[7:4], 1'b1, bx[8:4], 1'b0};      // back layer
	3'd1: begin
		back_a <= {by[7:4], 1'b0, bx[8:4], 1'b0};         // front layer
		cr_a   <= {code_q, cy[2:0], cx[2]};
		attr   <= attr_q;
	end
	3'd2: br_a <= {1'b0, back_q, by[3], bx[3], by[2:0], bx[2]};
	3'd3: begin
		br_a <= {1'b0, back_q, by[3], bx[3], by[2:0], bx[2]};
		cl_a <= {attr[5:0], wiping ? ~cr_two : shettle ? ~cr_two : cr_two};
	end
	3'd4: back0 <= br_pix;
	3'd5: begin
		if (char_top) pal_a <= char_col;
		else if (lb_q[8]) pal_a <= lb_q[7:0];
		else if (!fire) pal_a <= char_col;
		else pal_a <= {bank, (br_pix != 0) ? br_pix : back0};
	end
	default: ;
endcase

// ---------------------------------------------------------------- sprites
// The sprites of a line are drawn into a line buffer during the line before.
// Later ones cover earlier ones.

reg  [8:0] ny;                      // the line being drawn
reg  [5:0] sn;
reg  [3:0] st;
reg        busy;
reg  [7:0] s_code, s_col, s_xl;
reg        s_xh, s_bank;
reg  [7:0] s_y;
reg  [9:0] sx;
reg  [4:0] sc;
wire [7:0] ly = osd_flip ? 8'd223 - ny[7:0] : ny[7:0];

// line inside the sprite
wire [8:0] top  = wiping  ? (bf ? 9'd0 - 9'd16 + s_y : 9'd224 - s_y)
                : shettle ? (bf ? {1'b0, s_y} - 9'd15 : 9'd224 - s_y)
                :           (bf ? {1'b0, s_y} - 9'd16 : 9'd224 - s_y);
wire [8:0] dy   = {1'b0, ly} - top;
wire       hit  = (dy[8:4] == 0);
wire       fx   = (fire ? 1'b0 : s_code[7]) ^ bf;
wire       fy   = (fire ? 1'b0 : s_code[6]) ^ bf;
wire [3:0] sy_i = dy[3:0] ^ {4{fy}};
wire [3:0] sx_i = sc[3:0] ^ {4{fx}};
wire [7:0] code = fire ? {s_bank_h[1:0], s_code[5:0]} : {1'b0, s_bank, s_code[5:0]};
reg  [7:0] s_bank_h;

// pixel pipeline: ROM, colour PROM, buffer
reg        v1, v2, v3, v4;
reg  [1:0] i1, i2;
reg  [9:0] x1, x2, x3, x4;
wire [1:0] s_lo = two(srl_q, i2), s_hi = two(srh_q, i2);
reg  [3:0] pix3, pix4;
wire       opaque = fire ? (pix4 != 4'd15) : shettle ? (pix4[1:0] != 2'd3 && s_col[5:0] != 0) : (sl_q[3:0] != 4'd15);
wire [7:0] s_pal  = fire ? {s_col[3:0], pix4} : {3'd0, wiping, sl_q[3:0]};
wire       lb_we  = v4 & opaque & (x4 < 10'd288);

always @(posedge clk) begin
	v1 <= 0;
	if (line_start) begin
		ny <= (v == 9'd262) ? 9'd0 : (v == 9'd263) ? 9'd1 : v + 9'd2;
		sn <= 0; st <= 0; busy <= 1;
	end
	else if (busy) case (st)
		// addresses go out one clock before the first use and take one clock
		4'd0: begin spr_a <= wiping ? {3'd2, sn, 1'b0} : shettle ? {1'b0, sn, 3'd2} : {1'b0, sn, 3'd1}; st <= 1; if (ny > 9'd223) busy <= 0; end
		4'd1: begin spr_a <= wiping ? {3'd2, sn, 1'b1} : shettle ? {1'b0, sn, 3'd3} : {1'b0, sn, 3'd5}; st <= 2; end
		4'd2: begin s_y  <= spr_q; spr_a <= wiping ? {3'd1, sn, 1'b1} : {1'b0, sn, 3'd6}; st <= 3; end
		4'd3: begin s_xl <= spr_q; spr_a <= wiping ? {3'd1, sn, 1'b0} : shettle ? {1'b0, sn, 3'd4} : {1'b0, sn, 3'd2};
		            if (hit) st <= 4; else begin sn <= sn + 1'd1; st <= 0; if (&sn) busy <= 0; end end
		4'd4: begin s_xh <= spr_q[0]; spr_a <= wiping ? {3'd0, sn, 1'b0} : shettle ? {1'b0, sn, 3'd0} : {1'b0, sn, 3'd3}; st <= 5; end
		4'd5: begin s_bank <= spr_q[0]; s_bank_h <= spr_q; spr_a <= wiping ? {3'd0, sn, 1'b1} : shettle ? {1'b0, sn, 3'd1} : {1'b0, sn, 3'd7}; st <= 6; end
		4'd6: begin s_code <= spr_q; st <= 7; end
		4'd7: begin s_col <= spr_q; sc <= 0; st <= 8;
		            sx <= wiping ? {1'b0, s_xh, s_xl} - 10'd40 : shettle ? {2'b00, s_xl} + 10'd11 : {1'b0, s_xh, s_xl} - 10'd37; end
		4'd8: begin
			sr_a <= {1'b0, code, sy_i[3], sx_i[3], sy_i[2:0], sx_i[2]};
			i1 <= sx_i[1:0]; x1 <= sx; v1 <= 1; sx <= sx + 1'd1; sc <= sc + 1'd1;
			if (sc == 5'd15) st <= 9;
		end
		4'd15: begin sn <= sn + 1'd1; st <= 0; if (&sn) busy <= 0; end
		default: st <= (st == 4'd12) ? 4'd15 : st + 1'd1;  // let the last pixels through
	endcase
	i2 <= i1; x2 <= x1; v2 <= v1;
	sl_a <= {s_col[5:0], ~s_lo};
	pix3 <= {s_hi, s_lo} ^ {4{~wiping}};
	x3 <= x2; v3 <= v2;
	pix4 <= pix3; x4 <= x3; v4 <= v3;
end

// Two lines take turns. The line on the screen is wiped behind the beam.
reg        lb_sel;
always @(posedge clk) if (line_start) lb_sel <= v[0];
wire [8:0] lb_q0, lb_q1;
wire       wipe = (div == 3'd6) & ~hb;
wire [8:0] lb_w = {1'b1, s_pal};
dpram2 #(9, 9) line0
(
	.clk(clk), .a_addr(x4[8:0]), .a_din(lb_w), .a_we(lb_we & ~lb_sel), .a_dout(),
	.b_addr(px), .b_din(9'd0), .b_we(wipe & lb_sel), .b_dout(lb_q0)
);
dpram2 #(9, 9) line1
(
	.clk(clk), .a_addr(x4[8:0]), .a_din(lb_w), .a_we(lb_we & lb_sel), .a_dout(),
	.b_addr(px), .b_din(9'd0), .b_we(wipe & ~lb_sel), .b_dout(lb_q1)
);
assign lb_q = lb_sel ? lb_q0 : lb_q1;

// ---------------------------------------------------------------- colours
// Wiping (the same in the Rug Rats schematics, sheet WP-2) and Alone Shettle Crew:
// resistors of 1000, 470 and 220 ohm (red and
// green) and 470 and 220 ohm (blue). Fire Battle: 4 bits for each colour.

function [7:0] level3(input [2:0] c);
	case (c)
		3'd0: level3 = 8'd0;   3'd1: level3 = 8'd33;  3'd2: level3 = 8'd71;  3'd3: level3 = 8'd104;
		3'd4: level3 = 8'd151; 3'd5: level3 = 8'd184; 3'd6: level3 = 8'd222; 3'd7: level3 = 8'd255;
	endcase
endfunction
function [7:0] level2(input [1:0] c);
	case (c) 2'd0: level2 = 8'd0; 2'd1: level2 = 8'd79; 2'd2: level2 = 8'd168; 2'd3: level2 = 8'd247; endcase
endfunction

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : fire ? {{2{pr_q[3:0]}}, {2{pg_q[3:0]}}, {2{pb_q[3:0]}}}
	                                   : {level3(pr_q[2:0]), level3(pr_q[5:3]), level2(pr_q[7:6])};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

wire [13:0] smp_a;
wire  [7:0] smp_q, mul_a, mull_q, mulh_q;
dpram #(14) sample_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[17:14] == 4'b0011), .a_dout(), .b_addr(smp_a), .b_dout(smp_q));
dpram #(8) mul_l (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd10), .a_dout(), .b_addr(mul_a), .b_dout(mull_q));
dpram #(8) mul_h (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(p_wr && rom_addr[11:8] == 4'd11), .a_dout(), .b_addr(mul_a), .b_dout(mulh_q));

wire signed [15:0] snd;
sound sound
(
	.clk(clk), .ce_pix(ce_pix), .run(run), .reset(~rst_n),
	.addr(sa[13:0]), .din(sdo), .wr(swr_new && sa[15:14] == 2'b01),
	.rom_a(smp_a), .rom_q(smp_q), .mul_a(mul_a), .mul_q({mulh_q[3:0], mull_q[3:0]}),
	.audio(snd)
);

// Wiping and Rug Rats have a filter of 15k, the 5k volume control and 10 nF behind
// the sound converter, 4.2 kHz.
reg         [4:0] lp_div;
reg signed [19:0] lp;
always @(posedge clk) if (ce_pix) begin
	lp_div <= lp_div + 1'd1;
	if (&lp_div) lp <= lp + (20'($signed({snd, 3'd0}) - lp) >>> 3);
	if (!rst_n) lp <= 0;
end
assign audio = pause ? 16'd0 : wiping ? lp[18:3] : snd;

endmodule
