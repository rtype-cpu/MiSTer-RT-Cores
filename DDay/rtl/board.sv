//============================================================================
//  D-Day, Jaleco 1984 (boards DD-8416 and DD-8417)
//
//  Main Z80 with an Intel 8257 that copies the sprite list, sound Z80 with
//  two AY-3-8910, a text layer, a scrolling background and 256 sprites.
//
//  clk is 48 MHz: 4 times the crystal, 8 times the dot clock (6 MHz), 16
//  times the processors' clock (3 MHz), 32 times the sound chips' (1.5 MHz).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,
	input             bus_clk,
	input             snd_clk,
	input             pic_clk,
	output      [3:0] count_o,
`endif
	input             reset,
	input             pause,

	// 00000 main program (32 KB)  08000 landscape data (48 KB)
	// 14000 sound program (8 KB)  16000 pictures and PROMs, see video.sv
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [4:0] in_system,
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

reg [4:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
`ifdef VERILATOR
assign count_o = count[3:0];
`endif
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// The picture goes on during a pause. The game stops at any dot and goes on when
// the beam is back at the same dot, and does not see the blankings in between, so
// it can't notice a pause.
reg         run = 0;
reg  [17:0] stopped_at;
always @(posedge clk) begin
	if (count[3:0] == 4'd15) begin
		if (run && pause) begin run <= 0; stopped_at <= {v, h}; end
		if (!run && !pause && stopped_at == {v, h}) run <= 1;
	end
	if (reset) run <= 1;
end
wire cen_3m = (count[3:0] == 4'd15) & run;
wire ay_cen = (count == 5'd0) & run;
`ifndef VERILATOR
wire cen_p = cen_3m;
wire cen_n = (count[3:0] == 4'd7) & run;
wire cpu_clk = clk, bus_clk = clk, snd_clk = clk, pic_clk = clk;
`else
// The simulation runs the processors' clocks only when they have something to
// do, to be faster: see sim/top.sv.
reg  cen_p, cen_n;
always @(posedge bus_clk) begin cen_p <= count[3] & run; cen_n <= ~count[3] & run; end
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
wire        m_mreq_n, m_rd_n, m_wr_n, busak_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;
wire        hrq;
reg         nmi_m, nmi_s, irq_s;
reg         cpu_rst_n = 0, m_nmi_n, s_nmi_n, s_int_n, busrq_n;
always @(posedge bus_clk) begin
	cpu_rst_n <= rst_n;
	m_nmi_n   <= ~nmi_m;
	s_nmi_n   <= ~nmi_s;
	s_int_n   <= ~irq_s;
	busrq_n   <= ~hrq;
end

T80pa main_cpu
(
	.RESET_n(cpu_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(m_nmi_n), .BUSRQ_n(busrq_n),
	.M1_n(), .MREQ_n(m_mreq_n), .IORQ_n(), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(busak_n), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(cpu_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(s_int_n), .NMI_n(s_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// ---------------------------------------------------------------- the main bus, shared with the 8257

wire [15:0] dma_a;
wire        mem_to_io, io_to_mem;
wire  [7:0] dma_q;
reg   [7:0] dma_latch;
wire  [7:0] read;

wire        mwr = ~m_mreq_n & ~m_wr_n & busak_n;
wire        mrd = ~m_mreq_n & ~m_rd_n & busak_n;
reg         mwr_done, mrd_old, dma_sel_old;
wire        bus_wr = io_to_mem | (mwr & ~mwr_done);
wire [15:0] bus_a  = busak_n ? ma : dma_a;
wire  [7:0] bus_do = busak_n ? mdo : dma_latch;
wire        sel_dma = (ma[15:4] == 12'hE00);
always @(posedge clk) begin
	mwr_done    <= mwr;
	mrd_old     <= mrd;
	if (mrd) dma_sel_old <= sel_dma;
	if (mem_to_io) dma_latch <= read;
	if (!rst_n) dma_latch <= 0;
end

reg dreq;
dma8257 dma
(
	.clk(clk), .cen(cen_3m), .rst_n(rst_n),
	.cs_wr(mwr & ~mwr_done & sel_dma), .cs_rd_end(mrd_old & ~mrd & dma_sel_old),
	.a(ma[3:0]), .din(mdo), .dout(dma_q),
	.dreq({2'b00, dreq, dreq}), .hrq(hrq), .hlda(~busak_n),
	.bus_a(dma_a), .mem_to_io(mem_to_io), .io_to_mem(io_to_mem)
);

// ---------------------------------------------------------------- address decoding

wire sel_ram  = bus_a[15:12] == 4'h8;
wire sel_obj  = bus_a[15:10] == 6'b100100;
wire sel_text = bus_a[15:10] == 6'b100101;
wire sel_back = bus_a[15:11] == 5'b10011;
wire sel_io   = bus_a[15:12] == 4'hF;
wire wr_f000  = bus_wr & sel_io & (bus_a[11:7] == 5'd0);
wire wr_f080  = bus_wr & sel_io & (bus_a[11:7] == 5'd1);
wire wr_f100  = bus_wr & sel_io & (bus_a[11:7] == 5'd2);

reg  [7:0] sound_code, scroll;
reg        char_bank, flip_latch, call, nmi_en_m;
reg  [2:0] bank_reg;
reg  [3:0] prot;
wire [1:0] bank = (bank_reg > 3'd2) ? 2'd0 : bank_reg[1:0];
wire       vbl_start = run && ce_pix && (h == 9'd383) && (v == 9'd223);

always @(posedge clk) begin
	if (wr_f000) sound_code <= bus_do;
	if (wr_f080) case (bus_a[2:0])
		3'd0: char_bank   <= bus_do[0];
		3'd1: flip_latch  <= bus_do[0];
		3'd3: dreq        <= bus_do[0];
		3'd4: bank_reg[0] <= bus_do[0];
		3'd5: bank_reg[1] <= bus_do[0];
		3'd6: bank_reg[2] <= bus_do[0];
		default: ;
	endcase
	if (wr_f100) case (bus_a[2:0])
		3'd0: call     <= bus_do[0];
		3'd1: nmi_en_m <= bus_do[0];
		3'd2: prot[0]  <= bus_do[0];
		3'd3: prot[1]  <= bus_do[0];
		3'd4: prot[2]  <= bus_do[0];
		3'd5: prot[3]  <= bus_do[0];
		default: ;
	endcase
	if (bus_wr && bus_a == 16'h9800) scroll <= bus_do;

	// The program ends the interrupt by turning it off.
	if (vbl_start) nmi_m <= 1;
	if (!nmi_en_m) nmi_m <= 0;

	if (!rst_n) begin
		sound_code <= 0; scroll <= 0; char_bank <= 0; flip_latch <= 0; dreq <= 0; bank_reg <= 0;
		call <= 0; nmi_en_m <= 0; prot <= 0; nmi_m <= 0;
	end
end

// The protection is a Mitsubishi M54828P, a frequency counter that drives a
// display. The program sets its four preset inputs and reads two segments.
// The answers are from MAME.
reg  [1:0] segments;
always @(*) case (prot)
	4'h5, 4'h7, 4'hB, 4'hE: segments = 2'd0;
	4'hC, 4'hF:             segments = 2'd3;
	4'hD:                   segments = 2'd1;
	default:                segments = 2'd2;
endcase

// ---------------------------------------------------------------- memories

wire  [7:0] rom_q, land_q, ram_q, obj_q, text_q, back_q;
wire  [9:0] vid_text_a, vid_obj_a;
wire [10:0] vid_back_a;
wire  [7:0] vid_text_q, vid_obj_q, vid_back_q;

dpram #(15) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:15] == 3'd0)), .a_dout(),
	.b_addr(bus_a[14:0]), .b_dout(rom_q)
);
wire [15:0] land_wr_a = rom_addr[15:0] - 16'h8000;
dpram #(16) land_rom
(
	.clk(clk),
	.a_addr(land_wr_a), .a_din(rom_data), .a_we(rom_wr & (rom_addr >= 18'h08000) & (rom_addr < 18'h14000)), .a_dout(),
	.b_addr({bank, ~bus_a[13], bus_a[12:0]}), .b_dout(land_q)
);
dpram #(12) main_ram
(
	.clk(clk),
	.a_addr(bus_a[11:0]), .a_din(bus_do), .a_we(bus_wr & sel_ram), .a_dout(ram_q),
	.b_addr(12'd0), .b_dout()
);
dpram #(10) obj_ram
(
	.clk(clk),
	.a_addr(bus_a[9:0]), .a_din(bus_do), .a_we(bus_wr & sel_obj), .a_dout(obj_q),
	.b_addr(vid_obj_a), .b_dout(vid_obj_q)
);
dpram #(10) text_ram
(
	.clk(clk),
	.a_addr(bus_a[9:0]), .a_din(bus_do), .a_we(bus_wr & sel_text), .a_dout(text_q),
	.b_addr(vid_text_a), .b_dout(vid_text_q)
);
dpram #(11) back_ram
(
	.clk(clk),
	.a_addr(bus_a[10:0]), .a_din(bus_do), .a_we(bus_wr & sel_back), .a_dout(back_q),
	.b_addr(vid_back_a), .b_dout(vid_back_q)
);

reg [7:0] port_q;
always @(*) case (bus_a[11:7])
	5'd0:    port_q = in_p1;
	5'd1:    port_q = in_p2;
	5'd2:    port_q = {1'b0, segments, in_system};
	5'd3:    port_q = dsw1;
	5'd4:    port_q = dsw2;
	default: port_q = 8'h00;
endcase

assign read = !bus_a[15] ? rom_q :
              sel_ram    ? ram_q :
              sel_obj    ? obj_q :
              sel_text   ? text_q :
              sel_back   ? back_q :
              sel_io     ? port_q :
              (bus_a[15:12] == 4'hE) ? (sel_dma ? dma_q : 8'h00) : land_q;
always @(posedge bus_clk) mdi <= read;

// ---------------------------------------------------------------- sound processor
//   0000 program  2000 RAM  3000/4000 first chip data/address  5000/6000 second  7000 NMI on

wire  [7:0] srom_q, sram_q, ay1_q, ay2_q;
wire        swr = ~s_mreq_n & ~s_wr_n;
wire        srd = ~s_mreq_n & ~s_rd_n;
dpram #(13) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'h0A)), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram #(10) sound_ram
(
	.clk(clk),
	.a_addr(sa[9:0]), .a_din(sdo), .a_we(swr & (sa[15:12] == 4'h2)), .a_dout(sram_q),
	.b_addr(10'd0), .b_dout()
);

always @(posedge bus_clk) begin
	if (!s_iorq_n)            sdi <= 8'hFF;
	else case (sa[15:12])
		4'h0, 4'h1: sdi <= srom_q;
		4'h2:       sdi <= sram_q;
		4'h3:       sdi <= ay1_q;
		4'h5:       sdi <= ay2_q;
		default:    sdi <= 8'h00;
	endcase
end

reg nmi_en_s, call_old;
always @(posedge clk) begin
	if (swr && sa[15:12] == 4'h7) nmi_en_s <= sdo[0];
	if (vbl_start) nmi_s <= 1;
	if (!nmi_en_s) nmi_s <= 0;

	// the falling edge of F100 calls the sound processor
	call_old <= call;
	if (!call && call_old) irq_s <= 1;
	if (!s_iorq_n && !s_m1_n) irq_s <= 0;

	if (!rst_n) begin nmi_en_s <= 0; nmi_s <= 0; irq_s <= 0; call_old <= 0; end
end

wire ay1_data = (sa[15:12] == 4'h3), ay1_reg = swr & (sa[15:12] == 4'h4);
wire ay2_data = (sa[15:12] == 4'h5), ay2_reg = swr & (sa[15:12] == 4'h6);
wire [9:0] ay1_sound, ay2_sound;
// The chip plays a tone period of 0 like 1. The game uses that, so it is not muted.
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(snd_clk), .clk_en(ay_cen),
	.bdir(ay1_reg | (ay1_data & swr)), .bc1(ay1_reg | (ay1_data & srd)), .din(sdo),
	.sel(1'b1), .dout(ay1_q), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(sound_code), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(snd_clk), .clk_en(ay_cen),
	.bdir(ay2_reg | (ay2_data & swr)), .bc1(ay2_reg | (ay2_data & srd)), .din(sdo),
	.sel(1'b1), .dout(ay2_q), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors, so the level is centred slowly.
wire        [10:0] both = {1'b0, ay1_sound} + {1'b0, ay2_sound};
wire signed [17:0] raw  = $signed({2'b00, both, 5'd0});
reg  signed [32:0] level = 0;                              // about 7 Hz
wire signed [17:0] ac   = raw - $signed(level[32:15]);
always @(posedge clk) if (reset) level <= {raw, 15'd0}; else if (ay_cen) level <= level + ac;
assign audio = !run ? 16'd0 : (ac > 18'sd32767) ? 16'h7FFF : (ac < -18'sd32768) ? 16'h8000 : ac[15:0];

// ---------------------------------------------------------------- picture

wire [23:0] colour;
wire [17:0] pic_addr = rom_addr - 18'h16000;
video video
(
	.clk(pic_clk), .ce_pix(ce_pix), .div(div), .flip(osd_flip), .flip_latch(flip_latch),
	.h(h), .v(v), .scroll(scroll), .char_bank(char_bank),
	.rom_wr(rom_wr & (rom_addr >= 18'h16000)), .rom_addr(pic_addr[15:0]), .rom_data(rom_data),
	.text_a(vid_text_a), .text_q(vid_text_q), .back_a(vid_back_a), .back_q(vid_back_q),
	.obj_a(vid_obj_a), .obj_q(vid_obj_q),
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
