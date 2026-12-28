//============================================================================
//  Gomoku Narabe Renju (Nichibutsu, 1981)
//
//  Z80 at 1.536 MHz, characters over a board made by PROMs, four voices.
//
//  0000-47FF ROM           6000-601F sound, what is added
//  4800-4FFF RAM           6800-681F sound, phase and volume
//  5000-53FF characters    7000-7007 latch, data bit 1
//  5400-57FF colours       7800-7807 read: inputs, one bit of each port
//  5800-58FF stones        7800      write: watchdog (not made)
//
//  Latch: 0 interrupt on  1 picture turned  2 board off  6 sound on  7 sample ready
//
//  Bit 3 of 7800 must read 0 while a sample plays: at 1 the program gives voice 3
//  another speed (command F7 of its tunes), which stops the samples. MAME has 1
//  there, and plays the samples with numbers of its own.
//
//  clk is 49.152 MHz, 8 times the dot clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             m_clk,        // clk, but only when m_step is high, or in reset
	output            m_step_o,
`endif
	input             reset,
	input             pause,
	input             as_mame,      // simulation only: 60 Hz, interrupt, sound and unturned picture of MAME

	// 0000 program (18 KB)  5000 characters  6000 sound
	// 7000 PROMs 8N 7P 7R (256 each)  7300 1M 1L (32 each)
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] in0,
	input       [7:0] in1,

	input             osd_flip,
	input             slow_lines,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

`ifdef VERILATOR
localparam [4:0] STEP = 5'd4;       // the simulation has a quarter of the clocks
`else
localparam [4:0] STEP = 5'd1;
wire m_clk = clk;
`endif
localparam [4:0] LAST = 5'd0 - STEP;

reg [4:0] div = 0;
always @(posedge clk) div <= div + STEP;
assign ce_pix = (div[2:0] == LAST[2:0]);

reg  run = 0;
wire cen_p  = run & (div == LAST);
wire cen_n  = run & (div == {1'b0, LAST[3:0]});
wire s_step = (div[3:0] == LAST[3:0]);

wire [8:0] h, v;
wire       hb, vb, hs, vs, vbl, take_over;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .slow(slow_lines), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .vbl_start(vbl), .take_over(take_over), .hsync(hs), .vsync(vs)
);
wire vbl_start = ce_pix & vbl;

reg [5:0] rst_cnt = 0;
wire      rst_n = &rst_cnt;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (ce_pix && !rst_n) rst_cnt <= rst_cnt + 1'd1;
end

// A pause lasts whole pictures, from the end of line 100 to the end of line 100,
// so the processor meets the picture afterwards as if there had been none.
always @(posedge clk) begin
	if (!rst_n) run <= 1;
	else if (ce_pix & take_over) run <= ~pause;
end
`ifdef VERILATOR
assign m_step_o = cen_p | cen_n | ~rst_n;
`endif

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        m1_n, mreq_n, iorq_n, wr_n;
reg         irq = 0;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(m_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(din), .DO(dout),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire wr_now = ~mreq_n & ~wr_n;
reg  wr_old = 0;
always @(posedge clk) wr_old <= wr_now;
wire wr = wr_now & ~wr_old & rst_n;

wire cs_ram   = (a[15:11] == 5'b01001);
wire cs_tile  = (a[15:10] == 6'b010100);
wire cs_attr  = (a[15:10] == 6'b010101);
wire cs_cell  = (a[15:8]  == 8'h58);
wire cs_add   = (a[15:11] == 5'b01100);
wire cs_phase = (a[15:11] == 5'b01101);
wire cs_latch = (a[15:11] == 5'b01110);
wire cs_in    = (a[15:11] == 5'b01111);

reg [7:0] latch = 0;
always @(posedge clk) begin
	if (!rst_n) latch <= 0;
	else if (wr & cs_latch) latch[a[2:0]] <= dout[1];
end

always @(posedge clk) begin
	if (vbl_start & run) irq <= 1;
	if (as_mame ? (~m1_n & ~iorq_n) : ~latch[0]) irq <= 0;
	if (!rst_n) irq <= 0;
end

// ---------------------------------------------------------------- memory

wire [7:0] rom_q, ram_q, tile_q, attr_q, cell_q;
wire [9:0] tile_addr;
wire [7:0] tile_code, tile_attr, cell_addr, cell_data;

dpram #(15, 8, 18432) main_rom (.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr && (rom_addr < 15'h4800)), .a_dout(), .b_addr(a[14:0]), .b_dout(rom_q));
dpram #(11, 8) main_ram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(wr & cs_ram),  .a_dout(ram_q),  .b_addr(11'd0),    .b_dout());
dpram #(10, 8) tile_ram (.clk(clk), .a_addr(a[9:0]),  .a_din(dout), .a_we(wr & cs_tile), .a_dout(tile_q), .b_addr(tile_addr), .b_dout(tile_code));
dpram #(10, 8) attr_ram (.clk(clk), .a_addr(a[9:0]),  .a_din(dout), .a_we(wr & cs_attr), .a_dout(attr_q), .b_addr(tile_addr), .b_dout(tile_attr));
dpram #(8,  8) cell_ram (.clk(clk), .a_addr(a[7:0]),  .a_din(dout), .a_we(wr & cs_cell), .a_dout(cell_q), .b_addr(cell_addr), .b_dout(cell_data));

always @(*) begin
	din = 8'h00;
	if (a < 16'h4800) din = rom_q;
	if (cs_ram)       din = ram_q;
	if (cs_tile)      din = tile_q;
	if (cs_attr)      din = attr_q;
	if (cs_cell)      din = cell_q;
	if (cs_in)        din = {4'b1111, as_mame, dsw[a[2:0]], in1[a[2:0]], in0[a[2:0]]};
	if (~iorq_n)      din = 8'hFF;
end

// ---------------------------------------------------------------- picture and sound

video video
(
	.clk(clk), .ce_pix(ce_pix), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.h(h), .v(v), .hb(hb), .vb(vb), .hs(hs), .vs(vs),
	.flip(osd_flip ^ (latch[1] & ~as_mame)), .board_on(~latch[2]),
	.tile_addr(tile_addr), .tile_code(tile_code), .tile_attr(tile_attr), .cell_addr(cell_addr), .cell_data(cell_data),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

wire signed [15:0] voices;
sound sound
(
	.clk(clk), .step(s_step & run), .reset(~rst_n), .as_mame(as_mame),
	.rom_wr(rom_wr && (rom_addr[14:12] == 3'd6)), .rom_addr(rom_addr[11:0]), .rom_data(rom_data),
	.wr_add(wr & cs_add), .wr_phase(wr & cs_phase), .addr(a[4:0]), .data(dout[3:0]),
	.enable(latch[6]), .arm_n(latch[7]), .audio(voices)
);
assign audio = run ? voices : 16'sd0;

endmodule
