//============================================================================
//  Nasco MK-P101 / MK-P102 / ET-P103A: Android (1987), Himeshikibu (1989)
//
//  Two Z80, YM2203. The main program gets an interrupt at the vertical blanking,
//  the sound program an NMI with each sound number and the YM2203 timer interrupt.
//
//  clk is 48 MHz: 6 times the 8 MHz crystal of the CPU board and 4 times the
//  12 MHz crystal of the video board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             mcpu_clk,     // clk, only when the part has something to do
	input             scpu_clk,
	input             fm_clk,
	output            mcpu_go,
	output            scpu_go,
	output            fm_go,
`endif
	input             reset,
	input             pause,

	// 00000 main program (32 KB)  08000 its banks (2 x 32 KB)  18000 sound program (32 KB)
	// 20000 background (128 KB)  40000-DFFFF sprites, go to the SDRAM
	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1,        // low = pressed
	input       [7:0] in_p2,
	input       [7:0] in_sys,
	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input             turn,         // added: picture turned by 180 degrees

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            spr_line,
	output            spr_rd,
	output     [19:3] spr_a,
	output      [2:0] spr_len,
	input             spr_taken,
	input             spr_burst,
	input      [15:0] spr_q,

	output reg        frame,        // once a picture, not in a pause
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// A pause begins and ends at the end of a picture, so the program goes on at the same
// place of the picture and finds the interrupt at its usual time
reg       halt = 0;
wire      last_dot = ce_pix && v == 9'd191 && h == 9'd260;
always @(posedge clk) begin
	if (last_dot) halt <= pause;
	if (reset) halt <= 0;
	frame <= last_dot && !halt && !pause;
end

reg [4:0] count = 0;                // 0-23
reg       m_p = 0, m_n = 0, s_p = 0, s_n = 0, fm_cen = 0;
always @(posedge clk) begin
	if (!halt) count <= (count == 5'd23) ? 5'd0 : count + 1'd1;
	m_p    <= !halt && (count == 5'd0 || count == 5'd6 || count == 5'd12 || count == 5'd18);   // 8 MHz
	m_n    <= !halt && (count == 5'd3 || count == 5'd9 || count == 5'd15 || count == 5'd21);
	s_p    <= !halt && (count == 5'd0 || count == 5'd12);                                      // 4 MHz
	s_n    <= !halt && (count == 5'd6 || count == 5'd18);
	fm_cen <= !halt && count == 5'd0;                                                          // 2 MHz
end

reg [9:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (s_p && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// The simulation runs these parts' clocks only when they have something to do
`ifndef VERILATOR
wire mcpu_clk = clk, scpu_clk = clk, fm_clk = clk;
`else
assign mcpu_go = m_p | m_n | ~rst_n;
assign scpu_go = s_p | s_n | ~rst_n;
assign fm_go   = fm_cen | ~rst_n;
`endif

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
reg   [7:0] mdi;
wire        m_mreq_n, m_iorq_n, m_rd_n, m_wr_n, m_m1_n;
reg         m_int = 0;
T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(mcpu_clk), .CEN_p(m_p), .CEN_n(m_n),
	.WAIT_n(1'b1), .INT_n(~m_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// blanking to acknowledge
reg vb_old = 1;
always @(posedge clk) begin
	vb_old <= vb;
	if (vb & ~vb_old & ~halt) m_int <= 1;
	if (!m_iorq_n && !m_m1_n) m_int <= 0;
	if (!rst_n) m_int <= 0;
end

reg  mwr_old, iwr_old;
wire mwr    = ~m_mreq_n & ~m_wr_n;
wire iwr    = ~m_iorq_n & ~m_wr_n;
wire bus_wr = mwr & ~mwr_old;
wire io_wr  = iwr & ~iwr_old;
always @(posedge clk) begin mwr_old <= mwr; iwr_old <= iwr; end

wire sel_work = ma[15:13] == 3'b100;      // 8000-9FFF
wire sel_obj  = ma[15:11] == 5'b10100;    // A000-A7FF
wire sel_pal  = ma[15:11] == 5'b10101;    // A800-AFFF
wire sel_map  = ma[15:12] == 4'hB;        // B000-BFFF

// 00-03 and 04-07 are 8255 with fixed directions: inputs, and switches with
// port C as an output. Setting the mode clears port C.
reg  [7:0] ctrl, scroll_x0, scroll_x1, scroll_y, sound_code;
reg        sound_nmi = 0;
wire       flip = ctrl[4];
wire [7:0] one  = 8'd1 << mdo[3:1];
always @(posedge clk) begin
	if (s_p) sound_nmi <= 0;
	if (io_wr) case (ma[7:0])
		8'h06: ctrl <= mdo;
		8'h07: ctrl <= mdo[7] ? 8'd0 : mdo[0] ? ctrl | one : ctrl & ~one;
		8'h08: scroll_y  <= mdo;
		8'h09: scroll_x1 <= mdo;
		8'h0A: scroll_x0 <= mdo;
		8'h0B: begin sound_code <= mdo; sound_nmi <= 1; end
		default: ;
	endcase
	if (!rst_n) begin ctrl <= 0; scroll_x0 <= 0; scroll_x1 <= 0; scroll_y <= 0; sound_code <= 0; sound_nmi <= 0; end
end

wire  [7:0] rom_q, bank_q, work_q;
wire [31:0] obj_q, obj_vq;
wire [15:0] pal_q, pal_vq, map_q, map_vq;
wire  [6:0] obj_va;
wire [10:0] map_va;
wire  [9:0] pen;
dpram #(15) main_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:15] == 5'd0), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom_q)
);
// bit 2 of the port picks the ROM, bit 3 its half
wire [15:0] bank_wa = rom_addr[15:0] - 16'h8000;
dpram #(16) bank_rom
(
	.clk(clk), .a_addr(bank_wa), .a_din(rom_data), .a_we(rom_wr && (rom_addr[19:15] == 5'd1 || rom_addr[19:15] == 5'd2)), .a_dout(),
	.b_addr({ctrl[2], ctrl[3], ma[13:0]}), .b_dout(bank_q)
);
dpram #(13) work_ram
(
	.clk(clk), .a_addr(ma[12:0]), .a_din(mdo), .a_we(bus_wr & sel_work), .a_dout(work_q),
	.b_addr(13'd0), .b_dout()
);
genvar g;
generate
	for (g = 0; g < 4; g = g + 1) begin : objram
		dpram #(9) ram
		(
			.clk(clk), .a_addr(ma[10:2]), .a_din(mdo), .a_we(bus_wr & sel_obj & (ma[1:0] == g)), .a_dout(obj_q[g*8 +: 8]),
			.b_addr({2'b00, obj_va}), .b_dout(obj_vq[g*8 +: 8])
		);
	end
	for (g = 0; g < 2; g = g + 1) begin : wordram
		dpram #(10) pal
		(
			.clk(clk), .a_addr(ma[10:1]), .a_din(mdo), .a_we(bus_wr & sel_pal & (ma[0] == g)), .a_dout(pal_q[g*8 +: 8]),
			.b_addr(pen), .b_dout(pal_vq[g*8 +: 8])
		);
		dpram #(11) map
		(
			.clk(clk), .a_addr(ma[11:1]), .a_din(mdo), .a_we(bus_wr & sel_map & (ma[0] == g)), .a_dout(map_q[g*8 +: 8]),
			.b_addr(map_va), .b_dout(map_vq[g*8 +: 8])
		);
	end
endgenerate

reg [7:0] port_q;
always @(posedge clk) begin
	case (ma[7:0])
		8'h00:   port_q <= in_p1;
		8'h01:   port_q <= in_p2;
		8'h02:   port_q <= in_sys;
		8'h04:   port_q <= dsw1;
		8'h05:   port_q <= dsw2;
		8'h06:   port_q <= ctrl;
		default: port_q <= 8'hFF;
	endcase
	mdi <= !m_iorq_n ? (m_m1_n ? port_q : 8'hFF) :
	       !ma[15] ? rom_q : ma[14] ? bank_q : sel_work ? work_q :
	       sel_obj ? obj_q[ma[1:0]*8 +: 8] : sel_pal ? pal_q[ma[0]*8 +: 8] : map_q[ma[0]*8 +: 8];
end

// ---------------------------------------------------------------- picture

wire [16:0] tile_a;
wire  [7:0] tile_q;
dpram #(17) tile_rom
(
	.clk(clk), .a_addr(rom_addr[16:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:17] == 3'd1), .a_dout(),
	.b_addr(tile_a), .b_dout(tile_q)
);

video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .h(h), .v(v), .flip(flip), .turn(turn),
	.scroll_x({scroll_x1[0], scroll_x0}), .scroll_y(scroll_y),
	.map_a(map_va), .map_q(map_vq), .tile_a(tile_a), .tile_q(tile_q), .obj_a(obj_va), .obj_q(obj_vq),
	.rom_rd(spr_rd), .rom_a(spr_a), .rom_len(spr_len), .rom_taken(spr_taken), .rom_burst(spr_burst), .rom_q(spr_q),
	.line(spr_line), .pen(pen), .late()
);

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : {pal_vq[14:10], pal_vq[14:12], pal_vq[9:5], pal_vq[9:7], pal_vq[4:0], pal_vq[4:2]};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

wire [15:0] sa;
wire  [7:0] sdo;
reg   [7:0] sdi;
wire        s_mreq_n, s_iorq_n, s_rd_n, s_wr_n, s_m1_n, ym_irq_n;
T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(scpu_clk), .CEN_p(s_p), .CEN_n(s_n),
	.WAIT_n(1'b1), .INT_n(ym_irq_n), .NMI_n(~sound_nmi), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire       swr = ~s_mreq_n & ~s_wr_n;
wire [7:0] srom_q, sram_q;
dpram #(15) sound_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:15] == 5'd3), .a_dout(),
	.b_addr(sa[14:0]), .b_dout(srom_q)
);
dpram #(11) sound_ram
(
	.clk(clk), .a_addr(sa[10:0]), .a_din(sdo), .a_we(swr && sa[15:11] == 5'h1F), .a_dout(sram_q),
	.b_addr(11'd0), .b_dout()
);

wire               ym_n = s_iorq_n | ~s_m1_n | (sa[7:1] != 7'd0);
wire         [7:0] ym_q;
wire signed [15:0] fm;
wire         [9:0] psg;
jt03 ym
(
	.rst(~rst_n), .clk(fm_clk), .cen(fm_cen), .din(sdo), .addr(sa[0]), .cs_n(ym_n), .wr_n(s_wr_n), .dout(ym_q), .irq_n(ym_irq_n),
	.IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm), .psg_snd(psg), .snd(), .snd_sample(), .debug_view()
);

always @(posedge clk)
	sdi <= !s_iorq_n ? (!s_m1_n ? 8'hFF : (sa[7:1] == 7'd0) ? ym_q : (sa[7:0] == 8'h04) ? sound_code : 8'hFF) :
	       !sa[15] ? srom_q : (sa[15:11] == 5'h1F) ? sram_q : 8'h00;      // Android reads there, see README

// Balance of FM and square waves as in MAME. The amplifier is coupled through
// capacitors, so the level is centred slowly.
reg  signed [18:0] raw;
reg  signed [35:0] mean = 0;                                // about 10 Hz
wire signed [18:0] ac = raw - $signed(mean[33:15]);
always @(posedge clk) begin
	raw <= (fm >>> 1) + (fm >>> 2) + $signed({6'b000000, psg, 3'd0}) + $signed({9'd0, psg}) + $signed({10'd0, psg[9:1]});
	if (!rst_n) mean <= {{2{raw[18]}}, raw, 15'd0};
	else if (fm_cen) mean <= mean + ac;
	audio <= halt ? 16'd0 : (ac > 19'sd32767) ? 16'h7FFF : (ac < -19'sd32768) ? 16'h8000 : ac[15:0];
end

endmodule
