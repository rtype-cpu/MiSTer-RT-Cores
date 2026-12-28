//============================================================================
//  Jaleco Parallel Turn (1984), boards PT-8418 and PT-8419
//
//  Two Z80 at 4 MHz: one runs the game, the other plays the sound on two
//  AY-3-8910 at 2 MHz.
//
//  clk is 48 MHz: 8 times the dot clock and 12 times the CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when cdiv is 5 or in reset
	input             bus_clk,      // clk, but only when cdiv is 2
	output      [2:0] cdiv_o,
`endif
	input             reset,
	input             pause,
	input             mame_rate,    // simulation only, see video_timing.sv

	// 00000 main program (32 KB)  08000 sound program (4 KB)
	// 09000 pictures and colours, see video.sv
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in_joy,
	input       [7:0] in_system,

	input             osd_flip,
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

// ---------------------------------------------------------------- clocks

reg [2:0] div = 0, cdiv = 0;
always @(posedge clk) begin
	div  <= div + 1'd1;
	cdiv <= (cdiv == 3'd5) ? 3'd0 : cdiv + 1'd1;
end
assign ce_pix = (div == 3'd7);
`ifdef VERILATOR
assign cdiv_o = cdiv;
wire cpu_step = 1;
`else
wire cpu_clk = clk, bus_clk = clk;
wire cpu_step = (cdiv == 3'd5);
`endif
// What the processors see changes when cdiv is 2, they step half a clock when
// it is 5. The simulation leaves out the clocks in between, to be faster.

wire [8:0] h, v, v_last;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .mame_rate(mame_rate), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .v_last(v_last), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

