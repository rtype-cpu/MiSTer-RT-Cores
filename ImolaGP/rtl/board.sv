//============================================================================
//  Imola Grand Prix (R. Bacchilega, Bologna, about 1981-1983)
//
//  Two Z80, an 8255, an AY-3-8910 and two pictures in dynamic memory. Built
//  from the two programs, photos of a board and the description in MAME.
//
//  clk is 48 MHz, three times the crystal of the board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             c_clk, d_clk, f_clk, s_clk, cx_clk, dx_clk,     // the same clock, given only when it matters (faster simulation)
	output            c_step, d_step, cx_step, dx_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,        // for the comparison only: MAME's picture rate
	input             mame_night,     // and what it does in the night stage

	input             rom_wr,
	input      [14:0] rom_addr,       // 0000 first program, 2000 second program
	input       [7:0] rom_data,

	input             old_set,        // set 2: other wiring of the inputs
	input       [7:0] dsw_a, dsw_b,
	input       [3:0] steer_code,
	input             steer_nmi,
	input       [1:0] pedal_code,
	input             gear,           // 1 high
	input             coin1, coin2,

	input             panel_on, flip,
	input       [3:0] h_adj, v_adj,

	output            game_on,        // 0 while the game stands still (pause)
	output            frame_tick,     // once a picture, not while it stands still
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

`ifndef VERILATOR
wire c_clk = clk, d_clk = clk, f_clk = clk, s_clk = clk;
`endif

// ---------------------------------------------------------------- clocks

