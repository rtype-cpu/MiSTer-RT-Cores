//============================================================================
//  Vampire (Entertainment Enterprises, 1983)
//
//  A 6809 at 2 MHz, a blitter that draws one bit pictures with a list of up to
//  512 slots, two pictures of 256 x 256 dots with 4 bits (one shown, one
//  drawn), a 6502 at 2 MHz with an AY-3-8910 and an 8253 for the music.
//
//  clk is 48 MHz, 8 times the dot clock. For simulation DOT = 4 is the same
//  and faster, and DOT = 2 is enough to run as MAME.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter DOT = 8)
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when cpu_step is high: much faster
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,      // simulation only, see README.md

	// 0000 main program (32 KB)  8000 sound program (4 KB)
	// 9000 pictures (16 KB)      D000 colours, two PROMs of 256 x 4
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1, dsw2,
	input       [7:0] in1, in2,

	input             osd_flip,
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,

	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

wire stall;                         // MAME: the blitter takes no time at all
reg  run = 0;
always @(posedge clk) run <= ~pause;
wire go = run & ~stall;

reg [2:0] dot_n = 0;                // clocks of a dot
wire      dot_last = dot_n == 3'(DOT - 1);
always @(posedge clk) if (!stall) dot_n <= dot_last ? 3'd0 : dot_n + 1'd1;
assign ce_pix = dot_last & ~stall;
wire blit_tick = as_mame | (DOT <= 4) | dot_n[0];       // 24 MHz

reg [1:0] e_n = 0;                  // dots of a processor clock
reg       psg_half = 0;
always @(posedge clk) if (go && dot_last) begin
	e_n <= e_n == 2 ? 2'd0 : e_n + 1'd1;
	if (e_n == 2) psg_half <= ~psg_half;
