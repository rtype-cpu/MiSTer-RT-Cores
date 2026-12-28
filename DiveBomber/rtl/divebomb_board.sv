//============================================================================
//  Konami GX840 board (Kyuukoukabakugekitai - Dive Bomber Squad, prototype)
//
//  Three Z80, each with its own ROM and 8 KB RAM:
//    fg   game, controls, text layer, six SN76489
//    spr  sprite list
//    roz  two 051316 rotating layers, background data
//  They talk through four one-byte latches. A full latch interrupts the CPU
//  that has to read it. All three get an NMI at the start of vertical blank.
//
//  Written from the behaviour described in MAME's divebomb.cpp. There is no
//  schematic. The clocks (24 MHz / 4 for the CPUs, / 8 for the sound) are
//  MAME's assumptions too.
//
//  clk is 48 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module divebomb_board
(
	input             clk,
`ifdef VERILATOR
	input             clk_cpu,      // clk, only when the CPUs step: three times faster to simulate
	input             hold,         // stops the CPUs anywhere: gives them MAME's clocks per picture
	output            paused,
`endif
	input             clk_ready,
	input             reset,
	input             pause,        // stops the CPUs for whole pictures, the picture stays
	input             flip,         // added: turns the picture by 180 degrees

	input             rom_wr,       // held until rom_ack
	input      [20:0] rom_addr,
	input       [7:0] rom_data,
	input             rom_loading,
	output            rom_ack,

	input       [7:0] in0, in1, in_sys, dsw1, dsw2, dsw3, dsw4,     // active low

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [11:0] rgb4,         // the PROM outputs
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output     [15:0] audio,        // unsigned
	output            sprites_late,

	output     [12:0] sd_a,
	output      [1:0] sd_ba,
	output            sd_ras_n,
	output            sd_cas_n,
	output            sd_we_n,
	output            sd_dqml,
	output            sd_dqmh,
	output     [15:0] sd_dout,
	output     [15:0] sd_oe,
	input      [15:0] sd_din
);

// ------------------------------------------------------------------ clocks
reg [2:0] ph = 0;
always @(posedge clk) ph <= ph + 1'd1;
assign ce_pix = &ph;                // 6 MHz

wire run;                           // not paused
reg snd_div = 0;
always @(posedge clk) if (ce_pix) snd_div <= ~snd_div;
wire ce_snd = ce_pix & snd_div & run;       // 3 MHz

wire sd_ready;
reg  rst = 1;
always @(posedge clk) rst <= reset | rom_loading | ~sd_ready;

