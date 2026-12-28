//============================================================================
//  Super Wing (Wing, 1985), board 8320
//
//  Two Z80, 3.072 MHz and 1.536 MHz, and two AY-3-8910 at 1.536 MHz, all from
//  one crystal of 18.432 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module superwng_board
`ifdef VERILATOR
#(parameter DOT = 4)                  // clocks for each dot, half of them for speed
`else
#(parameter DOT = 8)
`endif
(
	input             clk,            // DOT x 6.144 MHz
`ifdef VERILATOR
	input             cpu_clk, snd_clk, // have an edge only where that processor does something
	output            cpu_step, snd_step,
`endif
	input             reset,
	input             pause,
	output            stopped,        // the pause has begun
	input             as_mame,        // simulation: frame and tempo of MAME

	// 00000 program, 04000 first table, 08000 second table, 0C000 pictures,
	// 10000 sound program, 12000 colours
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1,          // A000
	input       [7:0] in_p2,          // A080
	input       [7:0] in_dsw1,        // A100
	input       [7:0] in_dsw2,        // A180
	input             has_hopper,     // imitation of a full coin hopper (added)
	output reg        hopper = 0,     // A000 written: motor of the coin hopper
	output reg  [1:0] coin_count = 0, // coin counters
	input             turn,
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output reg  [7:0] prom_q = 0,     // BBGGGRRR; changes with the four signals below
	output reg        hblank = 1, vblank = 1, hsync = 0, vsync = 0,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

wire [8:0] h, v;
wire       line_start;

// The game stops and goes on only at one place of the picture, behind all interrupts of the frame
reg        stop = 0;
assign     stopped = stop;
wire       stop_here = ce_pix && v == 9'd252 && h == 9'd0;
always @(posedge clk) if (reset) stop <= 0; else if (stop_here) stop <= pause;

// Each dot is half a clock of the main Z80, two dots are half a clock of the sound Z80
reg  [1:0] phase = 0;
wire       step = ce_pix & ~stop;
always @(posedge clk) if (step) phase <= phase + 1'd1;
wire cen_p = step & phase[0];
wire cen_n = step & ~phase[0];
wire sen_p = step & (phase == 2'd3);
wire sen_n = step & (phase == 2'd1);
wire ce_ay = sen_p;

reg  [7:0] mdi, sdi;
reg        m_nmi = 0, s_nmi = 0, s_int = 0;
reg  rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (step && phase == 2'd2) rst_n <= 1;

// The simulation gives the processors their inputs half a cycle early, so that
// nothing of them has to be worked out in the clocks between
`ifdef VERILATOR
wire [3:0] DOTS = DOT;
assign cpu_step = step | ~rst_n;
assign snd_step = (step & phase[0]) | ~rst_n;
reg       c_p = 0, c_n = 1, k_p = 0, k_n = 0;
reg       c_mnmi = 1, c_snmi = 1, c_sint = 1;
reg [7:0] c_mdi = 0, c_sdi = 0;
wire [1:0] ph1 = step ? phase + 2'd1 : phase;
always @(posedge cpu_clk) begin
	c_p <= ph1[0]; c_n <= ~ph1[0];
	{c_mdi, c_mnmi} <= {mdi, ~m_nmi};
end
always @(posedge snd_clk) begin
	k_p <= phase[1] ^ phase[0]; k_n <= ~(phase[1] ^ phase[0]);
	{c_sdi, c_snmi, c_sint} <= {sdi, ~s_nmi, ~s_int};
end
`else
wire       cpu_clk = clk, snd_clk = clk, c_p = cen_p, c_n = cen_n, k_p = sen_p, k_n = sen_n;
wire [7:0] c_mdi = mdi, c_sdi = sdi;
wire       c_mnmi = ~m_nmi, c_snmi = ~s_nmi, c_sint = ~s_int;
`endif

// ---------------------------------------------------------------- picture timing

wire hb, vb, hs, vs;
superwng_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