reg  [5:0] div = 0;
reg        run = 1;
always @(posedge clk) begin
	div <= (div == 6'd47) ? 6'd0 : div + 1'd1;
	if (reset & as_mame) div <= 0;
end
// 3 MHz and 4 MHz
wire main_p = run && (div == 6'd0 || div == 6'd16 || div == 6'd32);
wire main_n = run && (div == 6'd8 || div == 6'd24 || div == 6'd40);
wire draw_p = run && (div == 6'd0 || div == 6'd12 || div == 6'd24 || div == 6'd36);
wire draw_n = run && (div == 6'd6 || div == 6'd18 || div == 6'd30 || div == 6'd42);
wire ay_ce  = run && (div == 6'd3 || div == 6'd27);

`ifdef VERILATOR
assign c_step = main_p | main_n | ~rst_n;
assign d_step = draw_p | draw_n | ~rst_n;
assign cx_step = (div[2:0] == 3'd7) | ~rst_n;                // the clock before
assign dx_step = (div % 6'd6 == 6'd5) | ~rst_n;
`endif

wire       vb, line_start;
wire [7:0] v;
wire       vb_start = line_start && (v == 0);
assign     game_on    = vb_start ? ~pause : run;
assign     frame_tick = vb_start & ~pause;

// the game stops and goes on where a picture ends
always @(posedge clk) begin
	if (vb_start) run <= ~pause;
	if (reset) run <= 1;
end

reg  [7:0] rst_cnt = 0;
wire       rst_n = &rst_cnt;
always @(posedge clk) begin
	if (~rst_n) rst_cnt <= rst_cnt + 1'd1;
	if (reset) rst_cnt <= as_mame ? 8'hFE : 8'd0;
end

// ---------------------------------------------------------------- first processor: the game

wire [15:0] ma;
wire  [7:0] mdo;
reg   [7:0] mdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
reg         m_irq = 0;

// what the processor sees. In the simulation it is taken only when needed
`ifdef VERILATOR
reg  cx_rst_n = 0, cx_irq = 0, cx_nmi = 0;
reg  [7:0] cx_di = 0;
always @(posedge cx_clk) {cx_rst_n, cx_irq, cx_nmi, cx_di} <= {rst_n, m_irq, steer_nmi, mdi};
`else
wire cx_rst_n = rst_n, cx_irq = m_irq, cx_nmi = steer_nmi;
wire [7:0] cx_di = mdi;
`endif

T80pa main_cpu
(
	.RESET_n(cx_rst_n), .CLK(c_clk), .CEN_p(main_p), .CEN_n(main_n),
	.WAIT_n(1'b1), .INT_n(~cx_irq), .NMI_n(~cx_nmi), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(cx_di), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire m_wr_now = ~m_mreq_n & ~m_wr_n;
reg  m_wr_old = 0;
always @(posedge clk) m_wr_old <= m_wr_now;
wire m_wr = m_wr_now & ~m_wr_old;

// any port read by the first processor interrupts the second one: two bytes are ready
wire give = ~m_iorq_n & ~m_rd_n & m_m1_n;

reg [7:0] latch0 = 0, latch1 = 0;

wire [7:0] m_rom_q, m_ram_q;
dpram #(13) main_rom (.clk(clk), .we(rom_wr && rom_addr[14:13] == 2'd0), .wr_addr(rom_addr[12:0]), .wr_data(rom_data), .rd_addr(ma[12:0]), .rd_data(m_rom_q));
dpram #(10) main_ram (.clk(clk), .we(m_wr && ma[15:11] == 5'b00100), .wr_addr(ma[9:0]), .wr_data(mdo), .rd_addr(ma[9:0]), .rd_data(m_ram_q));

always @(posedge clk) begin
	if (m_wr && ma[15:11] == 5'b01000) latch0 <= mdo;      // 47FF
	if (m_wr && ma[15:11] == 5'b01001) latch1 <= mdo;      // 4800
end

// ---------------------------------------------------------------- 8255: port A and the lower half of C are inputs

wire [2:0] pedal_gear = {gear, pedal_code};
wire [7:0] pa = old_set ? {3'b111, ~coin2, ~coin1, pedal_gear} : {1'b1, ~coin2, ~coin1, 1'b1, steer_code};
wire [3:0] pc = old_set ? steer_code : {1'b1, pedal_gear};
reg  [7:0] pb_o = 0;
reg  [3:0] pc_o = 0;
always @(posedge clk) begin
	if (m_wr && ma[15:11] == 5'b00101) case (ma[1:0])
		2'd1: pb_o <= mdo;
		2'd2: pc_o <= mdo[7:4];
		2'd3: if (mdo[7]) {pb_o, pc_o} <= 0; else if (mdo[3]) pc_o[mdo[2:1]] <= mdo[0];
		default: ;
	endcase
	if (~rst_n) {pb_o, pc_o} <= 0;
end

// ---------------------------------------------------------------- AY-3-8910

// address at 3000 (and 37F0), data at 3800 (and 3810)
wire ay_aw = m_wr && ma[15:11] == 5'b00110;
wire ay_dw = m_wr && ma[15:11] == 5'b00111;

// what the program reads back; port A is the scroll, port B only a counter of the program
reg  [3:0] ay_addr = 0;
reg  [7:0] ay_reg[0:15];
always @(posedge clk) begin
	if (ay_aw) ay_addr <= mdo[3:0];
	if (ay_dw) ay_reg[ay_addr] <= mdo;
	if (~rst_n) for (int i = 0; i < 16; i++) ay_reg[i] <= 0;
end

reg  ay_bdir = 0, ay_bc1 = 0;
reg  [7:0] ay_din = 0;
always @(posedge clk) {ay_bdir, ay_bc1, ay_din} <= {ay_aw | ay_dw, ay_aw, mdo};

wire [9:0] psg;
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay      // levels of an AY-3-8910 with 1 kOhm loads (not known for this board)
(
	.rst_n(rst_n), .clk(s_clk), .clk_en(ay_ce), .bdir(ay_bdir), .bc1(ay_bc1), .din(ay_din), .sel(1'b1),
	.dout(), .sound(psg), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// the amplifier is behind a capacitor: remove the constant part (about 2.5 Hz)
wire signed [16:0] mix = {2'b00, psg, 5'b00000};
reg  signed [32:0] dc = 0;
wire signed [17:0] ac = {mix[16], mix} - {dc[32], dc[32:16]};
reg  [7:0] adiv = 0;
always @(posedge clk) begin
	adiv <= adiv + 1'd1;
	if (adiv == 0 && run) begin
		dc    <= dc + {{13{ac[17]}}, ac, 2'd0};
		audio <= ac > 18'sd32767 ? 16'sh7FFF : ac < -18'sd32768 ? 16'sh8000 : ac[15:0];
	end
	if (!run) audio <= 0;
end

// ---------------------------------------------------------------- displays: 5 rows of 6 digits at 5000

reg [119:0] digits = 0;
wire  [4:0] digit_n = {2'b00, ma[2:0]} + {ma[5:3], 2'b00} + {1'b0, ma[5:3], 1'b0};
always @(posedge clk)
	if (m_wr && ma[15:11] == 5'b01010 && ma[5:3] < 3'd5 && ma[2:0] < 3'd6) digits[{digit_n, 2'b00} +: 4] <= mdo[3:0];

// ---------------------------------------------------------------- what the first processor reads

always @(*) begin
	mdi = 8'h00;
	if (~m_iorq_n) mdi = m_m1_n ? 8'h00 : 8'hFF;
	else casez (ma[15:11])
		5'b000??: mdi = m_rom_q;
		5'b00100: mdi = m_ram_q;
		5'b00101: case (ma[1:0])
			2'd0: mdi = pa;
			2'd1: mdi = pb_o;
			2'd2: mdi = {pc_o, pc};
			default: mdi = 8'hFF;
		endcase
		5'b00111: mdi = ay_reg[ay_addr];
		5'b01000: mdi = dsw_a;                             // 4000
		5'b01011, 5'b01100: mdi = dsw_b;                   // 5800, in set 2 6000
		default: ;
	endcase
end

// ---------------------------------------------------------------- second processor: draws

wire [15:0] da;
wire  [7:0] ddo;
reg   [7:0] ddi;
wire        d_m1_n, d_mreq_n, d_iorq_n, d_rd_n, d_wr_n;
reg         d_irq = 0;

// what the processor sees. In the simulation it is taken only when needed
`ifdef VERILATOR
reg  dx_rst_n = 0, dx_irq = 0, dx_nmi = 0;
reg  [7:0] dx_di = 0;
always @(posedge dx_clk) {dx_rst_n, dx_irq, dx_nmi, dx_di} <= {rst_n, d_irq, give, ddi};
`else
wire dx_rst_n = rst_n, dx_irq = d_irq, dx_nmi = give;
wire [7:0] dx_di = ddi;
`endif

T80pa draw_cpu
(
	.RESET_n(dx_rst_n), .CLK(d_clk), .CEN_p(draw_p), .CEN_n(draw_n),
	.WAIT_n(1'b1), .INT_n(~dx_irq), .NMI_n(~dx_nmi), .BUSRQ_n(1'b1),
	.M1_n(d_m1_n), .MREQ_n(d_mreq_n), .IORQ_n(d_iorq_n), .RD_n(d_rd_n), .WR_n(d_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(da), .DI(dx_di), .DO(ddo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire d_wr_now = ~d_mreq_n & ~d_wr_n;
reg  d_wr_old = 0;
always @(posedge clk) d_wr_old <= d_wr_now;
wire d_wr = d_wr_now & ~d_wr_old;

always @(posedge clk) begin
	if (~m_iorq_n & ~m_m1_n) m_irq <= 0;
	if (~d_iorq_n & ~d_m1_n) d_irq <= 0;
	if (vb_start & run) {m_irq, d_irq} <= 2'b11;
	if (~rst_n) {m_irq, d_irq} <= 0;
end

wire [7:0] d_rom_q, d_ram_q;
dpram #(14) draw_rom (.clk(clk), .we(rom_wr && rom_addr >= 15'h2000 && rom_addr < 15'h6000), .wr_addr(rom_addr[13:0] - 14'h2000), .wr_data(rom_data), .rd_addr(da[13:0]), .rd_data(d_rom_q));
dpram #(10) draw_ram (.clk(clk), .we(d_wr && da[15:10] == 6'b010000), .wr_addr(da[9:0]), .wr_data(ddo), .rd_addr(da[9:0]), .rd_data(d_ram_q));

always @(*) begin
	ddi = 8'h00;
	if (~d_iorq_n) ddi = d_m1_n ? 8'h00 : 8'hFF;
	else case (da[15:14])
		2'd0: ddi = d_rom_q;
		2'd1: ddi = (da[13:10] == 0) ? d_ram_q : 8'h00;     // not repeated: the memory test would write over itself
		2'd2: ddi = da[13] ? latch1 : latch0;              // A000, 9FFF
		default: ;
	endcase
end

// the address of a port read is the draw mode. Bit 0 low: writes go to the background, bit 1 low:
// to the cars (00 clears both at the start). Bit 7, in the night stage: the background, where the
// other cars are drawn then, covers the head light, which is drawn in the picture of the cars.
// MAME: only one of the two is written, and with bit 7 it is always the picture of the cars.
reg  [7:0] mode = 0;
always @(posedge clk) begin
	if (~d_iorq_n & ~d_rd_n & d_m1_n) mode <= da[7:0];
	if (~rst_n) mode <= 0;
end
wire to_back = mame_night ? ~(mode[7] | mode[0]) : ~mode[0];
wire to_cars = mame_night ?  (mode[7] | mode[0]) : ~mode[1];

wire [13:0] vram_a;
wire  [7:0] back_d, cars_d;
wire        vram_w = d_wr && da[15:14] == 2'd3;
dpram #(14) back_ram (.clk(clk), .we(vram_w & to_back), .wr_addr(da[13:0]), .wr_data(ddo), .rd_addr(vram_a), .rd_data(back_d));
dpram #(14) cars_ram (.clk(clk), .we(vram_w & to_cars), .wr_addr(da[13:0]), .wr_data(ddo), .rd_addr(vram_a), .rd_data(cars_d));

// ---------------------------------------------------------------- picture

wire       pix_ce, pix_on;
wire [7:0] pix_x, pix_y;
wire [3:0] pix;

video video
(
	.clk(clk), .reset(reset), .as_mame(as_mame), .scroll_in(ay_reg[14]), .back_first(mode[7] & ~mame_night),
	.vram_a(vram_a), .back_d(back_d), .cars_d(cars_d),
	.vblank(vb), .line_start(line_start), .v(v),
	.pix_ce(pix_ce), .pix_on(pix_on), .pix_x(pix_x), .pix_y(pix_y), .pix(pix)
);

frame frame
(
	.clk(f_clk), .run(run), .pix_ce(pix_ce), .pix_on(pix_on), .pix_x(pix_x), .pix_y(pix_y), .pix(pix),
	.line_start(line_start), .line(v),
	.panel_in(panel_on), .flip_in(flip), .h_in(h_adj), .v_in(v_adj), .digits(digits), .gear(gear),
	.ce(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

endmodule
