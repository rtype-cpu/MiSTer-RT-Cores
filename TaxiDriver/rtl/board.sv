//============================================================================
//  Graphic Techno Taxi Driver (1984)
//
//  Three Z80 at 4 MHz: the main one draws and runs the game, the second one
//  reads the controls and switches and keeps the credits, the third one plays
//  the sound on two AY-3-8910. They talk through two 8255. Three more 8255
//  hold the places of the objects.
//
//  clk is 40 MHz: 8 times the dot clock and 10 times the processor clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when step is 4 or in reset
	output      [2:0] step_o,
	input       [7:0] mame_sync,    // simulation only, see below, 0 is off
`endif
	input             reset,
	input             pause,
	input             mame_rate,    // simulation only, see video_timing.sv
	input             mame_look,    // simulation only: draws what MAME 0.276 draws, with its mistakes

	// 00000 main program (32 KB)  08000 second program (16 KB)
	// 0C000 sound program (8 KB)  0E000 pictures and colours, see video.sv
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw0,
	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in_p1,        // active high
	input       [7:0] in_p2,
	input             service,      // active high

	input             osd_flip,
	input       [7:0] irq_late,     // simulation only: interrupts this many clocks later
	input             hang_fix,     // added, see the sound part
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input       [1:0] shorter,      // added, see short_picture.sv

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [2:0] div = 0, step = 0;
always @(posedge clk) begin
	div  <= div + 1'd1;
	step <= (step == 3'd4) ? 3'd0 : step + 1'd1;
end
wire ce_dot = (div == 3'd7);
`ifdef VERILATOR
assign step_o = step;
wire cpu_step = 1;
`else
wire cpu_clk = clk;
wire cpu_step = (step == 3'd4);
`endif
// The processors go on when step is 4, and what they see changes only then: it
// is one half step late, they need it four half steps after the address. The
// simulation leaves out the clocks in between, to be faster.

wire [8:0] h, v;
wire       hb, vb, hs, vs, vbl_start, h_mid, take;
video_timing timing
(
	.clk(clk), .ce_pix(ce_dot), .mame_rate(mame_rate), .h_adj(h_adj), .v_adj(v_adj), .h_mid(h_mid), .take(take),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .vbl_start(vbl_start), .hsync(hs), .vsync(vs)
);

// The pause starts and ends where the interrupts come, so that it doesn't
// change what the game does.
reg hold = 0, run = 0, half = 0;
always @(posedge clk) begin
	if (vbl_start) hold <= pause;
	if (reset)     hold <= 0;
end
always @(posedge cpu_clk) if (cpu_step) begin
	run <= ~hold;
	if (~hold) half <= ~half;
end
wire cen_p = cpu_step & run &  half;
wire cen_n = cpu_step & run & ~half;

