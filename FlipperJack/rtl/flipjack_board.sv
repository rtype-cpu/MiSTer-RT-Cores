//============================================================================
//  Flipper Jack board (Jackson, 1983)
//
//  Two Z80 at 4 MHz, two AY-3-8910 at 2 MHz, 8255, HD6845S.
//  clk is 24 MHz: 4 times the dot clock, 6 times the CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module flipjack_board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // only the clocks in which the processors move, to be faster
	output      [3:0] count_o,
	input             mame_colours,
`endif
	input             reset,
	input             pause,

	// 00000 program (3, 1, 2, 4)  08000 sound  0A000 characters
	// 0C000 table (b, r, g)       12000 colour PROM
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] p1,           // active low
	input       [7:0] p2,
	input             coin,

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

wire [8:0] h;
wire [7:0] v;
reg  [1:0] pix = 0;
always @(posedge clk) pix <= pix + 1'd1;
assign ce_pix = &pix;

// Pause stops the processors, the sound and their clock at the end of the picture and
// starts them at the same dot of a later one, so the game goes on as without it.
reg run = 1;
always @(posedge clk) begin
	if (ce_pix && h == 9'd391 && v == 8'd191) run <= ~pause;
	if (reset) run <= 1;
end

reg [3:0] count = 0;
always @(posedge clk) if (run) count <= (count == 4'd11) ? 4'd0 : count + 1'd1;
`ifdef VERILATOR
assign count_o = count;
`else
wire cpu_clk = clk;
`endif

