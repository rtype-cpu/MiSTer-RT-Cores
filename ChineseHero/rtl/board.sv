//============================================================================
//  Taiyo boards of 1984
//
//  Chinese Hero: three Z80. The main one runs the game, the second one
//  (a sealed block called BBX on the later Shanghai Kid) shares all of its
//  memory and looks after the sprites and the AY-3-8910, the third one plays
//  samples through an 8 bit converter. Waits, colours and the sample filter follow the
//  schematic in the game's service manual where it differs from MAME.
//  Dynamic Ski: one Z80 and an AY-3-8910.
//
//  clk is 49.152 MHz (Chinese Hero, 18.432 MHz crystal) or 48 MHz (Dynamic
//  Ski): 8 times the dot clock and 16 times the CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,
	input             bus_clk,
	output      [3:0] count_o,
`endif
	input             reset,
	input             pause,
	input             ski,          // Dynamic Ski

	// 00000 main program (48 KB)  0C000 second program (16 KB)
	// 10000 sample player (32 KB) 18000 pictures and PROMs, see video.sv
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] in_system,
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

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [3:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
`ifdef VERILATOR
assign count_o = count;
`endif
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

reg  run = 0;
always @(posedge clk) if (count == 4'd15) run <= ~pause;
`ifndef VERILATOR
wire cen_p = (count == 4'd15) & run;
wire cen_n = (count == 4'd7)  & run;
`else
reg  cen_p, cen_n;
always @(posedge bus_clk) begin cen_p <= count[3] & run; cen_n <= ~count[3] & run; end
`endif

// 1.536 MHz and 2 MHz
reg [4:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= (ay_cnt == (ski ? 5'd23 : 5'd31)) ? 5'd0 : ay_cnt + 1'd1;

// The simulation runs the processors' clocks only when they have something to
// do, to be faster: see sim/top.sv.
`ifndef VERILATOR
wire cpu_clk = clk, bus_clk = clk;
`endif

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (count == 4'd15 && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- processors

reg   [7:0] latch;                  // 74LS259
wire        inte_1 = ski ? latch[0] : latch[2];
wire        inte_2 = latch[3], nmie_1 = latch[4], nmie_2 = latch[5];
wire        rst2_n = rst_n & latch[0] & ~ski;
wire        rst3_n = rst_n & latch[1] & ~ski;

wire [15:0] ma, ba, sa;
wire  [7:0] mdo, bdo, sdo;
reg   [7:0] mdi, bdi, sdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
wire        b_m1_n, b_mreq_n, b_iorq_n, b_rd_n, b_wr_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;
reg         irq_1, irq_2, irq_3, nmi_1, nmi_2;
reg         m_rst_n = 0, b_rst_n = 0, s_rst_n = 0, m_int_n, b_int_n, s_int_n, m_nmi_n, b_nmi_n;
always @(posedge bus_clk) begin
	{m_rst_n, b_rst_n, s_rst_n} <= {rst_n, rst2_n, rst3_n};
	{m_int_n, b_int_n, s_int_n} <= ~{irq_1, irq_2, irq_3};
	{m_nmi_n, b_nmi_n}          <= ~{nmi_1, nmi_2};
end

// The waits of the two processors that share a bus follow the schematic (CPU board: IC13, IC14,
// IC18, IC19, IC27, IC28), and MAME does not model them. PROMs IC8 and IC22 select the shared bus for
// A000-FFFF. Once in two processor clocks the bus is given for one clock, to the main
// processor first. Whoever asks and does not have it waits. So the main one waits 0 or 1
// clock for each access, the second one also as long as the main one wants the bus.
wire       m_rfsh_n, b_rfsh_n;
wire       m_ask = ~ski & ~m_mreq_n & m_rfsh_n & (ma[15:13] > 3'd4);
wire       b_ask = ~ski & ~b_mreq_n & b_rfsh_n & (ba[15:13] > 3'd4);
reg        m_has = 0, b_has = 0, m_wait_n = 1, b_wait_n = 1;
always @(posedge clk) begin
	if (count == 4'd15 && h[1:0] == 2'd3) begin m_has <= m_ask; b_has <= b_ask; end
	if (m_ask) b_has <= 0;
end
always @(posedge bus_clk) begin
	m_wait_n <= ~m_ask | (m_has & ~h[1]);
	b_wait_n <= ~b_ask | (b_has & ~h[1]);
end

T80pa main_cpu
(
	.RESET_n(m_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(m_wait_n), .INT_n(m_int_n), .NMI_n(m_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(m_rfsh_n), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa bbx_cpu
(
	.RESET_n(b_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(b_wait_n), .INT_n(b_int_n), .NMI_n(b_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(b_m1_n), .MREQ_n(b_mreq_n), .IORQ_n(b_iorq_n), .RD_n(b_rd_n), .WR_n(b_wr_n),
	.RFSH_n(b_rfsh_n), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ba), .DI(bdi), .DO(bdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sample_cpu
(
	.RESET_n(s_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(s_int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// The main and the second CPU use the shared memory in turn, every other
// clock. Each write is done once, in the turn of its CPU.
wire        turn = count[0];                        // 0 main, 1 second
wire        mwr = ~m_mreq_n & ~m_wr_n, bwr = ~b_mreq_n & ~b_wr_n;
reg         mwr_done, bwr_done;
always @(posedge clk) begin
	mwr_done <= mwr & (mwr_done | ~turn);
	bwr_done <= bwr & (bwr_done |  turn);
end
wire        bus_wr = turn ? (bwr & ~bwr_done) : (mwr & ~mwr_done);
wire [15:0] bus_a  = turn ? ba : ma;
wire  [7:0] bus_do = turn ? bdo : mdo;

// ---------------------------------------------------------------- address decoding
//                 Chinese Hero                Dynamic Ski
//   character RAM D000-DFFF                   C000-CBFF
//   other RAM     E000-FFFF, sprites at FE00  D000-DBFF sprites, F000-F7FF
//   latch         B000-B007                   E000-E007
//   inputs        B800-B803                   E800-E803

wire sel_nmi1  = ~ski & (bus_a[15:11] == 5'b10100);
wire sel_nmi2  = ~ski & (bus_a[15:11] == 5'b10101);
wire sel_latch = bus_a[15:11] == (ski ? 5'b11100 : 5'b10110);
wire sel_reg   = ~ski & ~turn & (bus_a[15:12] == 4'hC);
wire sel_vram  = bus_a[15:12] == (ski ? 4'hC : 4'hD);
wire sel_ram   = ski ? (bus_a[15:12] == 4'hD || bus_a[15:12] == 4'hF) : (bus_a[15:13] == 3'b111);

reg  [7:0] scroll_x, flip_reg, scroll_y;
wire       vbl_start = ce_pix && (h == 9'd383) && (v == 9'd223);

always @(posedge clk) begin
	if (bus_wr && sel_latch) latch[bus_a[2:0]] <= bus_do[0];
	if (bus_wr && sel_reg) case (bus_a[1:0])
		2'd0: scroll_x <= bus_do;
		2'd1: flip_reg <= bus_do;
		2'd2: scroll_y <= bus_do;
		default: ;
	endcase

	// The program ends each interrupt by turning it off at the latch.
	// None in a pause, or the game would get one too many right after it.
	if (vbl_start & run) begin irq_1 <= 1; irq_2 <= 1; end
	if (bus_wr && sel_nmi1) nmi_1 <= 1;
	if (bus_wr && sel_nmi2) nmi_2 <= 1;
	if (!inte_1) irq_1 <= 0;
	if (!inte_2) irq_2 <= 0;
	if (!nmie_1) nmi_1 <= 0;
	if (!nmie_2) nmi_2 <= 0;

	if (!rst_n) begin latch <= 0; scroll_x <= 0; flip_reg <= 0; scroll_y <= 0; end
end

// ---------------------------------------------------------------- memories

wire  [7:0] mrom_q, brom_q, srom_q, sram_q, vram_q, ram_q;
wire [11:0] vid_vram_a;
wire [12:0] vid_ram_a;
wire  [7:0] vid_vram_q, vid_ram_q;

dpram #(16) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:16] == 2'd0)), .a_dout(),
	.b_addr(ma), .b_dout(mrom_q)
);
dpram #(14) bbx_rom
(
	.clk(clk),
	.a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'd3)), .a_dout(),
	.b_addr(ba[13:0]), .b_dout(brom_q)
);
dpram #(15) sample_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:15] == 3'd2)), .a_dout(),
	.b_addr(sa[14:0]), .b_dout(srom_q)
);
wire swr = ~s_mreq_n & ~s_wr_n;
dpram #(11) sample_ram
(
	.clk(clk),
	.a_addr(sa[10:0]), .a_din(sdo), .a_we(swr & (sa[15:12] == 4'hE)), .a_dout(sram_q),
	.b_addr(11'd0), .b_dout()
);
dpram #(12) vram
(
	.clk(clk),
	.a_addr(bus_a[11:0]), .a_din(bus_do), .a_we(bus_wr & sel_vram), .a_dout(vram_q),
	.b_addr(vid_vram_a), .b_dout(vid_vram_q)
);
dpram #(13) ram
(
	.clk(clk),
	.a_addr({ski ? bus_a[13] : bus_a[12], bus_a[11:0]}), .a_din(bus_do), .a_we(bus_wr & sel_ram), .a_dout(ram_q),
	.b_addr(vid_ram_a), .b_dout(vid_ram_q)
);

// ---------------------------------------------------------------- what the CPUs read

reg        q_vram, q_ram, q_in, q_rom;
reg  [7:0] q_port;
always @(posedge clk) begin
	q_vram <= sel_vram;
	q_ram  <= sel_ram;
	q_in   <= bus_a[15:11] == (ski ? 5'b11101 : 5'b10111);
	q_rom  <= ski ? ~bus_a[15] : turn ? (bus_a[15:14] == 2'b00) : (bus_a[15:13] < 3'd5);
	case ({ski, bus_a[1:0]})
		3'b000, 3'b111: q_port <= dsw;
		3'b001, 3'b100: q_port <= in_system;
		3'b010, 3'b110: q_port <= in_p2;
		default:        q_port <= in_p1;
	endcase
end
wire [7:0] bus_di = q_vram ? vram_q : q_ram ? ram_q : q_in ? q_port : 8'h00;
wire  [7:0] ay_q;
wire        ay_read = ski & m_m1_n & (ma[7:0] == 0);
always @(posedge bus_clk) begin
	if (turn) mdi <= !m_iorq_n ? (ay_read ? ay_q : 8'hFF) : q_rom ? mrom_q : bus_di;
	else      bdi <= !b_iorq_n ? 8'hFF : q_rom ? brom_q : bus_di;
	sdi <= !s_iorq_n ? (s_m1_n ? sound_code : 8'hFF) : !sa[15] ? srom_q : (sa[15:12] == 4'hE) ? sram_q : 8'h00;
end

// ---------------------------------------------------------------- picture

wire        flip_latch = ski ? latch[1] : flip_reg[7];
wire [23:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .ski(ski), .flip(osd_flip), .flip_latch(flip_latch),
	.h(h), .v(v), .scroll_x(scroll_x), .scroll_y(scroll_y),
	.rom_wr(rom_wr & (rom_addr >= 18'h18000)), .rom_addr(pic_addr), .rom_data(rom_data),
	.vram_a(vid_vram_a), .vram_q(vid_vram_q), .ram_a(vid_ram_a), .ram_q(vid_ram_q),
	.rgb(colour)
);
wire [16:0] pic_addr = rom_addr[16:0] - 17'h18000;

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : colour;
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

// Chinese Hero: port 0 address, 1 data. Dynamic Ski has them the other way round.
wire       ay_wr   = ski ? (~m_iorq_n & ~m_wr_n & m_m1_n) : (~b_iorq_n & ~b_wr_n & b_m1_n);
wire       ay_reg  = ski ? ma[0] : ~ba[0];
wire       ay_port = ski ? (ma[7:1] == 0) : (ba[7:1] == 0);
wire [9:0] ay_sound;
wire [7:0] ay_a, sound_code;

// The noise at period 0 is the fastest one, as in MAME and not silent; Dynamic Ski uses it.
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(ski ? rst_n : rst3_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr & ay_port), .bc1(ay_wr & ay_port & ay_reg), .din(ski ? mdo : bdo),
	.sel(1'b1), .dout(ay_q), .sound(ay_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(ay_a), .IOA_oe(),
	.IOB_in(8'hFF), .IOB_out(sound_code), .IOB_oe()
);

// Port A bit 0 calls the sample player, port B says which sound to play.
reg       call_old;
reg [7:0] dac;
always @(posedge clk) begin
	call_old <= ay_a[0];
	if (ay_a[0] && !call_old) irq_3 <= 1;
	if (!s_iorq_n && !s_m1_n) irq_3 <= 0;
	if (!s_iorq_n && !s_wr_n && s_m1_n && sa[7:0] == 0) dac <= sdo;
	if (!rst3_n) begin irq_3 <= 0; dac <= 8'h80; end
end

// The samples pass three filters that follow Chinese Hero's schematic, and MAME does not model them
// (CPU board: 10k with 0.01 uF, then two amplifiers with 0.015 uF and 3300 pF, 0.022 uF and 2200 pF):
// -2.5 dB at 2 kHz, -15 dB at 3 kHz.
wire signed [16:0] samples;
sample_filter sample_filter (.clk(clk), .reset(reset), .dac(dac), .out(samples));

// The amplifier is coupled through capacitors, so the level is centred slowly.
// Two trimmers on the board set the balance. Here it is MAME's: the full range of the DAC is
// ten times one voice of the AY.
wire signed [16:0] raw = ski ? $signed({2'b00, ay_sound, 5'd0})
                             : $signed({3'b000, ay_sound, 4'd0}) + samples;
// A tone of period 0 or 1 is far too high to be heard, but could fold back when the sound
// is sampled at 48 kHz. The mean of now and half its period ago takes it out.
reg  signed [16:0] past[0:7];
integer n;
always @(posedge clk) begin
	if (reset) for (n = 0; n < 8; n = n + 1) past[n] <= raw;
	else if (ay_cen) begin
		past[0] <= raw;
		for (n = 1; n < 8; n = n + 1) past[n] <= past[n-1];
	end
end
wire signed [17:0] sum  = raw + past[7];
wire signed [16:0] mean = sum[17:1];
reg  signed [31:0] level = 0;                              // about 7 Hz
wire signed [16:0] ac  = mean - $signed(level[31:15]);
always @(posedge clk) if (reset) level <= {raw, 15'd0}; else if (ay_cen) level <= level + ac;
assign audio = pause ? 16'd0 : (ac > 17'sd32767) ? 16'h7FFF : (ac < -17'sd32768) ? 16'h8000 : ac[15:0];

endmodule