wire picture_end = line_start & (v == 9'd239) & ~stop;

// Tempo of the sound program: four times in each picture. Its source on the
// board is not known; bit 5 of the line counter gives four such edges.
reg [14:0] mcnt = 0;
always @(posedge clk) if (reset) mcnt <= 0; else if (step) mcnt <= (mcnt == 15'd25599) ? 15'd0 : mcnt + 1'd1;
wire tempo = as_mame ? (step & (mcnt == 15'd25599)) : (line_start & (v[4:0] == 5'd31) & ~v[5] & ~v[8] & ~stop);

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_wr_n, m_rd_n;
reg         nmi_on = 0, tile_bank = 0, flip = 0, table2 = 0;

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

wire sel_ram  = ma[15:12] == 4'h7;                         // 7000-7FFF
wire sel_code = ma[15:11] == 5'b1000_0;                    // 8000-87FF, back and front
wire sel_attr = ma[15:11] == 5'b1000_1;                    // 8800-8FFF
wire sel_wram = ma[15:9]  == 7'b1001_100;                  // 9800-99FF
wire sel_io   = ma[15:9]  == 7'b1010_000;                  // A000-A1FF

// Coin hopper: while its motor runs a coin leaves it every 18 pictures and stands
// before the sensor for 6 of them. Switch 1 tells which level the sensor gives then.
reg  [4:0] hop = 0;
always @(posedge clk) if (reset || !hopper) hop <= 0; else if (picture_end) hop <= (hop == 5'd17) ? 5'd0 : hop + 1'd1;
wire       coin_out = hop >= 5'd12;

wire [7:0] rom_q, ram_q, code_q, attr_q, wram_q;
reg  [7:0] in_q;
always @(posedge clk) case (ma[8:7])
	0: in_q <= in_p1;
	1: in_q <= has_hopper ? {in_p2[7:6], 1'b0, coin_out ^ ~in_dsw1[0], in_p2[3:0]} : in_p2;
	2: in_q <= in_dsw1;
	3: in_q <= in_dsw2;
endcase

always @(posedge clk) begin
	mdi <= ma[15:12] < 4'h7 ? rom_q :
	       sel_ram  ? ram_q  :
	       sel_code ? code_q :
	       sel_attr ? attr_q :
	       sel_wram ? wram_q :
	       sel_io   ? in_q   : 8'h00;
end

// 4000-6FFF belongs to the table: 4000 or 8000 in the memory
wire [15:0] rom_a = ma[15:14] == 2'd0 ? {2'd0, ma[13:0]} : table2 ? {2'd2, ma[13:0]} : {2'd1, ma[13:0]};
dpram #(16) main_rom
(
	.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr && !rom_addr[16] && rom_addr[15:14] != 2'd3), .a_dout(),
	.b_addr(rom_a), .b_dout(rom_q)
);

// The RAMs are cleared before the start, as MAME has them
reg  [11:0] clr = 0;
always @(posedge clk) if (!reset) clr <= 0; else clr <= clr + 1'd1;
wire [11:0] ram_a  = reset ? clr : ma[11:0];
wire  [7:0] ram_d  = reset ? 8'h00 : mdo;

dpram #(12) ram     (.clk(clk), .a_addr(ram_a),       .a_din(ram_d), .a_we(reset | (mwr & sel_ram)),  .a_dout(ram_q),  .b_addr(12'd0), .b_dout());
dpram #(9)  wram    (.clk(clk), .a_addr(ram_a[8:0]),  .a_din(ram_d), .a_we(reset | (mwr & sel_wram)), .a_dout(wram_q), .b_addr(9'd0),  .b_dout());

wire [10:0] vram_a;
wire  [7:0] cq, aq;
dpram #(11) coderam (.clk(clk), .a_addr(ram_a[10:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_code)), .a_dout(code_q), .b_addr(vram_a), .b_dout(cq));
dpram #(11) attrram (.clk(clk), .a_addr(ram_a[10:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_attr)), .a_dout(attr_q), .b_addr(vram_a), .b_dout(aq));

// A000 hopper, A100 sound, A181 interrupt on, A182 character bank, A183 0 turns the picture,
// A184 A186 coin counters, A187 program of the table. A180 and A185 have no known use.
reg  [7:0] sound;
wire       w_io    = mwr & sel_io;
wire       w_sound = w_io & (ma[8:7] == 2'd2);
always @(posedge clk) begin
	if (w_io && ma[8:7] == 2'd0) hopper <= mdo[0];
	if (w_io && ma[8:7] == 2'd3) case (ma[2:0])
		1: nmi_on        <= mdo[0];
		2: tile_bank     <= |mdo;
		3: flip          <= ~mdo[0];
		4: coin_count[0] <= mdo[0];
		6: coin_count[1] <= mdo[0];
		7: table2        <= mdo[0];
		default: ;
	endcase
	if (!nmi_on) m_nmi <= 0;
`ifdef VERILATOR
	else if (nmi_now) m_nmi <= 1;
`else
	else if (picture_end) m_nmi <= 1;
`endif
	if (reset) begin nmi_on <= 0; tile_bank <= 0; flip <= 0; table2 <= 0; hopper <= 0; coin_count <= 0; m_nmi <= 0; end
end

`ifdef VERILATOR
wire mrd_now = ~m_mreq_n & ~m_rd_n;
// Simulation only: MAME decides an interrupt at the very end of an instruction
// differently from one instruction to the next, this gives it at MAME's cycle
reg  [5:0] mame_late = 0, nmi_wait = 0;
reg  [1:0] mame_tick = 2;            // same for a sound tick at the moment the interrupt is switched: 0 lost, 1 given, 2 not from MAME
reg  [1:0] tick_now = 2;
always @(posedge clk) tick_now <= mame_tick;
wire tempo_on = tick_now[1] ? nmi_on : tick_now[0];
always @(posedge clk) if (picture_end) nmi_wait <= mame_late; else if (cen_p && nmi_wait != 0) nmi_wait <= nmi_wait - 1'd1;
wire nmi_now = mame_late == 0 ? picture_end : cen_p && nmi_wait == 1;
`else
wire tempo_on = nmi_on;
`endif

// ---------------------------------------------------------------- sound processor

wire [15:0] sa;
wire  [7:0] sdo;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_wr_n, s_rd_n;

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(snd_clk), .CEN_p(k_p), .CEN_n(k_n),
	.WAIT_n(1'b1), .INT_n(c_sint), .NMI_n(c_snmi), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(c_sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// 2000 RAM, 3000 interrupt done, 4000 5000 first chip data and register, 6000 7000 second chip
wire swr_now = ~s_mreq_n & ~s_wr_n;
wire ard_now = ~s_mreq_n & ~s_rd_n & (sa[15:12] == 4'h4);
reg  swr_old = 0, ard_old = 0;
always @(posedge clk) {swr_old, ard_old} <= {swr_now, ard_now};
wire swr = swr_now & ~swr_old;
wire ayw = swr & (sa[15:14] == 2'b01);

wire [7:0] srom_q, sramq, ay1_q, ay2_q;
always @(posedge clk) begin
	case (sa[15:12])
		4'h0, 4'h1: sdi <= srom_q;
		4'h2:       sdi <= sramq;
		4'h4:       sdi <= ay1_q;
		4'h6:       sdi <= ay2_q;
		default:    sdi <= 8'h00;
	endcase
end

dpram #(13) sound_rom
(
	.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:13] == 4'b1000), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram #(10) sound_ram
(
	.clk(clk), .a_addr(reset ? clr[9:0] : sa[9:0]), .a_din(reset ? 8'h00 : sdo), .a_we(reset | (swr & (sa[15:10] == 6'b0010_00))), .a_dout(sramq),
	.b_addr(10'd0), .b_dout()
);

// The command waits at port A of the first chip, reading it ends the interrupt
reg port_sel = 0;
always @(posedge clk) begin
	if (ayw && sa[13:12] == 2'd1) port_sel <= sdo == 8'h0E;
	if (w_sound) begin sound <= mdo; s_int <= 1; end
	else if (ard_old & ~ard_now & port_sel) s_int <= 0;    // the read ends
	if (swr && sa[15:12] == 4'h3) s_nmi <= 0;
	else if (tempo && tempo_on) s_nmi <= 1;
	if (reset) begin sound <= 0; s_int <= 0; s_nmi <= 0; port_sel <= 0; end
end

// ---------------------------------------------------------------- sound chips

wire [9:0] snd1, snd2;
wire       ay1_rd = ard_now;
wire       ay2_rd = ~s_mreq_n & ~s_rd_n & (sa[15:12] == 4'h6);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay),
	.bdir(ayw & ~sa[13]), .bc1((ayw & ~sa[13] & sa[12]) | ay1_rd), .din(sdo), .sel(1'b1), .dout(ay1_q), .sound(snd1),
	.A(), .B(), .C(), .sample(), .IOA_in(sound), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay),
	.bdir(ayw & sa[13]), .bc1((ayw & sa[13] & sa[12]) | ay2_rd), .din(sdo), .sel(1'b1), .dout(ay2_q), .sound(snd2),
	.A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

wire [10:0] both = {1'b0, snd1} + {1'b0, snd2};
always @(posedge clk) audio <= {1'b0, both, 4'd0};

// ---------------------------------------------------------------- picture

wire [13:0] gfx_a;
wire  [7:0] gq;
wire  [5:0] pen;
dpram #(14) gfx (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:14] == 3'd3), .a_dout(), .b_addr(gfx_a), .b_dout(gq));

`ifdef NO_VIDEO                      // quick simulation without the picture
assign {vram_a, gfx_a, pen} = 0;
`else
superwng_video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .line_start(line_start),
	.flip(flip), .turn(turn), .tile_bank(tile_bank),
	.vram_a(vram_a), .code_q(cq), .attr_q(aq), .gfx_a(gfx_a), .gfx_q(gq), .pen(pen)
);
`endif

reg [7:0] prom[0:63], colour;
always @(posedge clk) begin
	if (rom_wr && rom_addr[16:6] == 11'h480) prom[rom_addr[5:0]] <= rom_data;
	colour <= prom[pen];
end

// Everything of the picture leaves the board with the same edge
always @(posedge clk) if (ce_pix) begin
	prom_q <= colour;
	{hblank, vblank, hsync, vsync} <= {hb, vb, hs, vs};
end

endmodule
