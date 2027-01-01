//============================================================================
//  The Deep / Run Deep (Wood Place 1987, board DE-0298-1)
//
//  Z80 at 6 MHz, i8751 at 8 MHz, R65C02 at 1.5 MHz, YM2203 at 3 MHz,
//  Data East BAC06 (background) and MXC06 (sprites).
//  The i8751 runs its own program: it reads the coins, switches the ROM banks,
//  turns the picture, and gives the Z80 a piece of its program at the start.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,          // 48 MHz
`ifdef VERILATOR
	input             z80_clk,      // clk, but only when the processor steps, for speed
	input             mcu_clk,
	input             snd_clk,
	input             z80_bus,      // clk, but only one clock before that
	input             mcu_bus,
	input             snd_bus,
	output      [5:0] steps,        // which of them come with the next clock
`endif
	input             reset,
	input             pause,

	// 00000 Z80, fixed (32 KB)   08000 65C02 (32 KB)   10000 Z80, banks (64 KB)
	// 20000 text (16 KB)         24000 i8751 (4 KB)    25000 colours fi-2, fi-3
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output     [15:0] bgrom_a,
	output            bgrom_rd,
	input             bgrom_ok,
	input      [31:0] bgrom_q,
	output     [15:0] objrom_a,
	output            objrom_rd,
	input             objrom_ok,
	input      [31:0] objrom_q,

	input       [7:0] p1,           // all inputs are 0 when pressed
	input       [7:0] p2,
	input       [2:0] coins,        // coin 2, coin 1, service
	input       [7:0] dsw1,
	input       [7:0] dsw2,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg        flip,

	output signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg rst_n = 0;
always @(posedge clk) rst_n <= ~reset;