// ------------------------------------------------------------------ ROM image
//  00000 layer 1 (u1-u3)  40000 layer 2 (u5-u8)  80000 sprites (u15-u18, interleaved)
// 100000 data (u9-u11)   140000 fg, 148000 spr, 150000 roz program
// 158000 text (u22, u23 interleaved)
// 168000 PROMs: layer 1, layer 2, text (3 x 1 KB each: blue, green, red), sprites (3 x 256)
wire in_sdram = (rom_addr[20:18] < 3'd5);
wire sd_ack;
wire bram_wr  = rom_wr & rom_loading & ~in_sdram;
reg  bram_ack = 0;
always @(posedge clk) bram_ack <= bram_wr & ~bram_ack;
assign rom_ack = in_sdram ? sd_ack : bram_ack;

// banks: layer 1 = 0, layer 2 = 1, sprites = 2, data = 3
reg [20:0] sd_waddr;
always @(*) case (rom_addr[20:18])
	3'd0:    sd_waddr = {2'd0, 1'b0, rom_addr[17:0]};
	3'd1:    sd_waddr = {2'd1, 1'b0, rom_addr[17:0]};
	3'd4:    sd_waddr = {2'd3, 1'b0, rom_addr[17:0]};
	default: sd_waddr = {2'd2, rom_addr[18:0]};
endcase

wire [2:0] prog_we  = {3{bram_wr}} & {rom_addr[17:15] == 3'd2, rom_addr[17:15] == 3'd1, rom_addr[17:15] == 3'd0};
wire       font_we  = bram_wr && rom_addr[17:14] == 4'b0110;
wire [13:0] prom_a  = rom_addr[13:0];                               // 168000 -> 2_8000
wire       prom_wr  = bram_wr && rom_addr[17:14] == 4'b1010;

// ------------------------------------------------------------------ video timing
wire [8:0] h, v;
wire       hs, vs;
video_timing timing(.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .hsync(hs), .vsync(vs));

wire vbl   = v >= 9'd224;
wire quiet = (h >= 9'd336) && (h < 9'd376);

// ------------------------------------------------------------------ CPUs
// A pause begins and ends in line 200. The CPUs lose whole pictures only and find
// everything as they left it; the interrupts of the pictures in between must not reach
// them, or one would be left over (a T80 notes an NMI even while it stands still).
reg  pause_s = 0;
always @(posedge clk) if (rst) pause_s <= 0; else if (ce_pix && h == 0 && v == 9'd200) pause_s <= pause;
wire pause_now = pause_s;
`ifdef VERILATOR
assign run    = ~pause_now & ~hold;
assign paused = pause_now;
`else
assign run    = ~pause_now;
`endif
wire ce_cpu = ce_pix & run;
wire nmi_n  = ~vbl | pause_s;
`ifdef VERILATOR
wire clk_step = clk_cpu;
`else
wire clk_step = clk;
`endif

wire [15:0] fa, sa, ra;
wire  [7:0] fdo, sdo, rdo, f_rp, s_rp, r_rp;
wire        f_mwe, s_mwe, r_mwe, f_iwe, s_iwe, r_iwe, f_ird, s_ird, r_ird, f_io, s_io, r_io;
reg   [7:0] fdi, sdi, rdi;
reg         f_pend_s, f_pend_r, s_pend, r_pend;       // full latches

z80 fgcpu (.clk(clk), .clk_step(clk_step), .ce(ce_cpu), .reset(rst), .int_n(~(f_pend_s | f_pend_r)), .nmi_n(nmi_n),
	.a(fa), .di(fdi), .dout(fdo), .mem_we(f_mwe), .io_we(f_iwe), .io_rd_end(f_ird), .io_rd_port(f_rp), .io(f_io));
z80 sprcpu(.clk(clk), .clk_step(clk_step), .ce(ce_cpu), .reset(rst), .int_n(~s_pend), .nmi_n(nmi_n),
	.a(sa), .di(sdi), .dout(sdo), .mem_we(s_mwe), .io_we(s_iwe), .io_rd_end(s_ird), .io_rd_port(s_rp), .io(s_io));
z80 rozcpu(.clk(clk), .clk_step(clk_step), .ce(ce_cpu), .reset(rst), .int_n(~r_pend), .nmi_n(nmi_n),
	.a(ra), .di(rdi), .dout(rdo), .mem_we(r_mwe), .io_we(r_iwe), .io_rd_end(r_ird), .io_rd_port(r_rp), .io(r_io));

wire [7:0] f_rom, s_rom, r_rom, f_ram, s_ram, r_ram;
dpram #(15, 8) rom_f(.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(prog_we[0]), .a_dout(), .b_addr(fa[14:0]), .b_dout(f_rom));
dpram #(15, 8) rom_s(.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(prog_we[1]), .a_dout(), .b_addr(sa[14:0]), .b_dout(s_rom));
dpram #(15, 8) rom_r(.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(prog_we[2]), .a_dout(), .b_addr(ra[14:0]), .b_dout(r_rom));

wire f_hi = &fa[15:13], s_hi = &sa[15:13], r_hi = &ra[15:13];       // E000-FFFF
dpram #(13, 8) ram_f(.clk(clk), .a_addr(fa[12:0]), .a_din(fdo), .a_we(f_mwe & f_hi), .a_dout(f_ram), .b_addr(13'd0), .b_dout());
dpram #(13, 8) ram_s(.clk(clk), .a_addr(sa[12:0]), .a_din(sdo), .a_we(s_mwe & s_hi), .a_dout(s_ram), .b_addr(13'd0), .b_dout());
dpram #(13, 8) ram_r(.clk(clk), .a_addr(ra[12:0]), .a_din(rdo), .a_we(r_mwe & r_hi), .a_dout(r_ram), .b_addr(13'd0), .b_dout());

// ------------------------------------------------------------------ latches
reg [7:0] fg2spr, spr2fg, fg2roz, roz2fg;
always @(posedge clk) begin
	if (f_ird && f_rp == 8'h10) f_pend_r <= 0;
	if (f_ird && f_rp == 8'h20) f_pend_s <= 0;
	if (s_ird && s_rp == 8'h80) s_pend   <= 0;
	if (r_ird && r_rp == 8'h40) r_pend   <= 0;
	if (f_iwe && fa[7:0] == 8'h10) begin fg2roz <= fdo; r_pend   <= 1; end
	if (f_iwe && fa[7:0] == 8'h20) begin fg2spr <= fdo; s_pend   <= 1; end
	if (s_iwe && sa[7:0] == 8'h80) begin spr2fg <= sdo; f_pend_s <= 1; end
	if (r_iwe && ra[7:0] == 8'h40) begin roz2fg <= rdo; f_pend_r <= 1; end
	if (rst) begin
		{f_pend_s, f_pend_r, s_pend, r_pend} <= 0;
		{fg2spr, spr2fg, fg2roz, roz2fg} <= 0;
	end
end

// ------------------------------------------------------------------ fg CPU
wire [7:0] fgram_q;
wire       fgram_cs = (fa[15:11] == 5'b11000);
always @(*) begin
	fdi = 8'h00;
	if (f_io) case (fa[7:0])
		8'h10: fdi = roz2fg;
		8'h20: fdi = spr2fg;
		8'h30: fdi = in0;
		8'h31: fdi = in1;
		8'h32: fdi = dsw1;
		8'h33: fdi = dsw2;
		8'h34: fdi = dsw3;
		8'h35: fdi = dsw4;
		8'h36: fdi = in_sys;
		8'h37: fdi = {6'd0, f_pend_s, f_pend_r};
		default: fdi = 8'hFF;
	endcase
	else if (!fa[15])  fdi = f_rom;
	else if (fgram_cs) fdi = fgram_q;
	else if (f_hi)     fdi = f_ram;
end

wire [14:0] snd[6];
genvar g;
generate for (g = 0; g < 6; g = g + 1) begin : psg
	sn76489 chip(.clk(clk), .ce(ce_snd), .reset(rst), .we(f_iwe && fa[7:0] == g), .din(fdo), .dout(snd[g]));
end endgenerate

reg [17:0] snd_sum;
always @(posedge clk) snd_sum <= ({3'd0, snd[0]} + {3'd0, snd[1]}) + ({3'd0, snd[2]} + {3'd0, snd[3]}) + ({3'd0, snd[4]} + {3'd0, snd[5]});
wire [20:0] snd_x5 = {1'b0, snd_sum, 2'b00} + {3'b000, snd_sum};
assign audio = snd_x5[19:4];        // all channels at full level give 61432

// ------------------------------------------------------------------ spr CPU
// Port 00 is written with 00 and 34. Its use is not known.
wire [7:0] sprram_q;
wire       sprram_cs = (sa[15:11] == 5'b11000);
always @(*) begin
	sdi = 8'h00;
	if (s_io)           sdi = (sa[7:0] == 8'h80) ? fg2spr : 8'hFF;
	else if (!sa[15])   sdi = s_rom;
	else if (sprram_cs) sdi = sprram_q;
	else if (s_hi)      sdi = s_ram;
end

// ------------------------------------------------------------------ roz CPU
reg  [3:0] bank;
reg  [1:0] wrap, enable;
reg  [1:0] pal1, pal2;
always @(posedge clk) begin
	if (r_iwe) case (ra[7:0])
		8'h00: bank      <= {rdo[4], rdo[5], rdo[6], rdo[7]};
		8'h10: wrap[1]   <= ~rdo[0];
		8'h12: enable[0] <= ~rdo[0];
		8'h13: enable[1] <= ~rdo[0];
		8'h14: wrap[0]   <= ~rdo[0];
		8'h50: {pal1, pal2} <= {rdo[5:4], rdo[1:0]};
		default: ;
	endcase
	if (rst) {bank, wrap, enable, pal1, pal2} <= 0;
end

wire [7:0] r_data, psac1_ram_q, psac2_ram_q;
wire       r_bank_cs = (ra[15:14] == 2'b10);
wire       r_c1 = (ra[15:11] == 5'b11000), r_c2 = (ra[15:11] == 5'b11010);
always @(*) begin
	rdi = 8'h00;
	if (r_io)           rdi = (ra[7:0] == 8'h40) ? fg2roz : 8'hFF;
	else if (!ra[15])   rdi = r_rom;
	else if (r_bank_cs) rdi = r_data;
	else if (r_c1)      rdi = psac1_ram_q;
	else if (r_c2)      rdi = psac2_ram_q;
	else if (r_hi)      rdi = r_ram;
end

// ------------------------------------------------------------------ layers
wire [17:0] p1_addr, p2_addr;
wire        p1_vis, p2_vis;
psac psac1(.clk(clk), .ce_pix(ce_pix), .reset(rst), .cpu_a(ra[10:0]), .cpu_d(rdo),
	.ram_we(r_mwe & r_c1), .reg_we(r_iwe && ra[7:4] == 4'h2), .ram_q(psac1_ram_q),
	.h(h), .v(v), .flip(flip), .wrap(wrap[0]), .rom_addr(p1_addr), .visible(p1_vis));
psac psac2(.clk(clk), .ce_pix(ce_pix), .reset(rst), .cpu_a(ra[10:0]), .cpu_d(rdo),
	.ram_we(r_mwe & r_c2), .reg_we(r_iwe && ra[7:4] == 4'h3), .ram_q(psac2_ram_q),
	.h(h), .v(v), .flip(flip), .wrap(wrap[1]), .rom_addr(p2_addr), .visible(p2_vis));

wire        spr_req;
wire [16:0] spr_addr;
wire [15:0] dq_r;
wire  [7:0] spr_pix;
sprites sprites(.clk(clk), .ce_pix(ce_pix), .ph(ph), .cpu_a(sa[10:0]), .cpu_d(sdo), .cpu_we(s_mwe & sprram_cs), .cpu_q(sprram_q),
	.h(h), .v(v), .flip(flip), .rom_req(spr_req), .rom_addr(spr_addr), .quiet(quiet), .rom_data(dq_r),
	.pix(spr_pix), .late(sprites_late));

wire [7:0] p1_q, p2_q;
sdram sdram(.clk(clk), .ready_clk(clk_ready), .ph(ph), .loading(rom_loading), .quiet(quiet),
	.wr_req(rom_wr & rom_loading & in_sdram), .wr_addr(sd_waddr), .wr_data(rom_data), .wr_ack(sd_ack),
	.cpu_req(r_bank_cs & ~rst), .cpu_addr({bank, ra[13:0]}), .cpu_q(r_data),
	.psac1_addr(p1_addr), .psac1_q(p1_q), .psac2_addr(p2_addr), .psac2_q(p2_q),
	.spr_req(spr_req), .spr_addr(spr_addr), .dq_r(dq_r), .init_done(sd_ready),
	.sd_a(sd_a), .sd_ba(sd_ba), .sd_ras_n(sd_ras_n), .sd_cas_n(sd_cas_n), .sd_we_n(sd_we_n),
	.sd_dqml(sd_dqml), .sd_dqmh(sd_dqmh), .sd_dout(sd_dout), .sd_oe(sd_oe), .sd_din(sd_din));

// ------------------------------------------------------------------ text
// 32x32 characters of 8x8, the picture starts at character row 2
wire [7:0] tx = h[7:0] ^ {8{flip}};
wire [7:0] ty = (flip ? 8'd223 - v[7:0] : v[7:0]) + 8'd16;
wire [7:0] t_code, t_attr, t_cq0, t_cq1;
dpram #(10, 8) ram_code(.clk(clk), .a_addr(fa[9:0]), .a_din(fdo), .a_we(f_mwe & fgram_cs & ~fa[10]), .a_dout(t_cq0),
	.b_addr({ty[7:3], tx[7:3]}), .b_dout(t_code));
dpram #(10, 8) ram_attr(.clk(clk), .a_addr(fa[9:0]), .a_din(fdo), .a_we(f_mwe & fgram_cs & fa[10]), .a_dout(t_cq1),
	.b_addr({ty[7:3], tx[7:3]}), .b_dout(t_attr));
assign fgram_q = fa[10] ? t_cq1 : t_cq0;

wire [7:0] font0, font1;            // low and high bit of the pen
wire [12:0] font_a = {t_attr[1:0], t_code, ty[2:0]};
dpram #(13, 8) rom_t0(.clk(clk), .a_addr(rom_addr[13:1]), .a_din(rom_data), .a_we(font_we & ~rom_addr[0]), .a_dout(), .b_addr(font_a), .b_dout(font0));
dpram #(13, 8) rom_t1(.clk(clk), .a_addr(rom_addr[13:1]), .a_din(rom_data), .a_we(font_we &  rom_addr[0]), .a_dout(), .b_addr(font_a), .b_dout(font1));

// ------------------------------------------------------------------ pixel pipeline
// stage 1: text and sprites known, layers being read; stage 2: PROMs; stage 3: colour
reg [5:0] t1, t2;
reg [7:0] s1, s2, l1, l2;           // the ROM bytes are inverted pens
reg       v11, v12, v21, v22;
reg       hb1, hb2, vb1, vb2;
always @(posedge clk) if (ce_pix) begin
	t1  <= {t_attr[7:4], font1[~tx[2:0]], font0[~tx[2:0]]};
	s1  <= spr_pix;
	v11 <= p1_vis & enable[0];
	v21 <= p2_vis & enable[1];
	hb1 <= h[8];
	vb1 <= vbl;

	t2  <= t1;
	s2  <= s1;
	v12 <= v11;
	v22 <= v21;
	l1  <= p1_q;
	l2  <= p2_q;
	hb2 <= hb1;
	vb2 <= vb1;
end

wire [11:0] c_l1, c_l2, c_t, c_s;
wire [1:0] prom_sel = (prom_a[13:10] < 4'd3) ? 2'd0 : (prom_a[13:10] < 4'd6) ? 2'd1 : (prom_a[13:10] < 4'd9) ? 2'd2 : 2'd3;
wire [3:0] prom_col = prom_a[13:10] - {2'b00, prom_sel} - {1'b0, prom_sel, 1'b0};      // 0 blue, 1 green, 2 red
generate for (g = 0; g < 3; g = g + 1) begin : prom
	dpram #(10, 4) prom_l1(.clk(clk), .a_addr(prom_a[9:0]), .a_din(rom_data[3:0]), .a_we(prom_wr && prom_sel == 0 && prom_col == g), .a_dout(),
		.b_addr({pal1, l1}), .b_dout(c_l1[g*4 +: 4]));
	dpram #(10, 4) prom_l2(.clk(clk), .a_addr(prom_a[9:0]), .a_din(rom_data[3:0]), .a_we(prom_wr && prom_sel == 1 && prom_col == g), .a_dout(),
		.b_addr({pal2, l2}), .b_dout(c_l2[g*4 +: 4]));
	dpram #(10, 4) prom_tx(.clk(clk), .a_addr(prom_a[9:0]), .a_din(rom_data[3:0]), .a_we(prom_wr && prom_sel == 2 && prom_col == g), .a_dout(),
		.b_addr({4'd0, t2}), .b_dout(c_t[g*4 +: 4]));
	dpram #(8, 4)  prom_sp(.clk(clk), .a_addr(prom_a[7:0]), .a_din(rom_data[3:0]), .a_we(prom_wr && prom_a[13:10] == 4'd9 && prom_a[9:8] == g), .a_dout(),
		.b_addr(s2), .b_dout(c_s[g*4 +: 4]));
end endgenerate

always @(posedge clk) if (ce_pix) begin
	hblank <= hb2;
	vblank <= vb2;
	if (hb2 | vb2)               rgb4 <= 12'd0;
	else if (t2[1:0] != 0)       rgb4 <= c_t;
	else if (s2[3:0] != 0)       rgb4 <= c_s;
	else if (v12 && l1 != 8'hFF) rgb4 <= c_l1;
	else if (v22 && l2 != 8'hFF) rgb4 <= c_l2;
	else                         rgb4 <= 12'd0;
end

reg [1:0] hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	{hsync, hs_d} <= {hs_d, hs};
	{vsync, vs_d} <= {vs_d, vs};
end

// 220, 470, 1000 and 2000 ohm from the top bit down
function automatic [7:0] dac(input [3:0] d);
	case (d)
		4'd0:  return 8'd0;
		4'd1:  return 8'd16;
		4'd2:  return 8'd31;
		4'd3:  return 8'd47;
		4'd4:  return 8'd66;
		4'd5:  return 8'd82;
		4'd6:  return 8'd98;
		4'd7:  return 8'd113;
		4'd8:  return 8'd142;
		4'd9:  return 8'd157;
		4'd10: return 8'd173;
		4'd11: return 8'd189;
		4'd12: return 8'd208;
		4'd13: return 8'd224;
		4'd14: return 8'd239;
		4'd15: return 8'd255;
	endcase
endfunction
assign rgb = {dac(rgb4[11:8]), dac(rgb4[7:4]), dac(rgb4[3:0])};

endmodule

// T80 with one-clock strobes
module z80
(
	input         clk, clk_step, ce, reset, int_n, nmi_n,
	output [15:0] a,
	input   [7:0] di,
	output  [7:0] dout,
	output        mem_we,           // first clock of a write
	output        io_we,
	output        io_rd_end,        // first clock after an I/O read
	output  [7:0] io_rd_port,       // its port; the address bus has moved on by then
	output        io                // I/O address on the bus
);

wire m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire [229:0] regs;                  // only read by the simulation
wire   [7:0] r_reg = regs[47:40];
T80s cpu
(
	.RESET_n(~reset), .CLK(clk_step), .CEN(ce),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(di_mux), .DO(dout),
	.REG(regs), .DIRSet(1'b0), .DIR(230'd0), .ISet_out()
);

`ifdef VERILATOR
// NMIs, and NMIs whose handler starts with the maskable interrupt still enabled (must stay 0)
reg [31:0] nmis = 0, nmis_ei = 0;
reg        f66_d = 0;
wire       f66 = ~m1_n & ~mreq_n & ~rd_n & (a == 16'h0066);
always @(posedge clk) begin
	f66_d <= f66;
	if (f66 & ~f66_d) begin nmis <= nmis + 1; nmis_ei <= nmis_ei + 32'(regs[210]); end
end
`endif

wire inta   = ~iorq_n & ~m1_n;
wire mem_wr = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n;
wire io_rd  = ~iorq_n & ~rd_n & m1_n;
reg  mem_wr_d, io_wr_d, io_rd_d;
always @(posedge clk) {mem_wr_d, io_wr_d, io_rd_d} <= {mem_wr, io_wr, io_rd};
assign mem_we    = mem_wr & ~mem_wr_d;
assign io_we     = io_wr & ~io_wr_d;
assign io_rd_end = ~io_rd & io_rd_d;
assign io        = ~iorq_n & m1_n;
reg [7:0] port;
always @(posedge clk) if (io_rd) port <= a[7:0];
assign io_rd_port = port;

wire [7:0] di_mux = inta ? 8'hFF : di;

endmodule
