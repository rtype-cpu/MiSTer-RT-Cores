//============================================================================
//  The Predators (Williams / Q Video System, 1986, prototype)
//
//  clk is 48 MHz: 68000 8 MHz, picture sequencer 4 MHz, pixels 8 MHz, sound
//  processors 1 MHz, 6840 800 kHz, 8035 2 MHz.
//
//  All four stations run; the picture is that of the station "view".
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter BOARDS = 8)
(
	input             clk,
	input             reset,
	input             pause,

	// loading
	input             ld_wr,
	input      [19:0] ld_a,
	input       [7:0] ld_d,

	// program ROM outside, 64K words
	output reg        rom_req,      // one clock
	output     [15:0] rom_addr,
	input      [15:0] rom_q,
	input             rom_ok,       // from two clocks before the data on

	// vector ROMs outside, 64K x 32
	output            vec_req,      // stays until vec_ok
	output     [15:0] vec_addr,
	input      [31:0] vec_q,
	input             vec_ok,       // one clock, with the data

	// controls
	input       [7:0] dsw,
	input      [31:0] stick,
	input      [31:0] btn,

	// settings memory, second port
	input       [9:0] nv_a,
	input       [7:0] nv_d,
	input             nv_we,
	output      [7:0] nv_q,
	output reg        nv_dirty,     // one clock: the game wrote

	input       [1:0] view,
	input             flip,
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix,
	output reg  [7:0] r, g, b,
	output reg        hblank, vblank, hsync, vsync,

	output reg signed [15:0] audio
`ifdef SIMLOG
	, output dbg_run, output reg dbg_wr, dbg_snd, output reg [7:0] dbg_a, output reg [15:0] dbg_d, output reg dbg_as, output reg [23:0] dbg_ea, output reg [15:0] dbg_q, output reg dbg_rw
`endif
);

// ------------------------------------------------------------------ clocks
reg  [2:0] div6;
reg  [3:0] div12;
reg  [5:0] div48, div60;
reg  [8:0] div360;
// The picture goes on during a pause. A pause starts and ends at the same place of the picture, so that the game goes on exactly as without it.
reg  held = 0;
wire run = ~held;
wire phi1 = run && div6 == 0, phi2 = run && div6 == 3;
wire tick = run && div12 == 11;
wire cen_s = run && div48 == 47;
wire cen_t = run && div60 == 59;
wire cen_i = run && div360 == 359;
always @(posedge clk) begin
	if (run) begin
		div6   <= div6 == 5 ? 3'd0 : div6 + 1'd1;
		div12  <= div12 == 11 ? 4'd0 : div12 + 1'd1;
		div48  <= div48 == 47 ? 6'd0 : div48 + 1'd1;
		div60  <= div60 == 59 ? 6'd0 : div60 + 1'd1;
		div360 <= div360 == 359 ? 9'd0 : div360 + 1'd1;
	end
	if (reset) begin div6 <= 0; div12 <= 0; div48 <= 0; div60 <= 0; div360 <= 0; end
end

// ------------------------------------------------------------------ loading
// 00000 program, 20000 vectors: the two parts outside
// 60000 colours of the vectors, 68000 sound, 78000 8035, 79000 sine, 79200 colour PROMs, 79400 control PROMs
wire ld_col = ld_wr && ld_a[19:15] == 5'b01100;
wire ld_snd = ld_wr && ld_a[19:15] >= 5'b01101 && ld_a < 20'h78000;
wire ld_io  = ld_wr && ld_a[19:12] == 8'h78;
wire ld_sin = ld_wr && ld_a[19:9] == 11'h3C8;
wire ld_pal = ld_wr && ld_a[19:9] == 11'h3C9;
wire ld_uc  = ld_wr && ld_a >= 20'h79400 && ld_a < 20'h79C00;