end
wire cen_e   = go & dot_last & (e_n == 2);
wire cen_q   = go & dot_last & (e_n == 1);
wire cen_s   = cen_e;               // the sound board has its own 4 MHz crystal
wire cen_psg = cen_s & psg_half;
`ifdef VERILATOR
assign cpu_step = cen_e | cen_q;
`else
wire cpu_clk = clk;
`endif

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
wire vbl_start = ce_pix && (h == 9'd383) && (v == 9'd223);

reg [2:0] rst_cnt = 0;
wire      rst_n = rst_cnt[2];
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (cen_e && !rst_n) rst_cnt <= rst_cnt + 1'd1;
end

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
reg   [7:0] mdi, mdi_q;             // mdi_q: read in the middle of a cycle
wire        m_rw, m_bs, m_ba;
reg         firq = 0, irq = 0;

mc6809is main_cpu
(
	.clk(cpu_clk), .cen_E(cen_e), .cen_Q(cen_q),
	.D(mdi_q), .DOut(mdo), .ADDR(ma), .RnW(m_rw), .BS(m_bs), .BA(m_ba),
	.nIRQ(~irq), .nFIRQ(~firq), .nNMI(1'b1),
	.AVMA(), .BUSY(), .LIC(), .nHALT(1'b1), .nRESET(rst_n), .nDMABREQ(1'b1), .RegData()
);

wire mwr      = cen_e & ~m_rw & rst_n;
wire cs_io    = ma[15:4] == 12'h07F;
wire cs_slots = ma[15:12] == 4'h1;
wire cs_ram   = ma[15:13] == 3'b001;

// The board fetches the vectors of IRQ and FIRQ from FFE2 and FFE0: the ones at
// FFF8 and FFF6 are for the monitor the program was written with.
wire vector   = m_bs & ~m_ba & (&ma[15:4]);
wire vec_firq = vector & (ma[3:1] == 3'b011);
wire vec_irq  = vector & (ma[3:1] == 3'b100);
wire [14:0] m_rom_a = vec_firq ? {14'h3FF0, ma[0]} : vec_irq ? {14'h3FF1, ma[0]} : ma[14:0];

wire [7:0] m_rom_q, ram_q, slots_q;
dpram #(15) main_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[15]), .a_dout(), .b_en(1'b1), .b_addr(m_rom_a), .b_dout(m_rom_q));
dpram #(13) main_ram (.clk(clk), .a_addr(ma[12:0]), .a_din(mdo), .a_we(mwr & cs_ram), .a_dout(ram_q), .b_en(1'b0), .b_addr(13'd0), .b_dout());

reg  [7:0] flags = 0;               // 80 picture turned, 40 slots locked, 10 which picture is shown
reg  [7:0] base_x, base_y, command = 0;
reg  [8:0] last_slot;               // the blitter starts with the slot written last
reg        pending = 0;             // command waits for the sound processor
wire       s_ack;

wire cs_go = cs_io & (ma[3:0] == 4'hB);
reg  blit_start = 0, target = 0;
wire blit_done;

always @(posedge clk) begin
	blit_start <= 0;
	if (s_ack) pending <= 0;
	if (mwr && cs_io) case (ma[3:0])
		4'h4: begin command <= mdo; pending <= 1; end
		4'h8: flags  <= mdo;
		4'hA: base_y <= mdo;
		4'hB: begin base_x <= mdo; blit_start <= 1; target <= ~flags[4]; end
		default: ;
	endcase
	if (mwr && cs_slots) last_slot <= ma[11:3];

	if (vbl_start && run)             firq <= 1; else if (cen_e && vec_firq) firq <= 0;
	if (as_mame ? mwr && cs_go : blit_done) irq <= 1; else if (cen_e && vec_irq) irq <= 0;

	if (!rst_n) begin
		flags <= 8'hFF; pending <= 0; firq <= 0; irq <= 0; last_slot <= 0; base_x <= 0; base_y <= 0;
	end
end

always @(posedge cpu_clk) if (cen_q) mdi_q <= mdi;
always @(*) begin
	mdi = 8'h00;
	if (ma[15])        mdi = m_rom_q;
	else if (cs_ram)   mdi = ram_q;
	else if (cs_slots) mdi = slots_q;
	else if (cs_io) case (ma[3:0])
		4'h0: mdi = in1;
		4'h1: mdi = in2;
		4'h2: mdi = dsw1;
		4'h3: mdi = dsw2;
		4'h5: mdi = {~pending, 7'd0};
		default: ;
	endcase
end

// ---------------------------------------------------------------- blitter and pictures

wire        blit_busy, px_we;
wire [11:0] slot_addr;
wire  [7:0] slot_q, gfx_q;
wire [13:0] gfx_addr;
wire [15:0] px_addr;
wire  [3:0] px_data;
wire        blit_en = blit_tick & run;

dpram #(12) slots (.clk(clk), .a_addr(ma[11:0]), .a_din(mdo), .a_we(mwr & cs_slots & ~flags[6]), .a_dout(slots_q), .b_en(blit_en), .b_addr(slot_addr), .b_dout(slot_q));
wire [15:0] gfx_wa = rom_addr - 16'h9000;
dpram #(14) gfx_rom (.clk(clk), .a_addr(gfx_wa[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr >= 16'h9000 && rom_addr < 16'hD000), .a_dout(), .b_en(blit_en), .b_addr(gfx_addr), .b_dout(gfx_q));

blitter blitter
(
	.clk(clk), .en(blit_en), .reset(~rst_n),
	.start(blit_start), .first(last_slot), .base_x(base_x), .base_y(base_y), .busy(blit_busy), .done(blit_done),
	.slot_addr(slot_addr), .slot_data(slot_q), .rom_addr(gfx_addr), .rom_data(gfx_q),
	.we(px_we), .waddr(px_addr), .wdata(px_data)
);
reg [1:0] tail = 0;
always @(posedge clk) tail <= {tail[0], blit_busy};
assign stall = as_mame & (blit_start | blit_busy | (|tail));

// layer1 is shown when bit 4 of the flags is set, and layer0 is drawn then
wire       turn = osd_flip ^ (flags[7] & ~as_mame);
wire [7:0] line = v[7:0] + 8'd16;
wire [15:0] shown = {line, h[7:0]} ^ {16{turn}};
wire [3:0] q0, q1;
dpram #(16, 4) layer0 (.clk(clk), .a_addr(px_addr), .a_din(px_data), .a_we(px_we & ~target), .a_dout(), .b_en(1'b1), .b_addr(shown), .b_dout(q0));
dpram #(16, 4) layer1 (.clk(clk), .a_addr(px_addr), .a_din(px_data), .a_we(px_we &  target), .a_dout(), .b_en(1'b1), .b_addr(shown), .b_dout(q1));
wire [3:0] pen = flags[4] ? q1 : q0;

// blue, red, green. The game only uses the first 16 of the 256 colours.
reg [3:0] prom_a[0:15], prom_b[0:15];
always @(posedge clk) if (rom_wr && rom_addr[15:9] == 7'h68 && rom_addr[7:4] == 0) begin
	if (rom_addr[8]) prom_b[rom_addr[3:0]] <= rom_data[3:0];
	else             prom_a[rom_addr[3:0]] <= rom_data[3:0];
end
wire [7:0] col = {prom_b[pen], prom_a[pen]};
wire [7:0] level3_r = {3'd0, col[4:2], 2'd0} + {col[4:2], 5'd0};     // x 36
wire [7:0] level3_b = {3'd0, col[7:5], 2'd0} + {col[7:5], 5'd0};
always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : {level3_r, {4{col[1:0]}}, level3_b};
	hblank <= hb; vblank <= vb; hsync <= hs; vsync <= vs;
end

// ---------------------------------------------------------------- sound

wire [23:0] sa;
wire  [7:0] sdo;
reg   [7:0] sdi, sdi_q;
wire        s_rw, out0_early, out1;

// The timer's second counter counts the periods of the first. Its output, inverted, is
// bit 6 of A00C and the interrupt. MAME has the first counter's output there.
wire timer_n = as_mame ? out0_early : ~out1;

T65 sound_cpu
(
	.Mode(2'b00), .Res_n(rst_n), .Enable(cen_s), .Clk(cpu_clk), .Rdy(1'b1), .Abort_n(1'b1),
	.IRQ_n(as_mame | timer_n), .NMI_n(~pending), .SO_n(1'b1), .R_W_n(s_rw), .A(sa), .DI(sdi_q), .DO(sdo),
	.Sync(), .EF(), .MF(), .XF(), .ML_n(), .VP_n(), .VDA(), .VPA(), .Regs(), .NMI_ack()
);

wire swr = cen_s & ~s_rw & rst_n;
wire [7:0] s_rom_q, s_ram_q;
dpram #(12) sound_rom (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:12] == 4'h8), .a_dout(), .b_en(1'b1), .b_addr(sa[11:0]), .b_dout(s_rom_q));
dpram #(10) sound_ram (.clk(clk), .a_addr(sa[9:0]), .a_din(sdo), .a_we(swr && sa[15:13] == 3'b000), .a_dout(s_ram_q), .b_en(1'b0), .b_addr(10'd0), .b_dout());
assign s_ack = swr && sa[15:13] == 3'b100;

// 4000 and A004 are written too. What they do is not known: A004 seems to switch
// the analog parts behind the AY-3-8910 (an MC14053 and three CA3080).
wire s_io   = sa[15:13] == 3'b101;
wire psg_wr = swr & s_io & (sa[3:2] == 2'b00);
wire pit_wr = swr & s_io & (sa[3:2] == 2'b10);

always @(posedge cpu_clk) if (cen_q) sdi_q <= sdi;
always @(*) case (sa[15:13])
	3'b000:  sdi = s_ram_q;
	3'b011:  sdi = command;
	3'b101:  sdi = {1'b0, timer_n & sa[3] & sa[2], 6'd0};
	3'b111:  sdi = s_rom_q;
	default: sdi = 8'h00;
endcase

pit8253 pit (.clk(clk), .reset(~rst_n), .cen(cen_s), .cascade(~as_mame), .wr(pit_wr), .addr(sa[1:0]), .din(sdo), .out0_early(out0_early), .out1(out1));

wire [9:0] psg;
// COMP 7: the 16 measured levels and 16 envelope steps of an AY-3-8910. The load resistor of the board is not known,
// 1 kOhm as in MAME
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(rst_n), .clk(clk), .clk_en(cen_psg), .bdir(psg_wr), .bc1(psg_wr & sa[0]), .din(sdo), .sel(1'b1),
	.dout(), .sound(psg), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// the amplifier is behind a capacitor: remove the constant part (about 2.5 Hz)
wire signed [16:0] mix = {2'b00, psg, 5'b00000};
reg  signed [32:0] dc = 0;
wire signed [17:0] ac = {mix[16], mix} - {dc[32], dc[32:16]};
reg  [3:0] adiv = 0;
always @(posedge clk) if (ce_pix) begin
	adiv <= adiv + 1'd1;
	if (adiv == 0) begin
		dc    <= dc + {{12{ac[17]}}, ac, 3'd0};
		audio <= ac > 18'sd32767 ? 16'sh7FFF : ac < -18'sd32768 ? 16'sh8000 : ac[15:0];
	end
end

endmodule