// 1.25 MHz
reg [4:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= ay_cnt + 1'd1;

// ---------------------------------------------------------------- reset, interrupts
// All three processors are interrupted when the picture is finished.

reg  [3:0] rst_cnt = 0;
reg        rst_n = 0;
reg  [2:0] irq = 0, irq_n = 3'b111;
reg        answering = 0;
wire [2:0] ack;
reg  [7:0] late = 0;
wire       irq_now = irq_late ? (late == 1) : vbl_start;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (ce_dot && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;

	late <= vbl_start ? irq_late : late - |late;
	irq <= (irq | {3{irq_now & ~pause}}) & ~ack;
	if (!rst_n) irq <= 0;
end
always @(posedge cpu_clk) if (cpu_step) begin
	rst_n <= &rst_cnt;
	irq_n <= ~{irq[2] & ~(hang_fix & answering), irq[1:0]};
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, ba, sa;
wire  [7:0] mdo, bdo, sdo;
reg   [7:0] mdi, bdi, sdi;
wire  [2:0] m1_n, mreq_n, iorq_n, rd_n, wr_n;       // 0 main, 1 second, 2 sound

wire [47:0] cpu_a;
wire [23:0] cpu_do;
wire [23:0] cpu_di = {sdi, bdi, mdi};
assign {sa, ba, ma}    = cpu_a;
assign {sdo, bdo, mdo} = cpu_do;
assign ack = ~iorq_n & ~m1_n;

genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : cpus
	T80pa cpu
	(
		.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
		.WAIT_n(1'b1), .INT_n(irq_n[i]), .NMI_n(1'b1), .BUSRQ_n(1'b1),
		.M1_n(m1_n[i]), .MREQ_n(mreq_n[i]), .IORQ_n(iorq_n[i]), .RD_n(rd_n[i]), .WR_n(wr_n[i]),
		.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
		.A(cpu_a[16*i +: 16]), .DI(cpu_di[8*i +: 8]), .DO(cpu_do[8*i +: 8]),
		.REG(), .DIRSet(1'b0), .DIR(212'd0),
		.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
	);
end endgenerate

// one clock long
wire [2:0] wr_now = ~mreq_n & ~wr_n;
wire       io_now = ~iorq_n[2] & ~wr_n[2] & m1_n[2];
reg  [2:0] wr_old = 0;
reg        io_old = 0;
always @(posedge clk) {wr_old, io_old} <= {wr_now, io_now};
wire mwr = wr_now[0] & ~wr_old[0];
wire bwr = wr_now[1] & ~wr_old[1];
wire swr = wr_now[2] & ~wr_old[2];
wire sio = io_now & ~io_old;

// ---------------------------------------------------------------- main map

wire sel_tr = (ma[15:14] == 2'b10);                 // 8000-BFFF
wire sel_rd = (ma[15:11] == 5'b11000);              // C000
wire sel_o1 = (ma[15:11] == 5'b11001);              // C800
wire sel_o2 = (ma[15:11] == 5'b11010);              // D000
wire sel_o3 = (ma[15:11] == 5'b11011);              // D800
wire sel_l1 = (ma[15:10] == 6'b111000);             // E000
wire sel_l3 = (ma[15:10] == 6'b111001);             // E400
wire sel_at = (ma[15:10] == 6'b111010);             // E800
wire sel_tx = (ma[15:10] == 6'b111011);             // EC00
wire sel_l4 = (ma[15:10] == 6'b111100);             // F000
wire sel_wk = (ma[15:11] == 5'b11111);              // F800
// The 8255 are decoded every 80. That A2-A6 aren't decoded is a guess, MAME
// leaves the rest open. The program writes F584 instead of F582 at 0F95.
wire sel_pp = (ma[15:9] == 7'b1111010) & (~mame_look | (ma[6:2] == 0));     // F400-F5FF
wire sel_sc = (ma[15:3] == 13'b1111011110000);      // F780-F787

wire [7:0] mrom_q, tr_cq, tr_acq, rd_cq, o3_cq, l1_cq, l3_cq, at_cq, tx_cq, l4_cq, wk_q;
wire [7:0] tr_q, tr_atq, rd_q, l1_q, l3_q, l3_atq, tx_q, l4_q;
wire [23:0] ob_q;
wire [12:0] tr_a;
wire [10:0] rd_a;
wire [32:0] ob_a;
wire [9:0] l1_a, l3_a, tx_a, l4_a;

dpram #(15) main_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:15] == 2'd0)), .a_dout(), .b_addr(ma[14:0]), .b_dout(mrom_q));
dpram #(13) tr_ram (.clk(clk), .a_addr({ma[13], ma[11:0]}), .a_din(mdo), .a_we(mwr & sel_tr & ~ma[12]), .a_dout(tr_cq),  .b_addr(tr_a), .b_dout(tr_q));
dpram #(13) ta_ram (.clk(clk), .a_addr({ma[13], ma[11:0]}), .a_din(mdo), .a_we(mwr & sel_tr &  ma[12]), .a_dout(tr_acq), .b_addr(tr_a), .b_dout(tr_atq));
dpram #(11) rd_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_rd), .a_dout(rd_cq), .b_addr(rd_a), .b_dout(rd_q));
dpram #(11) o1_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_o1), .a_dout(), .b_addr(ob_a[10: 0]), .b_dout(ob_q[ 7: 0]));
dpram #(11) o2_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_o2), .a_dout(), .b_addr(ob_a[21:11]), .b_dout(ob_q[15: 8]));
dpram #(11) o3_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_o3), .a_dout(o3_cq), .b_addr(ob_a[32:22]), .b_dout(ob_q[23:16]));
dpram #(10) l1_ram (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_l1), .a_dout(l1_cq), .b_addr(l1_a), .b_dout(l1_q));
dpram #(10) l3_ram (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_l3), .a_dout(l3_cq), .b_addr(l3_a), .b_dout(l3_q));
dpram #(10) at_ram (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_at), .a_dout(at_cq), .b_addr(l3_a), .b_dout(l3_atq));
dpram #(10) tx_ram (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_tx), .a_dout(tx_cq), .b_addr(tx_a), .b_dout(tx_q));
dpram #(10) l4_ram (.clk(clk), .a_addr(ma[9:0]),  .a_din(mdo), .a_we(mwr & sel_l4), .a_dout(l4_cq), .b_addr(l4_a), .b_dout(l4_q));
dpram #(11) wk_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_wk), .a_dout(wk_q),  .b_addr(11'd0), .b_dout());

// ---------------------------------------------------------------- 8255
// 0 and 1 connect the main and the second processor, 2 to 4 place the objects

wire [7:0] latch_a, latch_b;                        // to the main one and the sound, to the second one
wire [7:0] p0c, p1c;
wire       s1 = p1c[0], s3 = p1c[1];
wire       s2 = p0c[0], hide = p0c[1], map = p0c[2], flip = p0c[3];
wire       s4;

// What the processors see of each other. In MAME a write and a read count from
// slightly different clocks inside an instruction. The simulation can make up for
// that with a delay of some half processor clocks, to stay in step with MAME.
wire [8:0] to_main = {s1, latch_a}, to_sound = {s3, latch_a};
wire [9:0] to_second = {s2, s4, latch_b};
wire [8:0] seen_main, seen_sound;
wire [9:0] seen_second;
`ifdef VERILATOR
reg [27:0] line[0:15];
integer    n;
always @(posedge cpu_clk) begin
	line[1] <= {to_main, to_second, to_sound};
	for (n = 2; n < 16; n = n + 1) line[n] <= line[n - 1];
end
wire [27:0] was = line[mame_sync[3:0]], was_s = line[mame_sync[7:4]];      // low half: main and second, high half: sound
wire [8:0] old_main = was[27:19], old_sound = was_s[8:0];
wire [9:0] old_second = was[18:9];
assign seen_main   = (mame_sync[3:0] != 0) ? old_main   : to_main;
assign seen_second = (mame_sync[3:0] != 0) ? old_second : to_second;
assign seen_sound  = (mame_sync[7:4] != 0) ? old_sound  : to_sound;
`else
assign seen_main   = to_main;
assign seen_second = to_second;
assign seen_sound  = to_sound;
`endif

wire [7:0] ppi_q[0:3];
wire       pp_wr = mwr & sel_pp;
ppi8255 ppi0
(
	.clk(clk), .rst_n(rst_n), .wr(pp_wr & (ma[8:7] == 2'd0)), .a(ma[1:0]), .din(mdo), .dout(ppi_q[0]),
	.pa_in(seen_main[7:0]), .pb_in(8'hFF), .pc_in({seen_main[8], 7'd0}), .pa_out(), .pb_out(latch_b), .pc_out(p0c)
);

wire [2:0]  ctl_wr;
wire [23:0] ob_xl, ob_yl, ob_c;
generate for (i = 0; i < 3; i = i + 1) begin : places
	wire sel = pp_wr & (ma[8:7] == i[1:0] + 2'd1);
	assign ctl_wr[i] = sel & ma[1];
	ppi8255 ppi
	(
		.clk(clk), .rst_n(rst_n), .wr(sel), .a(ma[1:0]), .din(mdo), .dout(ppi_q[i + 1]),
		.pa_in(8'hFF), .pb_in(8'hFF), .pc_in(8'hFF), .pa_out(ob_xl[8*i +: 8]), .pb_out(ob_yl[8*i +: 8]), .pc_out(ob_c[8*i +: 8])
	);
end endgenerate

wire [7:0] ppi1_q;
ppi8255 ppi1
(
	.clk(clk), .rst_n(rst_n), .wr(bwr & (ba[15:2] == 14'h2800)), .a(ba[1:0]), .din(bdo), .dout(ppi1_q),
	.pa_in(8'hFF), .pb_in(seen_second[7:0]), .pc_in({seen_second[9:8], 1'b0, ~service, 4'd0}), .pa_out(latch_a), .pb_out(), .pc_out(p1c)
);

// Scroll registers, a pair for each layer: E000, traffic, E400, F000
reg [63:0] scroll;
reg  [2:0] mame_off;                                // MAME clears some registers while the picture is hidden
always @(posedge clk) begin
	if (mwr & sel_sc) scroll[{ma[2:0], 3'b000} +: 8] <= mdo;
	mame_off <= mame_off & ~ctl_wr;
	if (mame_look & vbl_start & hide) begin
		scroll[47:16] <= 0;
		mame_off <= 3'b111;
	end
	if (!rst_n) begin scroll <= 0; mame_off <= 0; end
end

// ---------------------------------------------------------------- second and sound map

wire [7:0] brom_q, b1_q, b2_q, srom_q, sram_q, ay1_q, ay2_q;
wire sel_b1 = (ba[15:11] == 5'b01100);              // 6000
wire sel_b2 = (ba[15:11] == 5'b10000);              // 8000
wire sel_sr = (sa[15:10] == 6'b111111);             // FC00
dpram #(14) second_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:14] == 3'd2)), .a_dout(), .b_addr(ba[13:0]), .b_dout(brom_q));
dpram #(13) sound_rom  (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:13] == 4'd6)), .a_dout(), .b_addr(sa[12:0]), .b_dout(srom_q));
dpram #(11) b1_ram    (.clk(clk), .a_addr(ba[10:0]), .a_din(bdo), .a_we(bwr & sel_b1), .a_dout(b1_q),   .b_addr(11'd0), .b_dout());
dpram #(11) b2_ram    (.clk(clk), .a_addr(ba[10:0]), .a_din(bdo), .a_we(bwr & sel_b2), .a_dout(b2_q),   .b_addr(11'd0), .b_dout());
dpram #(10) sound_ram (.clk(clk), .a_addr(sa[9:0]),  .a_din(sdo), .a_we(swr & sel_sr), .a_dout(sram_q), .b_addr(10'd0), .b_dout());

// ---------------------------------------------------------------- what the processors read
// FF during the interrupt acknowledge, 0 where nothing is connected

always @(posedge cpu_clk) if (cpu_step) begin
	mdi <= !iorq_n[0] ? {8{~m1_n[0]}} : !ma[15] ? mrom_q : sel_tr ? (ma[12] ? tr_acq : tr_cq) :
	       sel_rd ? rd_cq : sel_o3 ? o3_cq : sel_l1 ? l1_cq : sel_l3 ? l3_cq : sel_at ? at_cq :
	       sel_tx ? tx_cq : sel_l4 ? l4_cq : sel_wk ? wk_q : sel_pp ? ppi_q[ma[8:7]] : 8'h00;
	bdi <= !iorq_n[1] ? {8{~m1_n[1]}} : (ba[15:14] == 2'd0) ? brom_q : sel_b1 ? b1_q : sel_b2 ? b2_q :
	       (ba[15:2] == 14'h2800) ? ppi1_q : (ba == 16'hE000) ? dsw0 : (ba == 16'hE001) ? dsw1 : (ba == 16'hE002) ? dsw2 :
	       (ba == 16'hE003) ? in_p1 : (ba == 16'hE004) ? in_p2 : 8'h00;
	sdi <= !iorq_n[2] ? (!m1_n[2] ? 8'hFF : (sa[7:0] == 8'h01) ? ay1_q : (sa[7:0] == 8'h03) ? ay2_q : 8'h00) :
	       (sa[15:13] == 3'd0) ? srom_q : sel_sr ? sram_q : 8'h00;
end

// ---------------------------------------------------------------- picture
// The program sets flip for player 2 of a table cabinet

wire [23:0] colour;
wire [16:0] pic_addr = rom_addr - 17'h0E000;
wire [26:0] obj_x = {ob_c[16], ob_xl[23:16], ob_c[8], ob_xl[15:8], ob_c[0], ob_xl[7:0]};
wire [26:0] obj_y = {ob_c[17], ob_yl[23:16], ob_c[9], ob_yl[15:8], ob_c[1], ob_yl[7:0]};
video video
(
	.clk(clk), .ce_pix(ce_dot), .flip(flip ^ osd_flip), .hide(hide), .map(map), .mame_look(mame_look),
	.h(h), .v(v), .scroll(scroll), .obj_x(obj_x), .obj_y(obj_y), .obj_on({ob_c[18], ob_c[10], ob_c[2]} & ~mame_off),
	.rom_wr(rom_wr & (rom_addr >= 17'h0E000)), .rom_addr(pic_addr), .rom_data(rom_data),
	.tx_a(tx_a), .tx_q(tx_q), .l1_a(l1_a), .l1_q(l1_q), .l3_a(l3_a), .l3_q(l3_q), .l3_atq(l3_atq), .l4_a(l4_a), .l4_q(l4_q),
	.tr_a(tr_a), .tr_q(tr_q), .tr_atq(tr_atq), .rd_a(rd_a), .rd_q(rd_q), .ob_a(ob_a), .ob_q(ob_q),
	.rgb(colour)
);

reg [23:0] n_rgb;
reg        n_hb, n_vb, n_hs, n_vs;
always @(posedge clk) if (ce_dot) begin
	n_rgb <= (hb | vb) ? 24'd0 : colour;
	n_hb  <= hb;
	n_vb  <= vb;
	n_hs  <= hs;
	n_vs  <= vs;
end

short_picture short_picture
(
	.clk(clk), .ce(ce_dot), .h(h), .v(v), .want(shorter), .h_adj(h_adj), .h_mid(h_mid), .take(take),
	.colour(colour), .vb(vb), .hs(hs), .vs(vs),
	.rgb_in(n_rgb), .hblank_in(n_hb), .vblank_in(n_vb), .hsync_in(n_hs), .vsync_in(n_vs),
	.ce_out(ce_pix), .rgb_out(rgb), .hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);

// ---------------------------------------------------------------- sound
// Ports 0 and 1 first AY-3-8910, 2 and 3 second one: even is the register
// number, odd the data. The sound code comes in on port A of the first one, a
// line of the second processor on port A of the second one. Bit 0 of port B of
// the first one answers. It floats high while the port is an input.

wire       ay_wr = sio & (sa[7:2] == 6'd0);

// The program has a flaw: it answers by choosing register F and then writing
// to it, and its interrupt chooses register 7. An interrupt between the two
// (19 cycles) loses the answer, and all processors wait for each other for
// ever. The board as MAME describes it stops there too. Added: hang_fix keeps
// the interrupt waiting until the answer is written.
always @(posedge clk) begin
	if (ay_wr & ~sa[1]) answering <= ~sa[0] & (sdo == 8'h0F);
	if (!rst_n) answering <= 0;
end

wire [9:0] ay1_sound, ay2_sound;
wire [7:0] ay1_b;
wire       ay1_boe;
assign s4 = ay1_b[0] | ~ay1_boe;
// A tone or noise period of 0 sounds like 1, as on the AY-3-8910. The program uses it.
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & ~sa[1]), .bc1(ay_wr ? ~sa[0] : 1'b1), .din(sdo),
	.sel(1'b1), .dout(ay1_q), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(seen_sound[7:0]), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(ay1_b), .IOB_oe(ay1_boe)
);
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & sa[1]), .bc1(ay_wr ? ~sa[0] : 1'b1), .din(sdo),
	.sel(1'b1), .dout(ay2_q), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in({7'd0, seen_sound[8]}), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors: a 6 Hz high pass centres the
// level. COMP 5 is MAME's volume curve of the AY-3-8910.
wire signed [16:0] raw = $signed({2'b00, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = hold ? 16'd0 : ac[15:0];

endmodule
