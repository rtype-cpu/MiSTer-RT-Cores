//============================================================================
//  Joyful Road / Munch Mobile, SNK 1983
//
//  Main Z80, sound Z80 with two AY-3-8910, a scrolling background, 512
//  sprites and a few rows of characters for the score.
//
//  Follows the schematics in the Centuri manual where MAME differs, see
//  README.
//
//  clk is 60 MHz: 4 times the crystal, 8 times the dot clock (7.5 MHz), 16
//  times the main processor's clock (3.75 MHz), 32 times the sound
//  processor's and the sound chips' (1.875 MHz).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Every instruction fetch of the main processor has one wait state, from the schematics in the
// Centuri manual; MAME does not model it.
//
// Register BF07 chooses pages of sprite, background and character memory, from the schematics
// in the Centuri manual; this differs from MAME, which has one page.
//
// The sprite colours have latch bits of their own (CL2 and CL3), from the schematics in the
// Centuri manual; this differs from MAME.
module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,
	input             scpu_clk,
	input             bus_clk,
	input             snd_clk,
	input             pic_clk,
	output      [3:0] count_o,
`endif
	input             reset,
	input             pause,

	// 00000 main program (16 KB)  04000 sound program (8 KB)
	// 06000 pictures and colours, see video.sv
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in_system,    // active low, as the next two
	input       [7:0] in_p1,
	input       [7:0] in_p2,

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output            frame,        // one clock in every picture of the game, none in Pause
	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [4:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
`ifdef VERILATOR
assign count_o = count[3:0];
`endif
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs, last_dot, last_line;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .last_dot(last_dot), .last_line(last_line), .hsync(hs), .vsync(vs)
);

// Pause begins and ends at the same place of a picture, two lines before the
// main interrupt, and the interrupts of the pictures between are left out: the
// program goes on as if nothing had been. By then it has long written all of
// the picture, so what stands on the screen is a finished one. After the
// interrupt it is in the middle of the next.
reg  run = 0;
always @(posedge clk) begin
	if (reset) run <= 1;
	else if (count == 5'd31 && v == 9'd221 && h[8:2] == 7'd0) run <= ~pause;
end
wire ay_cen = (count == 5'd0) & run;
`ifndef VERILATOR
wire cen_p  = (count[3:0] == 4'd15) & run;
wire cen_n  = (count[3:0] == 4'd7) & run;
wire cen_sp = (count == 5'd31) & run;
wire cen_sn = (count == 5'd15) & run;
wire cpu_clk = clk, scpu_clk = clk, bus_clk = clk, snd_clk = clk, pic_clk = clk;
`else
// The simulation runs the processors' clocks only when they have something to
// do, to be faster: see sim/top.sv.
reg  cen_p, cen_n, cen_sp, cen_sn;
always @(posedge bus_clk) begin
	cen_p  <= count[3] & run;
	cen_n  <= ~count[3] & run;
	cen_sp <= (count[4:3] == 2'd3) & run;
	cen_sn <= (count[4:3] == 2'd1) & run;
end
`endif

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (count[3:0] == 4'd15 && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;
reg         nmi_m, irq_m, nmi_s, irq_s;
reg         cpu_rst_n = 0, m_nmi_n, m_int_n, s_nmi_n, s_int_n;
always @(posedge bus_clk) begin
	cpu_rst_n <= rst_n;
	m_nmi_n   <= ~nmi_m;
	m_int_n   <= ~irq_m;
	s_nmi_n   <= ~nmi_s;
	s_int_n   <= ~irq_s;
end

// The board holds the main processor for one clock in every instruction
// fetch (13J and 13H).
reg  fetch_old = 0;
wire fetch = ~m_m1_n & ~m_mreq_n;
wire m_wait_n = ~fetch | fetch_old;
always @(posedge clk) if (count[3:0] == 4'd7 && run) fetch_old <= fetch;

T80pa main_cpu
(
	.RESET_n(cpu_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(m_wait_n), .INT_n(m_int_n), .NMI_n(m_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(cpu_rst_n), .CLK(scpu_clk), .CEN_p(cen_sp), .CEN_n(cen_sn),
	.WAIT_n(1'b1), .INT_n(s_int_n), .NMI_n(s_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// ---------------------------------------------------------------- main processor
//   0000 program  8000 RAM  A000 sprites: place  A800 number  B000 colour, line
//   B800 background  BC00 characters  BE00 sound code  BEn1 latch  BE02/3 switches
//   BF00 ends the NMI  BF01-3 controls  BF04-7 picture registers

wire       mwr = ~m_mreq_n & ~m_wr_n;
reg        mwr_old;
always @(posedge clk) mwr_old <= mwr;
wire       wr = mwr & ~mwr_old;

wire sel_ram  = ma[15:10] == 6'b100000;
wire sel_objx = ma[15:11] == 5'b10100;
wire sel_objt = ma[15:11] == 5'b10101;
wire sel_obja = ma[15:11] == 5'b10110;
wire sel_back = ma[15:10] == 6'b101110;
wire sel_text = ma[15:9]  == 7'b1011110;
wire sel_be   = ma[15:8]  == 8'hBE;
wire sel_bf   = ma[15:8]  == 8'hBF;
wire wr_be    = wr & sel_be;
wire wr_bf    = wr & sel_bf;
wire wr_sound = wr_be & (ma[1:0] == 2'd0);
wire wr_latch = wr_be & (ma[1:0] == 2'd1);

reg  [7:0] sound_code;
reg  [7:0] latch;                  // 0-1 background colours  2-3 sprite colours  4 flip  6 NMI on
reg  [7:0] vreg[0:3];              // first sprite, scroll up/down, scroll, mode
                                   // mode: 0 sprite page  1-2 background page  3 character page
                                   //       6 one-colour sprites  7 lowest scroll bit
// The lines change about 30 dots before the picture begins. The main
// processor's interrupts come 16 lines before the end of the picture, the
// sound processor's 22 lines later.
localparam [8:0] H_LINE = 9'd443;
wire       vbl_start = ce_pix & (h == H_LINE) & (v == 9'd223);
assign     frame = vbl_start & run;
wire       snd_start = ce_pix & (h == H_LINE) & (v == 9'd245);

always @(posedge clk) begin
	if (wr_sound) sound_code <= mdo;
	if (wr_latch) latch[ma[6:4]] <= mdo[0];
	if (wr_bf & ma[2]) vreg[ma[1:0]] <= mdo;

	if (vbl_start & run) begin
		irq_m <= 1;
		nmi_m <= 1;
	end
	if (!m_iorq_n && !m_m1_n) irq_m <= 0;
	if (!latch[6] || (wr_bf && ma[2:0] == 3'd0)) nmi_m <= 0;

	if (!rst_n) begin
		sound_code <= 0; latch <= 0; irq_m <= 0; nmi_m <= 0;
		vreg[0] <= 0; vreg[1] <= 0; vreg[2] <= 0; vreg[3] <= 0;
	end
end

// ---------------------------------------------------------------- memories

wire  [7:0] rom_q, ram_q, objx_q, objt_q, obja_q, back_q, text_q;
wire  [6:0] vid_text_a;
wire  [7:0] vid_back_a;
wire  [9:0] vid_obj_a;
wire  [7:0] vid_text_q, vid_back_q, vid_objx_q, vid_objt_q, vid_obja_q;

dpram #(14) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'd0)), .a_dout(),
	.b_addr(ma[13:0]), .b_dout(rom_q)
);
dpram #(10) main_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_ram),  .a_dout(ram_q),  .b_addr(10'd0), .b_dout());
dpram #(11) objx_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_objx), .a_dout(objx_q), .b_addr({vreg[3][0], vid_obj_a}), .b_dout(vid_objx_q));
dpram #(11) objt_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_objt), .a_dout(objt_q), .b_addr({vreg[3][0], vid_obj_a}), .b_dout(vid_objt_q));
dpram #(11) obja_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_obja), .a_dout(obja_q), .b_addr({vreg[3][0], vid_obj_a}), .b_dout(vid_obja_q));
dpram #(10) back_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_back), .a_dout(back_q), .b_addr({vreg[3][2:1], vid_back_a}), .b_dout(vid_back_q));
dpram #(8)  text_ram (.clk(clk), .a_addr(ma[7:0]), .a_din(mdo), .a_we(mwr & sel_text), .a_dout(text_q), .b_addr({vreg[3][3], vid_text_a}), .b_dout(vid_text_q));

always @(posedge bus_clk) begin
	if (!m_iorq_n)              mdi <= 8'hFF;       // the interrupt's instruction, RST 38
	else if (ma[15:14] == 2'd0) mdi <= rom_q;
	else if (sel_ram)           mdi <= ram_q;
	else if (sel_objx)          mdi <= objx_q;
	else if (sel_objt)          mdi <= objt_q;
	else if (sel_obja)          mdi <= obja_q;
	else if (sel_back)          mdi <= back_q;
	else if (sel_text)          mdi <= text_q;
	else if (sel_be && ma[1])   mdi <= ma[0] ? dsw2 : dsw1;
	else if (sel_bf) case (ma[2:0])
		3'd1:    mdi <= in_system;
		3'd2:    mdi <= in_p1;
		3'd3:    mdi <= in_p2;
		default: mdi <= 8'h00;
	endcase
	else                        mdi <= 8'h00;
end

// ---------------------------------------------------------------- sound processor
//   0000 program  2000 sound code  4000/5000 first chip data/address  6000/7000 second
//   8000 resets the first chip  A000 the second  C000 ends the NMI  E000 RAM

wire  [7:0] srom_q, sram_q;
wire        swr = ~s_mreq_n & ~s_wr_n;
wire        srd = ~s_mreq_n & ~s_rd_n;
dpram #(13) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'd2)), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram #(11) sound_ram
(
	.clk(clk),
	.a_addr(sa[10:0]), .a_din(sdo), .a_we(swr & (sa[15:13] == 3'd7)), .a_dout(sram_q),
	.b_addr(11'd0), .b_dout()
);

always @(posedge bus_clk) begin
	if (!s_iorq_n)    sdi <= 8'hFF;
	else case (sa[15:13])
		3'd0:    sdi <= srom_q;
		3'd1:    sdi <= sound_code;
		3'd7:    sdi <= sram_q;
		default: sdi <= 8'h00;
	endcase
end

reg ay1_rst_n, ay2_rst_n;
always @(posedge clk) begin
	if (snd_start & run) nmi_s <= 1;
	if (swr && sa[15:13] == 3'd6) nmi_s <= 0;
	if (wr_sound) irq_s <= 1;
	if (!s_iorq_n && !s_m1_n) irq_s <= 0;
	if (!rst_n) begin nmi_s <= 0; irq_s <= 0; end
end
always @(posedge bus_clk) begin
	ay1_rst_n <= rst_n & ~((swr | srd) & (sa[15:13] == 3'd4));
	ay2_rst_n <= rst_n & ~((swr | srd) & (sa[15:13] == 3'd5));
end

wire [9:0] ay1_sound, ay2_sound;
// The chip plays a tone period of 0 like 1, so it is not muted.
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(ay1_rst_n), .clk(snd_clk), .clk_en(ay_cen),
	.bdir(swr & (sa[15:13] == 3'd2)), .bc1(swr & (sa[15:12] == 4'd5)), .din(sdo),
	.sel(1'b1), .dout(), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(ay2_rst_n), .clk(snd_clk), .clk_en(ay_cen),
	.bdir(swr & (sa[15:13] == 3'd3)), .bc1(swr & (sa[15:12] == 4'd7)), .din(sdo),
	.sel(1'b1), .dout(), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors, so the level is centred slowly.
wire        [10:0] both = {1'b0, ay1_sound} + {1'b0, ay2_sound};
wire signed [17:0] raw  = $signed({2'b00, both, 5'd0});
reg  signed [32:0] level = 0;                              // about 7 Hz
wire signed [17:0] ac   = raw - $signed(level[32:15]);
always @(posedge clk) if (reset) level <= {raw, 15'd0}; else if (ay_cen) level <= level + ac;
assign audio = ~run ? 16'd0 : (ac > 18'sd32767) ? 16'h7FFF : (ac < -18'sd32768) ? 16'h8000 : ac[15:0];

// ---------------------------------------------------------------- picture

wire [23:0] colour;
wire [17:0] pic_addr = rom_addr - 18'h06000;
video video
(
	.clk(pic_clk), .ce_pix(ce_pix), .div(div), .last_dot(last_dot), .last_line(last_line),
	.flip(osd_flip), .inv(latch[4]), .h(h), .v(v),
	.back_bank(latch[1:0]), .obj_bank(latch[3:2]), .first(vreg[0]), .down(vreg[1]), .scroll(vreg[2]), .mode(vreg[3]),
	.rom_wr(rom_wr & (rom_addr >= 18'h06000)), .rom_addr(pic_addr[15:0]), .rom_data(rom_data),
	.text_a(vid_text_a), .text_q(vid_text_q), .back_a(vid_back_a), .back_q(vid_back_q),
	.obj_a(vid_obj_a), .obj_x_q(vid_objx_q), .obj_tile_q(vid_objt_q), .obj_attr_q(vid_obja_q),
	.rgb(colour)
);

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : colour;
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

endmodule