reg [3:0] div = 0;
reg [2:0] mcu_div = 0;
reg       run = 0;
always @(posedge clk) begin
	div     <= div + 1'd1;
	mcu_div <= (mcu_div == 3'd5) ? 3'd0 : mcu_div + 1'd1;
	if (&div) run <= ~pause;
end
assign ce_pix = &div[2:0];
wire ce_z80_p = run & (div[2:0] == 3'd7);
wire ce_z80_n = run & (div[2:0] == 3'd3);
wire ce_mcu   = run & (mcu_div == 3'd5);
wire ce_snd   = run & (div[2:0] == 3'd5);
wire ce_ym    = run & (div == 4'd1);
`ifdef VERILATOR
assign steps = {div[2:0] == 3'd4 || div == 4'd0, mcu_div == 3'd4, div[1:0] == 2'd2, ce_snd | ce_ym, ce_mcu, ce_z80_p | ce_z80_n} | {6{reset | ~rst_n}};
`else
wire z80_clk = clk, mcu_clk = clk, snd_clk = clk, z80_bus = clk, mcu_bus = clk, snd_bus = clk;
`endif

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
wire line_start = ce_pix && (h == 9'd383);
wire vbl_start  = line_start && (v == 9'd247);

// ---------------------------------------------------------------- Z80

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         int_n = 1, nmi_n = 1, z_int_n = 1, z_nmi_n = 1;
always @(posedge z80_bus) begin z_int_n <= int_n; z_nmi_n <= nmi_n; end
T80pa z80
(
	.RESET_n(rst_n), .CLK(z80_clk), .CEN_p(ce_z80_p), .CEN_n(ce_z80_n),
	.WAIT_n(1'b1), .INT_n(z_int_n), .NMI_n(z_nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(a), .DI(cpu_di), .DO(cpu_do)
);

wire wr_now = ~mreq_n & ~wr_n;
wire rd_now = ~mreq_n & ~rd_n;
reg  wr_old = 0, rd_old = 0;
always @(posedge clk) {wr_old, rd_old} <= {wr_now, rd_now};
wire wr      = wr_now & ~wr_old;    // one clock
wire rd_done = ~rd_now & rd_old;    // one clock, right after a read
reg [15:0] a_old;
always @(posedge clk) a_old <= a;

wire sel_io  = (a[15:8] == 8'hE0);
wire wr_mcu  = wr & sel_io & (a[7:0] == 8'h00);
wire wr_nmi  = wr & sel_io & (a[7:0] == 8'h04);
wire wr_snd  = wr & sel_io & (a[7:0] == 8'h0C);
wire wr_dma  = wr & (a == 16'hE100);
wire wr_reg  = wr & (a[15:5] == 11'b1110_0010_000);
wire sel_obj = (a[15:10] == 6'b111001);
wire sel_txt = (a[15:11] == 5'b11101);
wire sel_bg  = (a[15:12] == 4'hF);
wire sel_ram = (a[15:13] == 3'b110);

wire rd_mcu_done  = rd_done & (a_old == 16'hE000);
wire rd_coin_done = rd_done & (a_old == 16'hE004);

// ---------------------------------------------------------------- i8751
// P0: coins. P1: 0 upright, 2-1 ROM bank. P2: data. P3 pulses, all low:
// 0 interrupts the Z80, 1 takes the interrupt from the Z80 back, 4 sets the
// coin flag, 6 takes the data for the Z80, 7 puts the data of the Z80 on P2.

wire  [7:0] mcu_p1, mcu_p2, mcu_p3;
reg   [7:0] to_mcu, from_mcu;
reg   [7:0] p3_old = 8'hFF;
reg         int0_n = 1, int1_n = 1, coin_flag = 0;
wire  [7:0] p3_fall = p3_old & ~mcu_p3;
reg         nmi_on = 0;
always @(posedge clk) begin
	p3_old <= mcu_p3;

	if (rd_mcu_done)  int_n <= 1;
	if (p3_fall[0])   int_n <= 0;
	if (p3_fall[6])   from_mcu <= mcu_p2;
	if (rd_coin_done) coin_flag <= 0;
	if (p3_fall[4])   coin_flag <= 1;
	if (wr_mcu) begin to_mcu <= cpu_do; int0_n <= 0; end
	// Held clear for as long as P3.1 is low, also against a new write. The
	// i8751 looks at the pin once per machine cycle and needs to see it high.
	// If a write could end that too early, it would never notice a request
	// again. Run Deep writes every 17.5 us at the start. The data isn't lost,
	// the i8751 reads it afterwards.
	if (~mcu_p3[1])   int0_n <= 1;

	if (vbl_start & nmi_on) nmi_n <= 0;
	if (wr_nmi) begin
		nmi_on <= (cpu_do != 0);
		if (cpu_do == 0) nmi_n <= 1;
	end
	// Half a picture after the NMI. The board's own line is not known, MAME
	// has the same distance.
	if (line_start) int1_n <= ~(v == 9'd102);

	if (reset) begin
		int_n <= 1; int0_n <= 1; int1_n <= 1; nmi_n <= 1; nmi_on <= 0; coin_flag <= 0; from_mcu <= 0; to_mcu <= 0; p3_old <= 8'hFF;
	end
end

wire [15:0] mcu_rom_a;
wire  [6:0] mcu_ram_a;
wire  [7:0] mcu_rom_q, mcu_ram_q, mcu_ram_d;
wire        mcu_ram_we;
reg         m_int0_n = 1, m_int1_n = 1;
reg   [2:0] m_coins;
reg   [7:0] m_p2;
always @(posedge mcu_bus) begin m_int0_n <= int0_n; m_int1_n <= int1_n; m_coins <= coins; m_p2 <= to_mcu; end
jt8051 mcu
(
	.rst(reset), .clk(mcu_clk), .cen(ce_mcu), .int0n(m_int0_n), .int1n(m_int1_n),
	.p0_i({4'hF, m_coins, &m_coins}), .p1_i(8'hFF), .p2_i(mcu_p3[7] ? 8'hFF : m_p2), .p2_driven(~mcu_p3[7]), .p3_i(8'hFF),
	.p0_o(), .p1_o(mcu_p1), .p2_o(mcu_p2), .p3_o(mcu_p3),
	.rom_data(mcu_rom_q), .rom_addr(mcu_rom_a),
	.ram_din(mcu_ram_q), .ram_dout(mcu_ram_d), .ram_addr(mcu_ram_a), .ram_we(mcu_ram_we),
	.x_din(8'hFF), .x_dout(), .x_addr(), .x_wr(), .x_acc()
);
// both are read one clock enable after the address, as inside the chip
mcu_memory mcu_memory
(
	.clk(clk), .step_clk(mcu_clk), .bus_clk(mcu_bus), .cen(ce_mcu), .reset(reset),
	.rom_a(mcu_rom_a[11:0]), .rom_q(mcu_rom_q), .ram_a(mcu_ram_a), .ram_d(mcu_ram_d), .ram_we(mcu_ram_we), .ram_q(mcu_ram_q),
	.dl_wr(rom_wr & (rom_addr[17:12] == 6'h24)), .dl_a(rom_addr[11:0]), .dl_d(rom_data)
);
always @(posedge clk) flip <= ~mcu_p1[0];

// ---------------------------------------------------------------- memory

wire  [7:0] fix_q, bank_q, ram_q, txt_q, bg_q, obj_ql, obj_qh;
wire [11:0] bg_va;
wire [10:0] txt_va;
wire  [7:0] bg_vq, txt_vq;
sdpram #(15) rom_fix  (.clk(clk), .we(rom_wr & (rom_addr[17:15] == 3'd0)), .wa(rom_addr[14:0]), .wd(rom_data), .ra(a[14:0]), .rd(fix_q));
sdpram #(16) rom_bank (.clk(clk), .we(rom_wr & (rom_addr[17:16] == 2'd1)), .wa(rom_addr[15:0]), .wd(rom_data), .ra({mcu_p1[2:1], a[13:0]}), .rd(bank_q));
dpram #(13) ram (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_ram), .a_dout(ram_q), .b_addr(13'd0), .b_dout());
dpram #(11) txt (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(wr & sel_txt), .a_dout(txt_q), .b_addr(txt_va), .b_dout(txt_vq));
dpram #(12) bg  (.clk(clk), .a_addr(a[11:0]), .a_din(cpu_do), .a_we(wr & sel_bg),  .a_dout(bg_q),  .b_addr(bg_va),  .b_dout(bg_vq));

// The program writes 1 to E100 as the first thing in every NMI. Data East's
// other boards with an MXC06 have such a register to copy the sprite memory
// into the one that is shown, so it is taken for that here.
reg  [9:0] dma = '1;                // 512 words, then stopped
reg        dma_we = 0;
reg  [8:0] dma_wa;
wire [7:0] obj_cl, obj_ch;
dpram #(9) obj_l (.clk(clk), .a_addr(a[9:1]), .a_din(cpu_do), .a_we(wr & sel_obj & ~a[0]), .a_dout(obj_ql), .b_addr(dma[8:0]), .b_dout(obj_cl));
dpram #(9) obj_h (.clk(clk), .a_addr(a[9:1]), .a_din(cpu_do), .a_we(wr & sel_obj &  a[0]), .a_dout(obj_qh), .b_addr(dma[8:0]), .b_dout(obj_ch));
always @(posedge clk) begin
	dma_we <= ~dma[9];
	dma_wa <= dma[8:0];
	if (~dma[9]) dma <= dma + 1'd1;
	if (wr_dma) dma <= 0;
	if (reset) dma <= '1;
end
wire  [8:0] obj_va;
wire [15:0] obj_vq;
sdpram #(9, 16) obj_shown (.clk(clk), .we(dma_we), .wa(dma_wa), .wd({obj_ch, obj_cl}), .ra(obj_va), .rd(obj_vq));

wire [7:0] io_q = (a[7:0] == 8'h00) ? from_mcu : (a[7:0] == 8'h04) ? {7'd0, coin_flag} : (a[7:0] == 8'h08) ? p1 : (a[7:0] == 8'h09) ? p2 :
                  (a[7:0] == 8'h0A) ? dsw1 : (a[7:0] == 8'h0B) ? dsw2 : 8'hFF;
always @(posedge z80_bus)
	cpu_di <= ~iorq_n ? 8'hFF : ~a[15] ? fix_q : ~a[14] ? bank_q : sel_ram ? ram_q : sel_obj ? (a[0] ? obj_qh : obj_ql) :
	          sel_txt ? txt_q : sel_bg ? bg_q : sel_io ? io_q : 8'hFF;

// ---------------------------------------------------------------- picture

reg odd_frame = 0;
always @(posedge clk) if (vbl_start & run) odd_frame <= ~odd_frame;

wire [23:0] colour;
video video
(
	.clk(clk), .reset(reset), .ce_pix(ce_pix), .div(div[2:0]), .h(h), .v(v), .flip(flip), .odd_frame(odd_frame),
	.reg_wr(wr_reg), .reg_a(a[4:0]), .reg_d(cpu_do),
	.bg_a(bg_va), .bg_q(bg_vq), .obj_a(obj_va), .obj_q(obj_vq), .text_a(txt_va), .text_q(txt_vq),
	.bgrom_a(bgrom_a), .bgrom_rd(bgrom_rd), .bgrom_ok(bgrom_ok), .bgrom_q(bgrom_q),
	.objrom_a(objrom_a), .objrom_rd(objrom_rd), .objrom_ok(objrom_ok), .objrom_q(objrom_q),
	.text_wr(rom_wr & (rom_addr[17:14] == 4'h8)), .prom_wr(rom_wr & (rom_addr[17:10] == 8'h94)), .dl_a(rom_addr[13:0]), .dl_d(rom_data),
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

wire signed [15:0] snd;
sound_board sound_board
(
	.clk(clk), .step_clk(snd_clk), .bus_clk(snd_bus), .reset(reset), .ce_cpu(ce_snd), .ce_ym(ce_ym), .code_wr(wr_snd), .code(cpu_do),
	.rom_wr(rom_wr & (rom_addr[17:15] == 3'd1)), .dl_a(rom_addr[14:0]), .dl_d(rom_data), .audio(snd)
);
assign audio = run ? snd : 16'd0;

endmodule

// The i8751's own memories: 4 KB program, 128 bytes RAM
module mcu_memory
(
	input             clk,
	input             step_clk,     // the same, see board.sv
	input             bus_clk,
	input             cen,
	input             reset,
	input      [11:0] rom_a,
	output reg  [7:0] rom_q,
	input       [6:0] ram_a,
	input       [7:0] ram_d,
	input             ram_we,
	output reg  [7:0] ram_q,
	input             dl_wr,
	input      [11:0] dl_a,
	input       [7:0] dl_d
);

reg  [7:0] rom[0:4095];
reg [11:0] rom_ar;
always @(posedge clk) if (dl_wr) rom[dl_a] <= dl_d;
always @(posedge bus_clk) rom_ar <= rom_a;
always @(posedge step_clk) if (cen) rom_q <= rom[rom_ar];

reg  [7:0] ram[0:127];
reg  [6:0] clear = 0;
wire [6:0] ra = reset ? clear : ram_a;
always @(posedge step_clk) begin
	if (reset) clear <= clear + 1'd1;
	if (reset | (cen & ram_we)) ram[ra] <= reset ? 8'd0 : ram_d;
	if (cen) ram_q <= ram[ra];
end

endmodule
