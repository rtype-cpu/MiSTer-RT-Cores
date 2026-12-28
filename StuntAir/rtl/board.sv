//============================================================================
//  Nuova Videotron Stunt Air (1983)
//
//  Two Z80 at 3.072 MHz: the first one runs the game, the second one plays the
//  sound on two AY-3-8910.
//
//  clk is 49.152 MHz: 8 times the dot clock and 16 times the CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when div is 7 or in reset
	input             bus_clk,      // clk, but only when div is 4
	input             mame_t,       // MAME's picture timing
	output      [2:0] div_o,
`endif
	input             reset,
	input             pause,

	// 00000 main program (40 KB)  0A000 sound program (8 KB)
	// 0C000 pictures and colours, see video.sv
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dswa,
	input       [7:0] dswb,
	input       [7:0] in2,
	input       [7:0] in3,
	input             flip,         // added, the board has none

	// the battery RAM, for loading and saving
	input      [10:0] nv_addr,
	input       [7:0] nv_din,
	input             nv_we,
	output      [7:0] nv_dout,
	output reg        nv_changed,   // the high score table was changed
	input             nv_saved,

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

wire [8:0] h, v, h_last, v_last;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
`ifdef VERILATOR
	.mame_t(mame_t),
`endif
	.h(h), .v(v), .h_last(h_last), .v_last(v_last), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Both processors step at the end of every second dot. A pause starts and ends at the
// same dot of the picture and so takes whole pictures: the game does not notice it.
reg  run = 1, half = 0;
always @(posedge bus_clk) if (div == 3'd4) begin
	if (!rst_n) run <= 1;
	else if (h == 9'd100 && v == 9'd100) run <= ~pause;
	half <= ~half;
end
wire cen_p = cpu_step & run &  half;
wire cen_n = cpu_step & run & ~half;

// 1.536 MHz
reg [4:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= ay_cnt + 1'd1;

// The sound program counts time with an interrupt. What makes it on the board is
// not known. MAME's 420 Hz comes from a recording of a board: 7 of 102400 dots.
reg [16:0] tick_cnt = 0;
wire       tick = ce_pix & run & (tick_cnt >= 17'd102393);

`ifdef VERILATOR
// Against MAME the interrupt comes 3 CPU clocks earlier. MAME takes it at the end of the
// instruction that is running, the T80 needs it 3 clocks before that end. Without this
// the program waits in its loop a little longer now and then, and as it takes its random
// numbers from the refresh counter, the enemies would do something else.
wire       vb_start = ce_pix && (h == h_last - (mame_t ? 9'd6 : 9'd0)) && (v == 9'd223);
`else
wire       vb_start = ce_pix && (h == h_last) && (v == 9'd223);
`endif

// ---------------------------------------------------------------- reset and watchdog

reg  [5:0] rst_cnt = 0;
reg        rst_n = 0;
reg        nmi = 0, irq = 0, snd_nmi = 0, nmi_n = 1, irq_n = 1, snd_nmi_n = 1;
reg  [7:0] dog = 0;                   // about 3 seconds without a read of F003
wire       dog_reset = (dog == 8'd180);
always @(posedge clk) begin
	if (reset | dog_reset) rst_cnt <= 0;
	else if (ce_pix && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
end
always @(posedge bus_clk) if (div == 3'd4) begin
	rst_n     <= &rst_cnt;
	nmi_n     <= ~nmi;
	irq_n     <= ~irq;
	snd_nmi_n <= ~snd_nmi;
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(irq_n), .NMI_n(snd_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire mwr_now = ~m_mreq_n & ~m_wr_n;
wire mrd_now = ~m_mreq_n & ~m_rd_n;
wire swr_now = ~s_mreq_n & ~s_wr_n;
wire srd_now = ~s_mreq_n & ~s_rd_n;
reg  mwr_old = 0, mrd_old = 0, swr_old = 0, srd_old = 0;
always @(posedge clk) {mwr_old, mrd_old, swr_old, srd_old} <= {mwr_now, mrd_now, swr_now, srd_now};
wire mwr = mwr_now & ~mwr_old;
wire mrd = mrd_now & ~mrd_old;
wire swr = swr_now & ~swr_old;
wire srd = srd_now & ~srd_old;

wire swo_now = ~s_iorq_n & ~s_wr_n;
wire sri     = ~s_iorq_n & ~s_rd_n;
reg  swo_old = 0;
always @(posedge clk) swo_old <= swo_now;
wire swo = swo_now & ~swo_old;

// ---------------------------------------------------------------- main CPU map

wire [7:0] sel = {8{&ma[15:14]}} & (8'd1 << ma[13:11]);
wire sel_wrk = sel[0];                              // C000, battery RAM
wire sel_at  = sel[1];                              // C800
wire sel_bg  = sel[2];                              // D000
wire sel_obj = sel[3];                              // D800
wire sel_e0  = sel[4];                              // E000, a read: switches B, a write: coin counters
wire sel_e8  = sel[5];                              // E800, a read: switches A, a write: scroll
wire sel_f0  = sel[6];                              // F000, a read: controls, watchdog, a write: latch
wire sel_fg  = sel[7] & ~ma[10];                    // F800
wire sel_snd = sel[7] &  ma[10];                    // FC00, a write: sound command

reg  [7:0] latch;                                   // 1 NMI on, 3 and 5 sprite pictures, others not known
reg  [7:0] scroll;
reg  [7:0] command;
always @(posedge clk) begin
	if (mwr && sel_f0)  latch[ma[2:0]] <= mdo[0];
	if (mwr && sel_e8)  scroll  <= mdo;
	if (mwr && sel_snd) begin command <= mdo; snd_nmi <= ~mdo[7]; end
	if (mrd && sel_f0 && ma[1:0] == 2'd3) dog <= 0;

	if (vb_start) begin
		if (latch[1] & run) nmi <= 1;
		if (run) dog <= dog + 1'd1;
	end
	if (!latch[1]) nmi <= 0;

	if (ce_pix & run) tick_cnt <= tick ? tick_cnt - 17'd102393 : tick_cnt + 17'd7;
	if (tick) irq <= 1;
	else if (!s_m1_n && !s_iorq_n) irq <= 0;

	if (!rst_n) begin
		latch <= 0; scroll <= 0; command <= 0; nmi <= 0; irq <= 0; snd_nmi <= 0; dog <= 0; tick_cnt <= 0;
	end
end

wire  [7:0] mrom_q, mrom2_q, srom_q, wrk_q, at_cq, bg_cq, obj_cq, fg_cq, sram_q;
wire  [9:0] bg_a, fg_a;
wire [10:0] obj_a;
wire  [7:0] at_q, bg_q, obj_q, fg_q;

dpram #(15) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:15] == 2'd0)), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(mrom_q)
);
dpram #(13) main_rom2
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:13] == 4'd4)), .a_dout(),
	.b_addr(ma[12:0]), .b_dout(mrom2_q)
);
dpram #(13) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:13] == 4'd5)), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram2 #(11) work_ram
(
	.clk(clk),
	.a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_wrk), .a_dout(wrk_q),
	.b_addr(nv_addr), .b_din(nv_din), .b_we(nv_we), .b_dout(nv_dout)
);
dpram #(10) at_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_at),  .a_dout(at_cq),  .b_addr(bg_a),  .b_dout(at_q));
dpram #(10) bg_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_bg),  .a_dout(bg_cq),  .b_addr(bg_a),  .b_dout(bg_q));
dpram #(10) fg_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_fg),  .a_dout(fg_cq),  .b_addr(fg_a),  .b_dout(fg_q));
dpram #(11) obj_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_obj), .a_dout(obj_cq), .b_addr(obj_a), .b_dout(obj_q));
dpram #(10) snd_ram (.clk(clk), .a_addr(sa[9:0]),  .a_din(sdo), .a_we(swr & (sa[15:13] == 3'b010)), .a_dout(), .b_addr(sa[9:0]), .b_dout(sram_q));

// The high score table is C13D to C178. wrk_q still has the old value in the
// clock of the write.
always @(posedge clk) begin
	if (nv_saved) nv_changed <= 0;
	if (mwr && sel_wrk && ma[10:0] >= 11'h13D && ma[10:0] <= 11'h178 && wrk_q != mdo) nv_changed <= 1;
	if (!rst_n) nv_changed <= 0;
end

wire [7:0] f0_q = (ma[1:0] == 2'd0) ? in2 : (ma[1:0] == 2'd2) ? in3 : 8'h00;
wire [7:0] ay_q;
always @(posedge bus_clk) if (div == 3'd4) begin
	mdi <= !m_iorq_n ? 8'h00 : !ma[15] ? mrom_q : (ma[14:13] == 2'd0) ? mrom2_q : sel_wrk ? wrk_q : sel_at ? at_cq :
	       sel_bg ? bg_cq : sel_obj ? obj_cq : sel_e0 ? dswb : sel_e8 ? dswa : sel_f0 ? f0_q : sel_fg ? fg_cq : 8'h00;
	sdi <= !s_iorq_n ? (!s_m1_n ? 8'hFF : (sa[7:1] == 7'h06) ? ay_q : 8'h00) :
	       (sa[15:13] == 3'd0) ? srom_q : (sa[15:13] == 3'b010) ? sram_q : 8'h00;
end

// ---------------------------------------------------------------- picture

wire [23:0] colour;
wire [16:0] rom_vid = rom_addr - 17'h0C000;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip(flip), .scroll(scroll), .bank_obj({latch[5], latch[3]}),
	.h(h), .v(v), .h_last(h_last), .v_last(v_last),
	.rom_wr(rom_wr & ~rom_vid[16]), .rom_addr(rom_vid[15:0]), .rom_data(rom_data),
	.fg_a(fg_a), .fg_q(fg_q), .bg_a(bg_a), .bg_q(bg_q), .at_q(at_q), .obj_a(obj_a), .obj_q(obj_q),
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
// Ports: 0C register number and 0D data of the first AY-3-8910 (a read of 0C gives
// data), 03 register number and 07 data of the second one. Port A of the first one is the sound command. The
// program also writes to its port B, which goes to parts that nobody has drawn yet.

reg        ay_num = 0, ay1_wr = 0, ay2_wr = 0, ay_num_now = 0, ay1_now = 0, ay2_now = 0;
always @(posedge clk) begin
	ay1_now    <= swo & (sa[7:1] == 7'h06);
	ay2_now    <= swo & (sa[7:0] == 8'h03 || sa[7:0] == 8'h07);
	ay_num_now <= (sa[7:0] == 8'h0C) | (sa[7:0] == 8'h03);
	ay1_wr <= ay1_now; ay2_wr <= ay2_now; ay_num <= ay_num_now;
end
wire       ay1_rd = sri & (sa[7:1] == 7'h06);
wire [9:0] ay1_sound, ay2_sound;
wire [7:0] ay1_b;
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay1_wr), .bc1(ay1_wr ? ay_num : ay1_rd), .din(sdo),
	.sel(1'b1), .dout(ay_q), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(command), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(ay1_b), .IOB_oe()
);
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay2_wr), .bc1(ay2_wr ? ay_num : 1'b0), .din(sdo),
	.sel(1'b1), .dout(), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors: a 7 Hz high pass centres the
// level. COMP 5 is the measured volume curve of the AY-3-8910.
wire signed [16:0] raw = $signed({2'b00, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (ay_cen) level <= level + ac;

// Twice that is as loud as MAME. All channels at once at full level would be too much.
wire               over = (ac[16:14] != {3{ac[16]}});
assign audio = !run ? 16'd0 : over ? {ac[16], {15{~ac[16]}}} : {ac[14:0], 1'b0};

endmodule
