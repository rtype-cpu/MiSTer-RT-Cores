//============================================================================
//  Chuo Time Limit (1983) and Progress (1984)
//
//  Two Z80: the main one at 3.072 MHz runs the game, the second one at
//  2.5 MHz plays the sound on two AY-3-8910.
//
//  clk is 49.152 MHz: 8 times the dot clock and 16 times the main CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The game runs on every other picture, as in a video of a real board; this differs from MAME
// (its bug report 8046).
module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when div is 7 or in reset
	input             bus_clk,      // clk, but only when div is 4
	output      [2:0] div_o,
`endif
	input             reset,
	input             pause,
	input             mame_rate,    // simulation only, see video_timing.sv

	// 00000 main program (32 KB)  08000 sound program (8 KB)
	// 10000 pictures and colours, see video.sv
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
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

reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);
`ifdef VERILATOR
assign div_o = div;
wire cpu_step = 1;
`else
wire cpu_clk = clk, bus_clk = clk;
wire cpu_step = ce_pix;
`endif
// What the processors see changes when div is 4, they step when it is 7. The
// simulation leaves out the clocks in between, to be faster.

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .mame_rate(mame_rate), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// The processors step at the end of a dot. Main: every second dot. Sound:
// 5 MHz half clocks out of 6.144 MHz, 625 steps in 768 dots.
reg        run = 0, half = 0, s_half = 0, s_tick = 0;
reg  [9:0] frac = 0;
always @(posedge bus_clk) begin
	if (div == 3'd4) begin
		run    <= ~pause;
		half   <= ~half;
		s_tick <= 0;
		if (~pause) begin
			if (frac >= 10'd143) begin frac <= frac - 10'd143; s_tick <= 1; s_half <= ~s_half; end
			else                       frac <= frac + 10'd625;
		end
	end
end
wire m_cen_p = cpu_step & run &  half;
wire m_cen_n = cpu_step & run & ~half;
wire s_cen_p = cpu_step & run & s_tick &  s_half;
wire s_cen_n = cpu_step & run & s_tick & ~s_half;

// 1.536 MHz
reg [4:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= ay_cnt + 1'd1;

wire       vbl_start = ce_pix && (h == 9'd383) && (v == 9'd223);

// ---------------------------------------------------------------- reset and watchdog

reg       nmi = 0, irq = 0, nmi_n = 1, irq_n = 1;
reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
reg [7:0] dog = 0;                  // about 3 seconds without a read of port 0
wire      dog_reset = (dog == 8'd180);
always @(posedge clk) begin
	if (reset | dog_reset) rst_cnt <= 0;
	else if (ce_pix && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
end
always @(posedge bus_clk) if (div == 3'd4) begin
	rst_n <= &rst_cnt;
	nmi_n <= ~nmi;
	irq_n <= ~irq;
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(m_cen_p), .CEN_n(m_cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(s_cen_p), .CEN_n(s_cen_n),
	.WAIT_n(1'b1), .INT_n(irq_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire mwr_now = ~m_mreq_n & ~m_wr_n;
wire swr_now = ~s_mreq_n & ~s_wr_n;
wire sio_now = ~s_iorq_n & ~s_wr_n & s_m1_n;
reg  mwr_old = 0, swr_old = 0, sio_old = 0;
always @(posedge clk) {mwr_old, swr_old, sio_old} <= {mwr_now, swr_now, sio_now};
wire mwr = mwr_now & ~mwr_old;
wire swr = swr_now & ~swr_old;
wire sio = sio_now & ~sio_old;

// ---------------------------------------------------------------- main CPU map

wire sel_ram  = (ma[15:11] == 5'b10000);            // 8000
wire sel_fg   = (ma[15:11] == 5'b10001);            // 8800
wire sel_bg   = (ma[15:11] == 5'b10010);            // 9000
wire sel_obj  = (ma[15:11] == 5'b10011);            // 9800
wire sel_joy  = (ma[15:11] == 5'b10100);            // A000
wire sel_sys  = (ma[15:11] == 5'b10101);            // A800
wire sel_dsw  = (ma[15:11] == 5'b10110);            // B000, write: 74LS259
wire sel_snd  = (ma[15:11] == 5'b10111);            // B800
wire sel_scr  = (ma[15:11] == 5'b11001);            // C800

reg  [7:0] latch;                                   // 0 NMI on, 2 coin lockout, 6 and 7 flip
reg  [8:0] scroll_x;
reg  [7:0] scroll_y;
reg  [7:0] sound_code;
reg        every_other;
always @(posedge clk) begin
	if (mwr && sel_dsw) latch[ma[2:0]] <= mdo[0];
	if (mwr && sel_scr) case (ma[2:0])
		3'd0: scroll_x[7:0] <= mdo;
		3'd1: scroll_x[8]   <= mdo[0];
		3'd2: scroll_y      <= mdo;
		default: ;
	endcase

	if (sio && sa[7:0] == 8'h00) sound_code <= 0;
	if (mwr && sel_snd)          sound_code <= mdo;

	// The game runs on every other picture: this gives the speed of a video of
	// a real board (MAME bug 8046).
	if (vbl_start) begin
		every_other <= ~every_other;
		nmi <= ~every_other & latch[0];
		irq <= 1;
		if (!pause) dog <= dog + 1'd1;
	end
	if (!s_iorq_n && !s_m1_n) irq <= 0;
	if (!m_iorq_n && !m_rd_n && ma[7:0] == 8'h00) dog <= 0;

	if (!rst_n) begin
		latch <= 0; scroll_x <= 0; scroll_y <= 0; sound_code <= 0;
		nmi <= 0; irq <= 0; every_other <= 0; dog <= 0;
	end
end

wire  [7:0] mrom_q, srom_q, ram_q, sram_q, fg_cq, bg_cq, obj_cq;
wire  [9:0] fg_a;
wire [10:0] bg_a;
wire  [7:0] obj_a, fg_q, bg_q, obj_q;

dpram #(15) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:15] == 2'd0)), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(mrom_q)
);
dpram #(13) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:13] == 4'd4)), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram #(11) main_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_ram), .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(10) fg_ram   (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_fg),  .a_dout(fg_cq),  .b_addr(fg_a),  .b_dout(fg_q));
dpram #(11) bg_ram   (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_bg),  .a_dout(bg_cq),  .b_addr(bg_a),  .b_dout(bg_q));
dpram #(8)  obj_ram  (.clk(clk), .a_addr(ma[7:0]),  .a_din(mdo), .a_we(mwr & sel_obj), .a_dout(obj_cq), .b_addr(obj_a), .b_dout(obj_q));
dpram #(10) sound_ram(.clk(clk), .a_addr(sa[9:0]),  .a_din(sdo), .a_we(swr & (sa[15:11] == 5'b00111)), .a_dout(sram_q), .b_addr(10'd0), .b_dout());

wire [7:0] ay1_q, ay2_q;
// With latch bit 2 low the lockout coil turns coins away, so the coin switch
// (active low) stays open. The service switch isn't affected.
always @(posedge bus_clk) if (div == 3'd4) begin
	mdi <= !m_iorq_n ? 8'h00 : !ma[15] ? mrom_q : sel_ram ? ram_q : sel_fg ? fg_cq : sel_bg ? bg_cq : sel_obj ? obj_cq :
	       sel_joy ? in_joy : sel_sys ? {in_system[7:1], in_system[0] | ~latch[2]} : sel_dsw ? dsw : 8'h00;
	sdi <= !s_iorq_n ? (!s_m1_n ? 8'hFF : (sa[7:1] == 7'h46) ? ay1_q : (sa[7:1] == 7'h47) ? ay2_q : 8'h00) :
	       (sa[15:13] == 3'd0) ? srom_q : (sa[15:11] == 5'b00111) ? sram_q : 8'h00;
end

// ---------------------------------------------------------------- picture
// The board turns the picture for player 2 of a table cabinet with two bits of
// the latch, which the programs always write together.

wire [23:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip((latch[6] & latch[7]) ^ osd_flip),
	.h(h), .v(v), .scroll_x(scroll_x), .scroll_y(scroll_y),
	.rom_wr(rom_wr & rom_addr[16]), .rom_addr(rom_addr[15:0]), .rom_data(rom_data),
	.fg_a(fg_a), .fg_q(fg_q), .bg_a(bg_a), .bg_q(bg_q), .obj_a(obj_a), .obj_q(obj_q),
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
// 8C/8D first AY-3-8910, 8E/8F second one: even is the register number, odd
// the data. The sound code of the game is on port A of the second one.

wire       ay_wr = sio & (sa[7:2] == 6'b100011);
wire [9:0] ay1_sound, ay2_sound;
jt49_bus #(.COMP(3'd5)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & ~sa[1]), .bc1(ay_wr ? ~sa[0] : 1'b1), .din(sdo),
	.sel(1'b1), .dout(ay1_q), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd5)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & sa[1]), .bc1(ay_wr ? ~sa[0] : 1'b1), .din(sdo),
	.sel(1'b1), .dout(ay2_q), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(sound_code), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors: a 7 Hz high pass centres the
// level. COMP 5 is the measured volume curve of the AY-3-8910.
wire signed [16:0] raw = $signed({2'b00, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = pause ? 16'd0 : ac[15:0];

endmodule