reg run = 0, half = 0;
always @(posedge bus_clk) if (cdiv == 3'd2) begin
	run  <= ~pause;
	half <= ~half;
end
wire cen_p = cpu_step & run &  half;
wire cen_n = cpu_step & run & ~half;

// 2 MHz
reg [4:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= (ay_cnt == 5'd23) ? 5'd0 : ay_cnt + 1'd1;

wire vbl_start = ce_pix && (h == 9'd383) && (v == 9'd223);

// Three interrupts per picture for the sound program, 88 lines apart
reg  [15:0] s_cnt = 0;
wire [15:0] s_period = mame_rate ? 16'd33333 : 16'd33792;
wire        s_tick = ce_pix && (s_cnt == 0);
always @(posedge clk) if (ce_pix) s_cnt <= vbl_start ? 16'd0 : (s_cnt == s_period - 1'd1) ? 16'd0 : s_cnt + 1'd1;

// ---------------------------------------------------------------- reset

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
reg       m_nmi = 0, s_nmi = 0, m_nmi_n = 1, s_nmi_n = 1;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (ce_pix && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
end
always @(posedge bus_clk) if (cdiv == 3'd2) begin
	rst_n   <= &rst_cnt;
	m_nmi_n <= ~m_nmi;
	s_nmi_n <= ~s_nmi;
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_mreq_n, m_iorq_n, m_wr_n, m_rd_n;
wire        s_mreq_n, s_iorq_n, s_wr_n, s_rd_n;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(m_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(s_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire mwr_now = ~m_mreq_n & ~m_wr_n;
wire swr_now = ~s_mreq_n & ~s_wr_n;
reg  mwr_old = 0, swr_old = 0;
always @(posedge clk) {mwr_old, swr_old} <= {mwr_now, swr_now};
wire mwr = mwr_now & ~mwr_old;
wire swr = swr_now & ~swr_old;

// ---------------------------------------------------------------- main CPU map

wire sel_ram  = (ma[15:11] == 5'b11000);            // C000
wire sel_prot = (ma[15:11] == 5'b11001);            // C800 custom chip
wire sel_fg   = (ma[15:10] == 6'b111000);           // E000
wire sel_fpal = (ma[15:10] == 6'b111001);           // E400
wire sel_snd  = (ma[15:10] == 6'b111010);           // E800
wire sel_obj  = (ma[15:10] == 6'b111100);           // F000
wire sel_bpal = (ma[15:10] == 6'b111101);           // F400
wire sel_io   = (ma[15:10] == 6'b111110);           // F800
wire sel_lat  = (ma[15:10] == 6'b111111);           // FC00

// 0 flip, 1 NMI on, 2 and 3 coin counters, 4 background bank, 5 foreground bank,
// 6 changes often in the game, purpose not known
reg  [7:0] latch;
reg  [4:0] fg_pal;
reg  [7:0] bg_pal;                                  // picture and colour of the background
reg  [7:0] bg_color, scroll;
reg  [7:0] sound_code;
reg        s_on;
always @(posedge clk) begin
	if (mwr && sel_lat)  latch[ma[2:0]] <= mdo[0];
	if (mwr && sel_fpal) fg_pal     <= mdo[4:0];
	if (mwr && sel_bpal) bg_pal     <= mdo;
	if (mwr && sel_snd)  sound_code <= mdo;
	if (mwr && sel_io && ma[2:0] == 3'd1) bg_color <= mdo;
	if (mwr && sel_io && ma[2:0] == 3'd3) scroll   <= mdo;
	if (swr && sa[15:12] == 4'h3) s_on <= sdo[0];

	if (vbl_start && latch[1]) m_nmi <= 1;
	if (!latch[1])             m_nmi <= 0;
	if (s_tick && s_on)        s_nmi <= 1;
	if (!s_on)                 s_nmi <= 0;

	if (!rst_n) begin
		latch <= 0; fg_pal <= 0; bg_pal <= 0; bg_color <= 0; scroll <= 0; sound_code <= 0;
		s_on <= 0; m_nmi <= 0; s_nmi <= 0;
	end
end

// The custom chip gives the program jump distances. Only the answers it needs
// are known, from the program itself (MAME).
reg [7:0] prot;
always @(*) case (ma[10:0])
	11'h273: prot = 8'hBE;
	11'h274: prot = 8'h66;
	default: prot = 8'h00;
endcase

wire  [7:0] mrom_q, srom_q, ram_q, sram_q, slat_q, fg_cq, obj_cq;
wire  [9:0] fg_a;
wire  [7:0] obj_a, fg_q, obj_q;

dpram #(15) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:15] == 2'd0)), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(mrom_q)
);
dpram #(12) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:12] == 5'h08)), .a_dout(),
	.b_addr(sa[11:0]), .b_dout(srom_q)
);
dpram #(11) main_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_ram), .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(10) fg_ram   (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_fg),  .a_dout(fg_cq),  .b_addr(fg_a),  .b_dout(fg_q));
dpram #(8)  obj_ram  (.clk(clk), .a_addr(ma[7:0]),  .a_din(mdo), .a_we(mwr & sel_obj), .a_dout(obj_cq), .b_addr(obj_a), .b_dout(obj_q));
dpram #(10) sound_ram(.clk(clk), .a_addr(sa[9:0]),  .a_din(sdo), .a_we(swr & (sa[15:12] == 4'h2)), .a_dout(sram_q), .b_addr(10'd0), .b_dout());

reg [7:0] s_byte;                                   // 4000
always @(posedge clk) if (swr && sa[15:12] == 4'h4) s_byte <= sdo;

reg [7:0] io_q;
always @(*) case (ma[2:0])
	3'd0, 3'd1: io_q = in_joy;
	3'd2:       io_q = in_system;
	3'd4:       io_q = dsw2;
	3'd5:       io_q = dsw1;
	default:    io_q = 8'h00;
endcase

always @(posedge bus_clk) if (cdiv == 3'd2) begin
	mdi <= !m_iorq_n ? 8'h00 : !ma[15] ? mrom_q : sel_ram ? ram_q : sel_prot ? prot : sel_fg ? fg_cq :
	       sel_obj ? obj_cq : sel_io ? io_q : 8'h00;
	sdi <= !s_iorq_n ? 8'h00 : (sa[15:12] == 4'h0) ? srom_q : (sa[15:12] == 4'h2) ? sram_q :
	       (sa[15:12] == 4'h3) ? sound_code : (sa[15:12] == 4'h4) ? s_byte : 8'h00;
end

// ---------------------------------------------------------------- picture

wire [23:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip(latch[0] ^ osd_flip),
	.h(h), .v(v), .v_last(v_last), .scroll(scroll), .page(bg_pal[7:5]), .bg_pal(bg_pal[4:0]), .fg_pal(fg_pal),
	.bg_color(bg_color), .bg_bank(latch[4]), .fg_bank(latch[5]),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.fg_a(fg_a), .fg_q(fg_q), .obj_a(obj_a), .obj_q(obj_q),
	.rgb(colour)
);

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : colour;
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound
// 5000 and 6000 the AY-3-8910: even is the register number, odd the data

wire       ay_wr = swr & ((sa[15:12] == 4'h5) | (sa[15:12] == 4'h6));
wire       ay_c  = (sa[15:12] == 4'h6);
wire [9:0] ay1_sound, ay2_sound;
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & ~ay_c), .bc1(ay_wr ? ~sa[0] : 1'b1), .din(sdo),
	.sel(1'b1), .dout(), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & ay_c), .bc1(ay_wr ? ~sa[0] : 1'b1), .din(sdo),
	.sel(1'b1), .dout(), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors: a 10 Hz high pass centres the
// level. COMP 7 has the AY-3-8910's own volume levels, for 1 kOhm loads as in MAME
// (the board's resistors aren't known). A tone with period 0 plays like period 1.
wire signed [16:0] raw = $signed({2'b00, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = pause ? 16'd0 : ac[15:0];

endmodule