wire cen_p  = (count == 4'd5 || count == 4'd11) & run;
wire cen_n  = (count == 4'd2 || count == 4'd8) & run;
wire ay_cen = (count == 4'd11) & run;

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (count == 4'd11 && run && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// ---------------------------------------------------------------- main processor

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, wr_n;
reg         irq = 0;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(~coin), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock per write
wire wr_level  = ~mreq_n & ~wr_n;
wire iow_level = ~iorq_n & ~wr_n;
reg  wr_old = 0, iow_old = 0;
always @(posedge clk) {wr_old, iow_old} <= {wr_level, iow_level};
wire wr  = wr_level & ~wr_old;
wire iow = iow_level & ~iow_old;

//   0000-1FFF program 3          6800-6803 8255: player 1, player 2, port C, control
//   2000-3FFF program 1 or 2     7000 sound command   7010-7011 CRTC   7020 switches
//   4000-5FFF work RAM           7800 bit 0 not turned, bit 1 table, bit 2 picture memory
//   6000-67FF work RAM           8000-9FFF program 4  A000 colours  C000 characters
//                                E000-FFFF picture memory
wire sel_work = a[15:13] == 3'b010;
wire sel_ram  = a[15:11] == 5'b01100;
wire sel_ppi  = a[15:2]  == 14'h1A00;
wire sel_snd  = a == 16'h7000;
wire sel_crtc = a[15:1]  == 15'h3808;
wire sel_dsw  = a == 16'h7020;
wire sel_reg  = a == 16'h7800;
wire sel_col  = a[15:13] == 3'b101;
wire sel_code = a[15:13] == 3'b110;
wire sel_dots = a[15:13] == 3'b111;

reg  [2:0] layer = 0;
reg  [2:0] bank = 0;          // 1:0 characters, 2 program
reg  [7:0] latch = 0;
reg  [3:0] ppi_c = 0;         // bits 6 and 5 give pulses for a payout, not connected here
reg  [3:0] crtc_a = 0;
reg  [6:0] crtc_rows = 7'd0;  // R6: 0 blanks the picture
reg  [6:0] crtc_vs = 7'd25;   // R7
reg [13:0] crtc_start = 14'h100;

always @(posedge clk) begin
	if (wr && sel_reg) layer <= cpu_do[2:0];
	if (wr && sel_snd) latch <= cpu_do;
	if (wr && sel_ppi && a[1:0] == 2'd2) ppi_c <= cpu_do[7:4];
	if (iow && &a[7:0]) bank <= cpu_do[2:0];
	if (wr && sel_crtc) begin
		if (!a[0]) crtc_a <= cpu_do[3:0];
		else case (crtc_a)
			4'd6:  crtc_rows <= cpu_do[6:0];
			4'd7:  crtc_vs   <= cpu_do[6:0];
			4'd12: crtc_start[13:8] <= cpu_do[5:0];
			4'd13: crtc_start[7:0]  <= cpu_do;
			default: ;
		endcase
	end
	if (!rst_n) begin layer <= 0; bank <= 0; latch <= 0; ppi_c <= 0; crtc_rows <= 0; crtc_vs <= 7'd25; end
end

// The CRTC's vertical pulse (6 lines) interrupts both processors.
reg        vpulse = 0, vpulse_old = 0;
reg  [2:0] vcount = 0;
wire [7:0] v_next = v + 1'd1;
always @(posedge clk) begin
	if (ce_pix && h == 9'd391) begin
		if (v_next[2:0] == 3'd0 && {2'd0, v_next[7:3]} == crtc_vs) begin vpulse <= 1; vcount <= 0; end
		else if (vpulse) begin
			vcount <= vcount + 1'd1;
			if (vcount == 3'd5) vpulse <= 0;
		end
	end
	vpulse_old <= vpulse;

	if (vpulse & ~vpulse_old & run) irq <= 1;
	if ((~m1_n & ~iorq_n) | ~rst_n) irq <= 0;       // held until the processor takes it
end

// ---------------------------------------------------------------- sound processor

wire [15:0] sa;
wire  [7:0] snd_do;
reg   [7:0] snd_di;
wire        smreq_n, siorq_n, srd_n, swr_n;
reg         snmi = 0, sirq = 0;

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(~sirq), .NMI_n(~snmi), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(smreq_n), .IORQ_n(siorq_n), .RD_n(srd_n), .WR_n(swr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(snd_di), .DO(snd_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire swr_level = ~smreq_n & ~swr_n;
reg  swr_old = 0;
always @(posedge clk) swr_old <= swr_level;
wire swr = swr_level & ~swr_old;
wire srd = ~smreq_n & ~srd_n;

always @(posedge clk) begin
	if (~siorq_n & ~swr_n & (sa[7:0] == 8'd0)) {snmi, sirq} <= 0;
	if (vpulse & ~vpulse_old & run) snmi <= 1;
	if (wr && sel_snd && cpu_do[7]) sirq <= 1;
	if (!rst_n) {snmi, sirq} <= 0;
end

//   0000-1FFF program   2000-27FF RAM   4000 / 6000 AY 2 data / address   8000 / A000 AY 1
wire ay1_data = sa[15:13] == 3'b100, ay1_addr = sa[15:13] == 3'b101;
wire ay2_data = sa[15:13] == 3'b010, ay2_addr = sa[15:13] == 3'b011;
wire [7:0] ay1_do, ay2_do;
wire [9:0] ay1_sound, ay2_sound;

// AY-3-8910: 16 levels with a load of 1 kOhm, 16 envelope steps restarted by R13, a period of 0 counts as 1
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(swr & (ay1_data | ay1_addr)), .bc1((swr & ay1_addr) | (srd & ay1_data)), .din(snd_do),
	.sel(1'b1), .dout(ay1_do), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(latch), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(swr & (ay2_data | ay2_addr)), .bc1((swr & ay2_addr) | (srd & ay2_data)), .din(snd_do),
	.sel(1'b1), .dout(ay2_do), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The level is centred slowly, as behind a capacitor: 4.9 Hz, far below the lowest note.
wire signed [16:0] raw = $signed({1'b0, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 5'd0});
reg  signed [32:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[32:16]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = !run ? 16'd0 : (ac > 17'sd32767) ? 16'h7FFF : (ac < -17'sd32768) ? 16'h8000 : ac[15:0];

// ---------------------------------------------------------------- memories

wire  [7:0] rom_q, work_q, ram_q, col_q, code_q, dots_q, srom_q, sram_q;
wire  [7:0] vid_code, vid_col, vid_dots, vid_tile, vid_b, vid_r, vid_g, vid_prom;
wire [12:0] vid_a, tile_a;
wire [14:0] rom_a = a[15] ? {2'b11, a[12:0]} : !a[13] ? {2'b00, a[12:0]} : bank[2] ? {2'b10, a[12:0]} : {2'b01, a[12:0]};

wire [3:0] rom_page = rom_addr[16:13];
`define ROM(NAME, PAGE, ADDR, Q) dpram #(13) NAME (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr && rom_page == PAGE), .a_dout(), .b_addr(ADDR), .b_dout(Q));
dpram #(15) rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_page < 4'd4), .a_dout(),
	.b_addr(rom_a), .b_dout(rom_q)
);
`ROM(sound_rom, 4'd4, sa[12:0], srom_q)
`ROM(tile_rom,  4'd5, tile_a, vid_tile)
`ROM(table_b,   4'd6, vid_a, vid_b)
`ROM(table_r,   4'd7, vid_a, vid_r)
`ROM(table_g,   4'd8, vid_a, vid_g)
dpram #(8) colour_prom
(
	.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(rom_wr && rom_page == 4'd9), .a_dout(),
	.b_addr(vid_col), .b_dout(vid_prom)
);

wire [12:0] vid_ca = {vid_a[12:8], 3'd0, vid_a[4:0]};
dpram #(13) work  (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_work), .a_dout(work_q), .b_addr(13'd0),  .b_dout());
dpram #(11) ram   (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(wr & sel_ram),  .a_dout(ram_q),  .b_addr(11'd0),  .b_dout());
dpram #(13) cram  (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_col),  .a_dout(col_q),  .b_addr(vid_ca), .b_dout(vid_col));
dpram #(13) vram  (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_code), .a_dout(code_q), .b_addr(vid_ca), .b_dout(vid_code));
dpram #(13) fbram (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_dots), .a_dout(dots_q), .b_addr(vid_a),  .b_dout(vid_dots));
dpram #(11) sram  (.clk(clk), .a_addr(sa[10:0]), .a_din(snd_do), .a_we(swr && sa[15:11] == 5'b00100), .a_dout(sram_q), .b_addr(11'd0), .b_dout());

always @(posedge clk) begin
	if      (a[15:14] == 2'b00)   cpu_di <= rom_q;
	else if (a[15:13] == 3'b100)  cpu_di <= rom_q;
	else if (sel_work) cpu_di <= work_q;
	else if (sel_ram)  cpu_di <= ram_q;
	else if (sel_col)  cpu_di <= col_q;
	else if (sel_code) cpu_di <= code_q;
	else if (sel_dots) cpu_di <= dots_q;
	else if (sel_dsw)  cpu_di <= dsw;
	else if (sel_ppi)  cpu_di <= (a[1:0] == 2'd0) ? p1 : (a[1:0] == 2'd1) ? p2 : {ppi_c, 4'hF};
	else cpu_di <= 8'h00;

	if      (sa[15:13] == 3'b000)    snd_di <= srom_q;
	else if (sa[15:11] == 5'b00100)  snd_di <= sram_q;
	else if (ay1_data)               snd_di <= ay1_do;
	else if (ay2_data)               snd_di <= ay2_do;
	else snd_di <= 8'h00;
end

// ---------------------------------------------------------------- picture

video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v),
	.start(crtc_start), .rows(crtc_rows), .flip(~layer[0]), .table_on(layer[1]), .dots_on(layer[2]),
	.bank(bank[1:0]), .osd_flip(osd_flip),
`ifdef VERILATOR
	.mame_colours(mame_colours),
`endif
	.addr(vid_a), .table_b(vid_b), .table_r(vid_r), .table_g(vid_g), .dots(vid_dots),
	.code(vid_code), .colour(vid_col), .tile_addr(tile_a), .tile(vid_tile), .prom(vid_prom[2:0]),
	.rgb(rgb)
);

always @(posedge clk) if (ce_pix) begin
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

endmodule
