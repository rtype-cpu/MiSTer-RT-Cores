//============================================================================
//  Mouser (UPL 83001, 1983)
//
//  Two Z80 at 4 MHz, the program of the first one is encrypted: a PROM turns
//  the bytes it fetches as instructions into others. Two AY-3-8910 at 2 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mouser_board
`ifdef VERILATOR
#(parameter DOT = 4)                  // clocks for each dot, half of them for speed
`else
#(parameter DOT = 8)
`endif
(
	input             clk,            // DOT x 6.144 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where a processor does something
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,        // simulation: frame and tempo of MAME

	// 0000 program, 6000 sound program, 8000 pictures (2 x 2000),
	// C000 instruction PROMs (high, low), C200 colour PROMs
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1,          // A000
	input       [7:0] in_p2,          // B800
	input       [7:0] in_sys,         // A800
	input       [7:0] in_dsw,         // B000
	input             turn,
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output reg  [7:0] prom_q,         // BBGGGRRR
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

// The game stops and goes on only at the end of a picture. A picture is a whole
// number of processor steps, so a pause changes nothing in the game.
wire picture_end;
reg  stop = 0;
always @(posedge clk) if (reset) stop <= 0; else if (picture_end) stop <= pause;
wire frame_go = picture_end & ~pause;          // the game gets its frame interrupt

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

// 8 MHz steps, half a clock of a Z80 each: 49.152 MHz x 125 / 768
localparam [10:0] CDIV = 96 * DOT;
reg  [9:0] cacc = 0;
reg        step = 0, half = 0;
wire [10:0] cnext = cacc + 11'd125;
always @(posedge clk) begin
	step <= 0;
	if (!stop) begin
		if (cnext >= CDIV) begin cacc <= cnext - CDIV; step <= 1; half <= ~half; end
		else cacc <= cnext[9:0];
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

reg  aydiv = 0;
always @(posedge clk) if (cen_p) aydiv <= ~aydiv;
wire ce_ay = cen_p & aydiv;

reg  [7:0] mdi, sdi;
reg        m_nmi = 0, s_nmi = 0, s_int = 0;
reg  rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;

// The simulation gives the processors their inputs half a cycle early, so that
// nothing of them has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_mnmi = 1, c_snmi = 1, c_sint = 1;
reg [7:0] c_mdi = 0, c_sdi = 0;
wire      c_n = ~c_p;
always @(posedge cpu_clk) begin
	if (step) c_p <= ~half;
	{c_mdi, c_sdi, c_mnmi, c_snmi, c_sint} <= {mdi, sdi, ~m_nmi, ~s_nmi, ~s_int};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n;
wire [7:0] c_mdi = mdi, c_sdi = sdi;
wire       c_mnmi = ~m_nmi, c_snmi = ~s_nmi, c_sint = ~s_int;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start;
mouser_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

assign picture_end = line_start & (v == 9'd239);

// Tempo of the sound program: four times in each picture. Its source on the
// board is not known; bit 5 of the line counter gives four such edges.
reg [14:0] mcnt = 0;
always @(posedge clk) if (reset) mcnt <= 0; else if (ce_pix && !stop) mcnt <= (mcnt == 15'd25599) ? 15'd0 : mcnt + 1'd1;
wire tempo = as_mame ? (ce_pix & (mcnt == 15'd25599)) : (line_start & (v[4:0] == 5'd31) & ~v[5] & ~v[8] & ~stop);

// ---------------------------------------------------------------- coins

// The program looks at the coins once for each picture, and not at all for up to
// five pictures while it sets up a scene. A coin therefore stays for at least seven.
reg  [2:0] hold1 = 0, hold2 = 0;
reg  [1:0] coin_old = 0;
wire [1:0] coin = ~in_sys[1:0];
always @(posedge clk) begin
	coin_old <= coin;
	if (frame_go && hold1 != 0) hold1 <= hold1 - 1'd1;
	if (frame_go && hold2 != 0) hold2 <= hold2 - 1'd1;
	if (coin[0] & ~coin_old[0]) hold1 <= 3'd7;
	if (coin[1] & ~coin_old[1]) hold2 <= 3'd7;
	if (reset | as_mame) begin hold1 <= 0; hold2 <= 0; end
end
wire [7:0] sys = in_sys & ~{6'd0, hold2 != 0, hold1 != 0};

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_wr_n, m_rd_n;
reg         nmi_on = 0, flip_x = 0, flip_y = 0;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(c_mnmi), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~m_mreq_n & ~m_wr_n;
reg  mwr_old = 0;
always @(posedge clk) mwr_old <= mwr_now;
wire mwr = mwr_now & ~mwr_old;

wire sel_ram  = ma[15:12] == 4'h6 && ma[11:10] != 2'b11;   // 6000-6BFF
wire sel_vram = ma[15:10] == 6'b1001_00;                   // 9000-93FF
wire sel_sram = ma[15:10] == 6'b1001_10;                   // 9800-9BFF
wire sel_cram = ma[15:10] == 6'b1001_11;                   // 9C00-9FFF
wire sel_a0   = ma[15:11] == 5'b1010_0;
wire sel_a8   = ma[15:11] == 5'b1010_1;
wire sel_b0   = ma[15:11] == 5'b1011_0;
wire sel_b8   = ma[15:11] == 5'b1011_1;

wire [7:0] rom_q, ram_q, vram_q, sram_q, cram_q;
reg  [7:0] op_q;

always @(posedge clk) begin
	mdi <= ma[15:13] < 3'd3 ? (m_m1_n ? rom_q : op_q) :
	       sel_ram  ? ram_q  :
	       sel_vram ? vram_q :
	       sel_sram ? sram_q :
	       sel_cram ? cram_q :
	       sel_a0   ? in_p1  :
	       sel_a8   ? sys    :
	       sel_b0   ? in_dsw :
	       sel_b8   ? in_p2  : 8'h00;
end

dpram #(15) main_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:13] < 3'd3), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom_q)
);

// instruction PROMs, two of 256 x 4
reg [3:0] op_hi[0:255], op_lo[0:255];
always @(posedge clk) begin
	if (rom_wr && rom_addr[15:8] == 8'hC0) op_hi[rom_addr[7:0]] <= rom_data[3:0];
	if (rom_wr && rom_addr[15:8] == 8'hC1) op_lo[rom_addr[7:0]] <= rom_data[3:0];
	op_q <= {op_hi[rom_q], op_lo[rom_q]};
end

// The RAMs are cleared before the start, as MAME has them
reg  [12:0] clr = 0;
always @(posedge clk) if (!reset) clr <= 0; else clr <= clr + 1'd1;
wire [11:0] ram_a  = reset ? clr[11:0] : ma[11:0];
wire  [7:0] ram_d  = reset ? 8'h00 : mdo;

dpram #(12) ram      (.clk(clk), .a_addr(ram_a),      .a_din(ram_d), .a_we(reset | (mwr & sel_ram)),  .a_dout(ram_q),  .b_addr(12'd0), .b_dout());

wire [9:0] vram_a;
wire [7:0] sram_a, vq, cq, sq;
dpram #(10) videoram (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_vram)), .a_dout(vram_q), .b_addr(vram_a), .b_dout(vq));
dpram #(10) colorram (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_cram)), .a_dout(cram_q), .b_addr(vram_a), .b_dout(cq));
dpram #(10) spriteram(.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_sram)), .a_dout(sram_q), .b_addr({2'd0, sram_a}), .b_dout(sq));

// A000 NMI on, A001 and A002 0 turns the picture; B800 sound
reg  [7:0] sound;
wire       w_latch = mwr & sel_a0, w_sound = mwr & sel_b8;
always @(posedge clk) begin
	if (w_latch) case (ma[2:0])
		0: nmi_on <= mdo[0];
		1: flip_x <= ~mdo[0];
		2: flip_y <= ~mdo[0];
		default: ;
	endcase
	if (!nmi_on) m_nmi <= 0;
	else if (frame_go) m_nmi <= 1;
	if (reset) begin nmi_on <= 0; flip_x <= 1; flip_y <= 1; m_nmi <= 0; end
end

// ---------------------------------------------------------------- sound processor

wire [15:0] sa;
wire  [7:0] sdo;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_wr_n, s_rd_n;

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(c_sint), .NMI_n(c_snmi), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(c_sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire swr_now = ~s_mreq_n & ~s_wr_n;
wire iow_now = ~s_iorq_n & ~s_wr_n;
wire lrd_now = ~s_mreq_n & ~s_rd_n & (sa[15:12] == 4'h3);
reg  swr_old = 0, iow_old = 0, lrd_old = 0;
always @(posedge clk) {swr_old, iow_old, lrd_old} <= {swr_now, iow_now, lrd_now};
wire swr = swr_now & ~swr_old;
wire iow = iow_now & ~iow_old;

wire [7:0] srom_q, sramq;
always @(posedge clk) begin
	case (sa[15:12])
		4'h0:    sdi <= srom_q;
		4'h2:    sdi <= sramq;
		4'h3:    sdi <= sound;
		default: sdi <= 8'h00;
	endcase
end

dpram #(12) sound_rom
(
	.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:12] == 4'h6), .a_dout(),
	.b_addr(sa[11:0]), .b_dout(srom_q)
);
dpram #(10) sound_ram
(
	.clk(clk), .a_addr(reset ? clr[9:0] : sa[9:0]), .a_din(reset ? 8'h00 : sdo), .a_we(reset | (swr & (sa[15:10] == 6'b0010_00))), .a_dout(sramq),
	.b_addr(10'd0), .b_dout()
);

always @(posedge clk) begin
	if (w_sound) begin sound <= mdo; s_int <= 1; end
	else if (lrd_old & ~lrd_now) s_int <= 0;             // the read ends
	if (swr && sa[15:12] == 4'h4) s_nmi <= 0;
	else if (tempo && nmi_on) s_nmi <= 1;
	if (reset) begin sound <= 0; s_int <= 0; s_nmi <= 0; end
end

// ---------------------------------------------------------------- sound chips

wire [3:0] lev[0:5];
ay8910 ay1
(
	.clk(clk), .ce(ce_ay), .reset(~rst_n),
	.wr_addr(iow & (sa[7:1] == 7'h00) & sa[0]), .wr_data(iow & (sa[7:1] == 7'h00) & ~sa[0]), .din(sdo), .dout(),
	.port_a(8'hFF), .port_b(8'hFF), .lev_a(lev[0]), .lev_b(lev[1]), .lev_c(lev[2])
);
ay8910 ay2
(
	.clk(clk), .ce(ce_ay), .reset(~rst_n),
	.wr_addr(iow & (sa[7:1] == 7'h40) & sa[0]), .wr_data(iow & (sa[7:1] == 7'h40) & ~sa[0]), .din(sdo), .dout(),
	.port_a(8'hFF), .port_b(8'hFF), .lev_a(lev[3]), .lev_b(lev[4]), .lev_c(lev[5])
);

// measured levels of an AY-3-8910 output with 1 kOhm, 8191 is the loudest
function [12:0] volt(input [3:0] l);
	case (l)
		 0: volt = 13'd0;    1: volt = 13'd111;  2: volt = 13'd145;  3: volt = 13'd189;
		 4: volt = 13'd257;  5: volt = 13'd357;  6: volt = 13'd479;  7: volt = 13'd780;
		 8: volt = 13'd962;  9: volt = 13'd1576; 10: volt = 13'd2181; 11: volt = 13'd2897;
		12: volt = 13'd3871; 13: volt = 13'd4904; 14: volt = 13'd6491; 15: volt = 13'd8191;
	endcase
endfunction

// one after the other, the sum of six, at three quarters so that the loudest moments fit
reg  [2:0] turn_n = 0;
reg [15:0] sum = 0;
reg [12:0] one = 0;
wire [16:0] loud = {1'b0, sum} - {3'd0, sum[15:2]};
always @(posedge clk) begin
	turn_n <= turn_n + 1'd1;
	one    <= turn_n < 3'd6 ? volt(lev[turn_n]) : 13'd0;
	if (turn_n == 0) begin
		sum   <= 0;
		audio <= |loud[16:15] ? 16'sh7FFF : loud[15:0];
	end
	else sum <= sum + one;
end

// ---------------------------------------------------------------- picture

wire [12:0] gfx_a;
wire  [7:0] g0, g1;
wire  [5:0] pen;
dpram #(13) gfx0 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:13] == 3'd4), .a_dout(), .b_addr(gfx_a), .b_dout(g0));
dpram #(13) gfx1 (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:13] == 3'd5), .a_dout(), .b_addr(gfx_a), .b_dout(g1));

mouser_video video
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h(h), .v(v), .line_start(line_start),
	.flip_x(flip_x), .flip_y(flip_y), .turn(turn),
	.vram_a(vram_a), .vram_q(vq), .cram_q(cq), .sram_a(sram_a), .sram_q(sq),
	.gfx_a(gfx_a), .gfx0_q(g0), .gfx1_q(g1), .pen(pen)
);

reg [7:0] prom[0:63];
always @(posedge clk) begin
	if (rom_wr && rom_addr[15:6] == 10'h308) prom[rom_addr[5:0]] <= rom_data;
	prom_q <= prom[pen];
end

endmodule
