//============================================================================
//  Omori Popper (1983)
//
//  Two Z80 at 3.072 MHz with 2 KB of shared memory: the main one runs the game,
//  the second one plays the sound on two AY-3-8910.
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
	output      [2:0] div_o,
`endif
	input             reset,
	input             pause,

	// 00000 main program (32 KB)  08000 sound program (8 KB)
	// 0A000 pictures and colours, see video.sv
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in0,          // coins, service, up, down
	input       [7:0] in1,          // start, button, left, right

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

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Both processors step at the end of every second dot.
reg  run = 0, half = 0;
always @(posedge bus_clk) if (div == 3'd4) begin
	run  <= ~pause;
	half <= ~half;
end
wire cen_p = cpu_step & run &  half;
wire cen_n = cpu_step & run & ~half;

// 1.536 MHz
reg [4:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= ay_cnt + 1'd1;

// The board starts a line 48 dots before the picture, and the picture on line 16.
wire       line_start = ce_pix && (h == 9'd335);
wire [8:0] board_line = (v >= 9'd247) ? v - 9'd247 : v + 9'd17;

// ---------------------------------------------------------------- reset and watchdog

reg  [5:0] rst_cnt = 0;
reg        rst_n = 0, sub_rst_n = 0;
reg        nmi = 0, irq = 0, nmi_n = 1, irq_n = 1, sub_nmi_n = 1;
reg  [3:0] sub_nmi = 0, sub_rst = 0;  // dots left
reg  [7:0] dog = 0;                   // about 3 seconds without a read of FC00
wire       dog_reset = (dog == 8'd180);
always @(posedge clk) begin
	if (reset | dog_reset) rst_cnt <= 0;
	else if (ce_pix && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
end
always @(posedge bus_clk) if (div == 3'd4) begin
	rst_n     <= &rst_cnt;
	sub_rst_n <= (&rst_cnt) & (sub_rst == 0);
	nmi_n     <= ~nmi;
	irq_n     <= ~irq;
	sub_nmi_n <= (sub_nmi == 0);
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
	.RESET_n(sub_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(irq_n), .NMI_n(sub_nmi_n), .BUSRQ_n(1'b1),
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

// ---------------------------------------------------------------- main CPU map

wire sel_chr  = (ma[15:11] == 5'b11000);            // C000
wire sel_attr = (ma[15:11] == 5'b11001);            // C800
wire sel_obj  = (ma[15:11] == 5'b11010);            // D000
wire sel_shr  = (ma[15:11] == 5'b11011);            // D800
wire sel_in   = (ma[15:10] == 6'b111000);           // E000, inputs and switches
wire sel_nmi  = (ma[15:10] == 6'b111001);           // E400, a read: NMI of the second Z80
wire sel_rst  = (ma[15:10] == 6'b111110);           // F800, a read: reset of the second Z80
wire sel_dog  = (ma[15:10] == 6'b111111);           // FC00, a read: watchdog
wire sel_lat  = (ma[15:13] == 3'b111);              // E000, a write: 74LS259

reg  [7:0] latch;                                   // 0 NMI on, 1 flip, 2 background colours, 3 character set
always @(posedge clk) begin
	if (mwr && sel_lat) latch[ma[2:0]] <= mdo[0];
	if (mrd && sel_dog) dog <= 0;

	if (ce_pix && sub_nmi != 0) sub_nmi <= sub_nmi - 1'd1;
	if (ce_pix && sub_rst != 0) sub_rst <= sub_rst - 1'd1;
	if (mrd && sel_nmi) sub_nmi <= 4'd8;
	if (mrd && sel_rst) sub_rst <= 4'd4;

	if (line_start) begin
		nmi <= (board_line == 9'd240) & latch[0];
		irq <= (board_line[4:0] == 0);
		if (board_line == 9'd240 && !pause) dog <= dog + 1'd1;
	end

	if (!rst_n) begin
		latch <= 0; nmi <= 0; irq <= 0; dog <= 0; sub_nmi <= 0; sub_rst <= 0;
	end
end

wire  [7:0] mrom_q, srom_q, chr_cq, attr_cq, obj_cq, shr_mq, shr_sq;
wire [10:0] chr_a, obj_a;
wire  [7:0] chr_q, attr_q, obj_q;

dpram #(15) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:15] == 2'd0)), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(mrom_q)
);
dpram #(13) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:13] == 4'd4)), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram #(11) chr_ram  (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_chr),  .a_dout(chr_cq),  .b_addr(chr_a), .b_dout(chr_q));
dpram #(11) attr_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_attr), .a_dout(attr_cq), .b_addr(chr_a), .b_dout(attr_q));
dpram #(11) obj_ram  (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_obj),  .a_dout(obj_cq),  .b_addr(obj_a), .b_dout(obj_q));
dpram2 #(11) shared
(
	.clk(clk),
	.a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_shr), .a_dout(shr_mq),
	.b_addr(sa[10:0]), .b_din(sdo), .b_we(swr & (sa[15:13] == 3'b110)), .b_dout(shr_sq)
);

wire [2:0] i0 = {1'b0, ma[1:0]}, i4 = {1'b1, ma[1:0]};
wire [7:0] in_q = {dsw1[i4], dsw1[i0], dsw2[i4], dsw2[i0], in0[i4], in0[i0], in1[i4], in1[i0]};

always @(posedge bus_clk) if (div == 3'd4) begin
	mdi <= !m_iorq_n ? 8'h00 : !ma[15] ? mrom_q : sel_chr ? chr_cq : sel_attr ? attr_cq : sel_obj ? obj_cq :
	       sel_shr ? shr_mq : sel_in ? in_q : 8'h00;
	sdi <= !s_iorq_n ? (!s_m1_n ? 8'hFF : 8'h00) : (sa[15:13] == 3'd0) ? srom_q : (sa[15:13] == 3'b110) ? shr_sq : 8'h00;
end

// ---------------------------------------------------------------- picture
// The Flip Screen switch and the table cabinet both work through the program,
// which sets latch bit 1.

wire [23:0] colour;
wire [16:0] rom_vid = rom_addr - 17'h0A000;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip(latch[1]), .back(latch[2]), .page(latch[3]),
	.h(h), .v(v),
	.rom_wr(rom_wr & (rom_vid[16:15] == 0)), .rom_addr(rom_vid[14:0]), .rom_data(rom_data),
	.chr_a(chr_a), .chr_q(chr_q), .attr_q(attr_q), .obj_a(obj_a), .obj_q(obj_q),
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
// 8000 first AY-3-8910, A000 second one: 0 and 3 are the register number, 1 is
// the data, 2 lets go of the bus. The program always ends with 2: number to 0 and
// 2, data to 1 and 2. MAME takes 1 and 2 the other way round, which also writes
// each number into the register and is heard as a buzz of 500 Hz.
// 8003 also resets both chips. The program reads it once when it starts.

wire       ay_sel = (sa[15:14] == 2'b10);
reg        ay_wr = 0, ay_wr_now = 0, ay_rst_n = 0;
always @(posedge clk) begin
	ay_wr_now <= swr & ay_sel & (sa[1:0] != 2'd2);
	ay_wr     <= ay_wr_now;
	ay_rst_n  <= rst_n & ~((swr | srd) & ay_sel & ~sa[13] & (sa[1:0] == 2'd3));
end
wire       ay_num = (sa[1:0] != 2'd1);
wire       ay1_wr = ay_wr & ~sa[13], ay2_wr = ay_wr & sa[13];
wire [9:0] ay1_sound, ay2_sound;
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(ay_rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay1_wr), .bc1(ay1_wr ? ay_num : 1'b0), .din(sdo),
	.sel(1'b1), .dout(), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(ay_rst_n), .clk(clk), .clk_en(ay_cen),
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
assign audio = pause ? 16'd0 : ac[15:0];

endmodule