// ------------------------------------------------------------------ 68000
wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2;
wire [23:1] eab;
wire [15:0] cpu_do;
reg  [15:0] cpu_di;
reg         dtackn;
reg   [2:0] ipl;
wire        iack = fc0 & fc1 & fc2 & ~asn;
reg   [7:0] rst_cnt;
wire        cpu_rst = reset | rst_cnt != 8'hFF;
always @(posedge clk) if (reset) rst_cnt <= 0; else if (phi1 && rst_cnt != 8'hFF) rst_cnt <= rst_cnt + 1'd1;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(reset), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(), .VMAn(), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(dtackn), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(cpu_di), .oEdb(cpu_do), .eab(eab)
);

wire [23:0] a = {eab, 1'b0};
wire as = ~asn & ~iack;
wire cs_rom = a[23:17] == 7'h00;
wire cs_ptm = a[23:4]  == 20'h40000;
wire cs_vid = a[23:8]  == 16'h6000;
wire cs_dsw = a[23:1]  == 23'h400000;
wire cs_in  = a[23:3]  == 21'h100001 || a[23:3] == 21'h100002;    // 800008-800017
wire cs_snd = a[23:4]  == 20'h80002;
wire cs_msk = a[23:1]  == 23'h500000;
wire cs_nv  = a[23:10] == 14'h3000;
wire cs_ram = a[23:17] == 7'h7F;

wire ds = as & ~(udsn & ldsn);
reg  as_old, ds_old;
always @(posedge clk) begin as_old <= as; ds_old <= ds; end
wire acc = ds & ~ds_old;                    // one clock in each access
wire wr  = acc & ~rwn;
wire rd  = acc & rwn;
wire [1:0] be = {~udsn, ~ldsn};

always @(posedge clk) rom_req <= as & ~as_old & cs_rom & rwn;
assign rom_addr = eab[16:1];
reg rom_wait;
always @(posedge clk) if (~as) rom_wait <= 0; else if (rom_req) rom_wait <= 1;
always @* dtackn = ~as ? 1'b1 : (cs_rom & rwn) ? ~(rom_wait & rom_ok) : 1'b0;

`ifdef SIMLOG
assign dbg_run = run;
always @(posedge clk) begin dbg_wr <= wr & cs_vid; dbg_snd <= wr & cs_snd; dbg_a <= a[7:0]; dbg_d <= cpu_do; end
reg as_o; always @(posedge clk) begin as_o <= ~asn; dbg_as <= as_o & asn; if (~asn) begin dbg_ea <= a; dbg_rw <= rwn; dbg_q <= rwn ? cpu_di : cpu_do; end end
`endif

// memory
wire [15:0] ram_q, nv_w;
dpram #(16, 8) ram_hi (.clk(clk), .a_addr(eab[16:1]), .a_din(cpu_do[15:8]), .a_we(wr & cs_ram & be[1]), .a_dout(ram_q[15:8]), .b_addr(16'd0), .b_dout());
dpram #(16, 8) ram_lo (.clk(clk), .a_addr(eab[16:1]), .a_din(cpu_do[7:0]),  .a_we(wr & cs_ram & be[0]), .a_dout(ram_q[7:0]),  .b_addr(16'd0), .b_dout());

wire [7:0] nv_qh, nv_ql;
nvmem nv_hi (.clk(clk), .a_addr(eab[9:1]), .a_din(cpu_do[15:8]), .a_we(wr & cs_nv & be[1]), .a_dout(nv_w[15:8]), .b_addr(nv_a[9:1]), .b_din(nv_d), .b_we(nv_we & ~nv_a[0]), .b_dout(nv_qh));
nvmem nv_lo (.clk(clk), .a_addr(eab[9:1]), .a_din(cpu_do[7:0]),  .a_we(wr & cs_nv & be[0]), .a_dout(nv_w[7:0]),  .b_addr(nv_a[9:1]), .b_din(nv_d), .b_we(nv_we & nv_a[0]),  .b_dout(nv_ql));
assign nv_q = nv_a[0] ? nv_ql : nv_qh;
always @(posedge clk) nv_dirty <= wr & cs_nv;

// timer
wire [7:0] ptm_do;
wire       ptm_irq;
reg  [7:0] ptm_q;
ptm6840 ptm (.clk(clk), .cen(cen_t), .rst(reset), .wr(wr & cs_ptm & be[0]), .rd(rd & cs_ptm & be[0]), .rs(eab[3:1]), .din(cpu_do[7:0]), .dout(ptm_do), .irq(ptm_irq));
always @(posedge clk) if (rd) ptm_q <= ptm_do;

// controls
wire [11:0] io_a;
reg   [7:0] io_rom[0:4095], io_q;
always @(posedge clk) begin if (ld_io) io_rom[ld_a[11:0]] <= ld_d; io_q <= io_rom[io_a]; end
wire  [7:0] in_q;
wire  [2:0] in_a = {~eab[3], eab[2:1]};     // 800008 is the first
io_board io
(
	.clk(clk), .cen(cen_i), .rst(reset), .rom_a(io_a), .rom_d(io_q), .stick(stick), .btn(btn),
	.host_rd(rd & cs_in), .host_a(in_a), .host_q(in_q)
);

always @(posedge clk) if (as) cpu_di <=
	cs_rom ? rom_q :
	cs_ram ? ram_q :
	cs_nv  ? nv_w :
	cs_ptm ? {8'd0, ptm_q} :
	cs_dsw ? {8'd0, dsw} :
	cs_in  ? {8'd0, in_q} : 16'd0;

// interrupts: timer 1, stations 2-5
wire  [3:0] busy;
reg   [3:0] mask;
always @(posedge clk) begin
	if (wr & cs_msk & be[1]) mask <= cpu_do[11:8];
	if (reset) mask <= 0;
	ipl <= (mask[3] & ~busy[3]) ? 3'd5 : (mask[2] & ~busy[2]) ? 3'd4 : (mask[1] & ~busy[1]) ? 3'd3 :
	       (mask[0] & ~busy[0]) ? 3'd2 : ptm_irq ? 3'd1 : 3'd0;
end

// ------------------------------------------------------------------ picture timing: 512 x 260
reg  [8:0] h, v;
reg  [2:0] pdiv;
wire pce = pdiv == 5;
always @(posedge clk) begin
	pdiv <= pce ? 3'd0 : pdiv + 1'd1;
	ce_pix <= pce;
	if (pce) begin
		h <= h + 1'd1;
		if (&h) v <= v == 9'd259 ? 9'd0 : v + 1'd1;
	end
	if (reset & 1'b0) begin h <= 0; v <= 0; end
end
always @(posedge clk) if (reset) held <= 0; else if (pce && h == 9'd511 && v == 9'd251) held <= pause;
wire swap_now = run & pce & (h == 9'd511) & (v == 9'd19);

// ------------------------------------------------------------------ sequencer
wire  [8:0] uc_a;
reg   [7:0] uc0[0:511], uc1[0:511], uc2[0:511], uc3[0:511];
reg  [31:0] ucode;
wire [10:0] uc_l = ld_a[10:0] - 11'h400;
always @(posedge clk) begin
	if (ld_uc) case (uc_l[10:9])
		0: uc0[uc_l[8:0]] <= ld_d;
		1: uc1[uc_l[8:0]] <= ld_d;
		2: uc2[uc_l[8:0]] <= ld_d;
		3: uc3[uc_l[8:0]] <= ld_d;
	endcase
	ucode <= {uc3[uc_a], uc2[uc_a], uc1[uc_a], uc0[uc_a]};
end

reg  [7:0] col_rom[0:32767], col_q;
always @(posedge clk) begin if (ld_col) col_rom[ld_a[14:0]] <= ld_d; col_q <= col_rom[vec_addr[15:1]]; end

wire        o_line, o_clear;
wire  [1:0] o_scr;
wire [16:0] o_x, o_y;
wire [19:0] o_vec;
wire  [8:0] o_first, o_last;
wire [63:0] clip;
wire  [3:0] page;
pic_sequencer seq
(
	.clk(clk), .rst(reset), .tick(tick), .swap_now(swap_now),
	.wr(wr & cs_vid & (a[7:4] >= 4) & (a[7:4] <= 8) & ~a[3]), .reg_a(a[6:4] - 3'd4), .scr_a(a[2:1]), .din(cpu_do), .be(be), .busy(busy),
	.pc(uc_a), .ucode(ucode),
	.vec_req(vec_req), .vec_addr(vec_addr), .vec_ack(vec_ok), .vec_data({vec_addr[0] ? col_q[7:4] : col_q[3:0], vec_q}),
	.o_line(o_line), .o_clear(o_clear), .o_scr(o_scr), .o_x(o_x), .o_y(o_y), .o_vec(o_vec), .o_first(o_first), .o_last(o_last),
	.clip(clip), .page(page)
);

reg  [1:0] shown;
always @(posedge clk) if (reset | v == 9'd255) shown <= view;

wire  [3:0] f_we;
wire [16:0] f_a[0:3];
wire  [3:0] f_d[0:3], side_q[0:3];
reg  [15:0] side_a;
genvar k;
generate for (k = 0; k < 4; k = k + 1) begin : pic
	picture picture
	(
		.clk(clk), .rst(reset), .o_line(o_line & (o_scr == k)), .o_clear(o_clear & (o_scr == k)), .o_page(page[k]),
		.o_x(o_x), .o_y(o_y), .o_vec(o_vec), .o_first(o_first), .o_last(o_last), .clip(clip[k*16 +: 16]), .active(),
		.pr_we(ld_sin), .pr_a(ld_a[8:0]), .pr_d(ld_d),
		.f_we(f_we[k]), .f_a(f_a[k]), .f_d(f_d[k]), .rd_a(side_a), .rd_q(side_q[k])
	);
end endgenerate

// lower part of the picture: 278 x 232, two pages
reg         mw; reg [16:0] mwa, mra; reg [3:0] mwd;
wire  [3:0] mid_q;
always @(posedge clk) begin mw <= f_we[shown]; mwa <= f_a[shown]; mwd <= f_d[shown]; end
dpram #(17, 4) middle (.clk(clk), .a_addr(mwa), .a_din(mwd), .a_we(mw), .a_dout(), .b_addr(mra), .b_dout(mid_q));

// ------------------------------------------------------------------ output
reg [7:0] pal_rg[0:15];
reg [3:0] pal_b[0:15];
always @(posedge clk) if (ld_pal & ld_a[4] & ~|ld_a[8:6]) begin
	if (ld_a[5]) pal_b[ld_a[3:0]] <= ld_d[3:0]; else pal_rg[ld_a[3:0]] <= ld_d;
end
function [7:0] level(input [3:0] n);
	level = (n[0] ? 8'h0E : 8'h00) + (n[1] ? 8'h1F : 8'h00) + (n[2] ? 8'h43 : 8'h00) + (n[3] ? 8'h8F : 8'h00);
endfunction

wire hb = h < 9'd48 || h >= 9'd436;
wire vb = v < 9'd20 || v >= 9'd252;
// every position keeps the whole sync in the blank part: h 456-508 of 436-559, v 253-270 of 252-279
// a new position counts from line 15 on, after the syncs and before the picture, so that no sync pulse is ever cut
reg  [3:0] hpos, vpos;
always @(posedge clk) if (pce && h == 0 && v == 9'd15) begin hpos <= h_adj; vpos <= v_adj; end
wire [8:0] hs0 = 9'd464 + {{5{hpos[3]}}, hpos};
wire [8:0] vs0 = 9'd261 + {{5{vpos[3]}}, vpos};
wire [8:0] vd  = v >= vs0 ? v - vs0 : v + 9'd260 - vs0;
wire [8:0] hd  = h - hs0;
// the page may change only before the first line
reg  [8:0] rx, rxo;
reg  [7:0] ry;
reg [15:0] ryo;
reg        rp, is_mid;
wire [8:0] sx = rx - 9'd326;
wire [3:0] rd_q = is_mid ? mid_q : side_q[shown];
always @(posedge clk) begin
	rx <= flip ? 9'd483 - h : h; ry <= flip ? 8'd15 - v[7:0] : v[7:0]; rp <= ~page[shown];
	is_mid <= rx < 9'd326;
	side_a <= {rp, ry, sx[6:0]};
	ryo <= (ry - 8'd20) * 9'd278; rxo <= rx - 9'd48;
	mra <= {rp, ryo + {7'd0, rxo}};
	if (pce) begin
		hblank <= hb; vblank <= vb;
		hsync <= hd < 9'd38;
		if (hd == 0) vsync <= vd < 9'd3;
		{r, g, b} <= (hb | vb) ? 24'd0 : {level(pal_rg[rd_q][7:4]), level(pal_rg[rd_q][3:0]), level(pal_b[rd_q])};
	end
end

// ------------------------------------------------------------------ sound: boards 0-3 and 4-7 belong to stations 0-3
reg  [15:0] sr_a;
reg   [7:0] snd_rom[0:65535], sr_q;
wire [15:0] sl_a = ld_a[15:0] - 16'h8000;
always @(posedge clk) begin if (ld_snd) snd_rom[sl_a] <= ld_d; sr_q <= snd_rom[sr_a]; end

wire [15:0] s_a[0:7];
reg   [7:0] s_d[0:7];
wire  [7:0] dac[0:7];
wire signed [15:0] cvsd[0:7];
always @(posedge clk) begin
	sr_a <= s_a[div48[4:2]];
	if (div48[1:0] == 2'd3 && !div48[5]) s_d[div48[4:2]] <= sr_q;
end

genvar i;
generate for (i = 0; i < 8; i = i + 1) begin : snd
	if (i % 4 < BOARDS / 2) begin : on
		sound_board sb
		(
			.clk(clk), .cen(cen_s), .rst(reset), .cmd_wr(wr & cs_snd & (eab[3:1] == i)), .cmd(cpu_do[7:0]),
			.rom_a(s_a[i]), .rom_d(s_d[i]), .dac(dac[i]), .cvsd(cvsd[i])
		);
	end
	else begin : off
		assign s_a[i] = 0; assign dac[i] = 0; assign cvsd[i] = 0;
	end
end endgenerate

// Speech 0.8 behind its filter, converter 0.1 of the full range, as in MAME; both boards at half volume.
// The filter is linear, so one serves the sum of both boards.
reg signed [8:0]  dsum;
reg signed [16:0] csum;
reg signed [27:0] mix;
wire signed [16:0] speech;
speech_filter speech_filter (.clk(clk), .reset(reset), .in(csum), .out(speech));
always @(posedge clk) begin
	dsum <= $signed({1'b0, dac[{1'b0, shown}]}) + $signed({1'b0, dac[{1'b1, shown}]}) - 10'sd256;
	csum <= cvsd[{1'b0, shown}] + cvsd[{1'b1, shown}];
	mix  <= speech * 10'sd102 + dsum * 14'sd3277;
	audio <= mix >>> 8;
end

endmodule

// Two ports that both read and write
module nvmem
(
	input            clk,
	input      [8:0] a_addr, input [7:0] a_din, input a_we, output reg [7:0] a_dout,
	input      [8:0] b_addr, input [7:0] b_din, input b_we, output reg [7:0] b_dout
);
reg [7:0] mem[0:511];
always @(posedge clk) begin if (a_we) mem[a_addr] <= a_din; a_dout <= mem[a_addr]; end
always @(posedge clk) begin if (b_we) mem[b_addr] <= b_din; b_dout <= mem[b_addr]; end
endmodule
