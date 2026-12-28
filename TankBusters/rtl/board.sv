//============================================================================
//  Tank Busters (Tehkan / Valadon Automation, 1985), boards 6009-A and 6009-B
//
//  Two Z80: the main one at 7.159 MHz runs the game, the second one at
//  3.580 MHz plays the sound on two AY-3-8910 / YM2149.
//
//  clk is 57.273 MHz: 8 times the dot clock and the main CPU clock, 4 times
//  the crystal.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, but only when div is 3 or 7 or in reset
	input             scpu_clk,     // the same, but only when the sound CPU steps
	input             bus_clk,      // clk, but only when div is 1 or 5
	output            snd_o,
	output      [2:0] div_o,
`endif
	input             reset,
	input             pause,        // the game stops and goes on at the end of a picture
	input             mame_rate,    // simulation only, see video_timing.sv
	input             mame_rules,   // simulation only: what MAME assumes, see below

	// 00000 main program, 14000 sound program (8 KB)
	// 16000 pictures and colours, see video.sv
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] in_joy1,
	input       [7:0] in_joy2,
	input       [7:0] in_system,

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

reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);
`ifdef VERILATOR
assign div_o = div;
wire cpu_step = 1, bus_step = 1;
`else
wire cpu_clk = clk, scpu_clk = clk, bus_clk = clk;
wire cpu_step = (div[1:0] == 2'd3);
wire bus_step = (div[1:0] == 2'd1);
`endif
// What the processors see changes when div is 1 or 5, they step when it is 3
// or 7. The simulation leaves out the clocks in between, to be faster.

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .mame_rate(mame_rate), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// The pause begins and ends at the same place, after the last dot of a picture
// and before the interrupt. For the program no time goes by, and every picture
// that it works in has its one interrupt.
reg paused = 0;
always @(posedge clk)
	if (reset) paused <= 0;
	else if (ce_pix && h == 9'd340 && v == 9'd239) paused <= pause;

// Every step is half a clock of the main CPU, every second one half a clock
// of the sound CPU.
reg run = 0, half = 0, s_half = 0, s_tick = 0;
always @(posedge bus_clk) if (bus_step) begin
	run    <= ~paused;
	s_tick <= 0;
	if (~paused) begin
		half   <= ~half;
		s_tick <= half;
		if (half) s_half <= ~s_half;
	end
end
wire m_cen_p = cpu_step & run &  half;
wire m_cen_n = cpu_step & run & ~half;
wire s_cen_p = cpu_step & run & s_tick &  s_half;
wire s_cen_n = cpu_step & run & s_tick & ~s_half;

// 0.895 MHz
reg [5:0] ay_cnt = 0;
wire      ay_cen = (ay_cnt == 0) & run;
always @(posedge clk) ay_cnt <= ay_cnt + 1'd1;

`ifdef VERILATOR
assign snd_o = s_tick;
`endif

wire       vbl_start = ce_pix && (h == 9'd455) && (v == 9'd239);

// ---------------------------------------------------------------- reset and watchdog
// The programs write to E804 all the time. The time the board waits for that
// before it starts again is not known: about 3 seconds here.

reg       irq = 0, irq_n = 1, s_irq = 0, s_irq_n = 1;
reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
reg [7:0] dog = 0;
wire      dog_reset = (dog == 8'd180);
always @(posedge clk) begin
	if (reset | dog_reset) rst_cnt <= 0;
	else if (ce_pix && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
end
always @(posedge bus_clk) if (bus_step) begin
	rst_n   <= &rst_cnt;
	irq_n   <= ~irq;
	s_irq_n <= ~s_irq;
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_rd_n, m_wr_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_rd_n, s_wr_n;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(m_cen_p), .CEN_n(m_cen_n),
	.WAIT_n(1'b1), .INT_n(irq_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(scpu_clk), .CEN_p(s_cen_p), .CEN_n(s_cen_n),
	.WAIT_n(1'b1), .INT_n(s_irq_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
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
wire sio_now = ~s_iorq_n & ~s_wr_n & s_m1_n;
wire srd_now = ~s_iorq_n & ~s_rd_n & s_m1_n;
reg  mwr_old = 0, mrd_old = 0, swr_old = 0, sio_old = 0, srd_old = 0;
always @(posedge clk) {mwr_old, mrd_old, swr_old, sio_old, srd_old} <= {mwr_now, mrd_now, swr_now, sio_now, srd_now};
wire mwr = mwr_now & ~mwr_old;
wire swr = swr_now & ~swr_old;
wire sio = sio_now & ~sio_old;

// ---------------------------------------------------------------- main CPU map

wire sel_fix  = (ma[15:14] == 2'b00) | (ma[15:13] == 3'b010);   // 0000-5FFF
wire sel_bk1  = (ma[15:13] == 3'b011) | (ma[15:13] == 3'b100);  // 6000-9FFF
wire sel_bk2  = (ma[15:13] == 3'b101);                          // A000-BFFF
wire sel_bg   = (ma[15:11] == 5'b11000);                        // C000
wire sel_col  = (ma[15:11] == 5'b11001);                        // C800
wire sel_txt  = (ma[15:11] == 5'b11010);                        // D000
wire sel_obj  = (ma[15:8]  == 8'hD8);                           // D800-D8FF
wire sel_out  = (ma[15:11] == 5'b11100);                        // E000
wire sel_io   = (ma[15:11] == 5'b11101);                        // E800
wire sel_ram  = (ma[15:11] == 5'b11110);                        // F000

// E000 interrupt on, E001 interrupt for the sound CPU (0 then 1), E002 coin
// counter, E005 turn the picture for player 2, E006 picture on, E007 ROM bank.
// E003 and E004 are only ever written with 0.
reg  [7:0] latch;
reg  [8:0] scroll_x;
reg  [7:0] scroll_y;
reg  [7:0] sound_code;
always @(posedge clk) begin
	if (mwr && sel_out) latch[ma[2:0]] <= mdo[0];
	if (mwr && sel_io) case (ma[2:0])
		3'd0: scroll_y      <= mdo;
		3'd1: scroll_x[7:0] <= mdo;
		3'd2: scroll_x[8]   <= mdo[0];
		3'd3: sound_code    <= mdo;
		3'd4: dog           <= 0;
		default: ;
	endcase

	// The program starts every interrupt with 0 and 1 to E000: this must be
	// what ends the request. In MAME the processor's answer does.
	if (vbl_start && !paused) begin
		if (latch[0]) irq <= 1;
		dog <= dog + 1'd1;
	end
	if (mame_rules ? (!m_iorq_n && !m_m1_n) : !latch[0]) irq <= 0;

	if (mwr && sel_out && ma[2:0] == 3'd1 && !mdo[0]) s_irq <= 1;
	if (!s_iorq_n && !s_m1_n) s_irq <= 0;

	if (!rst_n) begin
		latch <= 0; scroll_x <= 0; scroll_y <= 0; sound_code <= 0;
		irq <= 0; s_irq <= 0; dog <= 0;
	end
end

// E803 gives the program its random numbers. What is behind it is not known:
// a 17 bit shift register here, which runs all the time. It can't be a plain
// counter: to bring back a tank the program (AF9C) draws one of 16 places until it
// finds one outside the picture. That loop always takes the same time, so with
// a counter it can draw the same place for ever, and the watchdog ends the game.
reg [16:0] noise = 17'd1;
wire [7:0] random = noise[7:0];
reg  [7:0] mame_random = 8'h11;
always @(posedge clk) begin
	if (ce_pix) noise <= {noise[15:0], noise[16] ^ noise[13]};
	if (mrd_now && !mrd_old && sel_io && ma[2:0] == 3'd3) mame_random <= mame_random + 8'd8;
	if (!rst_n) mame_random <= 8'h11;
end

wire  [7:0] fix_q, bk1_q, bk2_q, srom_q, ram_q, sram_q, bg_cq, col_cq, txt_cq, obj_cq;
wire [10:0] bg_a, txt_a;
wire  [7:0] obj_a, bg_q, col_q, txt_q, obj_q;

dpram #(15) rom_fix (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:15] == 3'd0)),  .a_dout(), .b_addr(ma[14:0]), .b_dout(fix_q));
dpram #(15) rom_bk1 (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:15] == 3'd1)),  .a_dout(), .b_addr({latch[7], ma[13:0]}), .b_dout(bk1_q));
dpram #(14) rom_bk2 (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:14] == 4'd4)),  .a_dout(), .b_addr({latch[7], ma[12:0]}), .b_dout(bk2_q));
dpram #(13) rom_snd (.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[17:13] == 5'd10)), .a_dout(), .b_addr(sa[12:0]), .b_dout(srom_q));

dpram #(11) main_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_ram), .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(11) bg_ram   (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_bg),  .a_dout(bg_cq),  .b_addr(bg_a),  .b_dout(bg_q));
dpram #(11) col_ram  (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_col), .a_dout(col_cq), .b_addr(bg_a),  .b_dout(col_q));
dpram #(11) txt_ram  (.clk(clk), .a_addr(ma[10:0]), .a_din(mdo), .a_we(mwr & sel_txt), .a_dout(txt_cq), .b_addr(txt_a), .b_dout(txt_q));
dpram #(8)  obj_ram  (.clk(clk), .a_addr(ma[7:0]),  .a_din(mdo), .a_we(mwr & sel_obj), .a_dout(obj_cq), .b_addr(obj_a), .b_dout(obj_q));
dpram #(11) sound_ram(.clk(clk), .a_addr(sa[10:0]), .a_din(sdo), .a_we(swr & (sa[15:11] == 5'b10000)), .a_dout(sram_q), .b_addr(11'd0), .b_dout());

wire [7:0] ay1_q, ay2_q;
wire [7:0] open_bus = mame_rules ? 8'h00 : 8'hFF;
reg  [7:0] io_q;
always @(*) case (ma[2:0])
	3'd0:    io_q = in_joy1;
	3'd1:    io_q = in_system;
	3'd2:    io_q = dsw;
	3'd3:    io_q = mame_rules ? mame_random : random;
	3'd4:    io_q = in_joy2;
	default: io_q = open_bus;
endcase
always @(posedge bus_clk) if (bus_step) begin
	mdi <= !m_iorq_n ? 8'hFF : sel_fix ? fix_q : sel_bk1 ? bk1_q : sel_bk2 ? bk2_q : sel_bg ? bg_cq : sel_col ? col_cq :
	       sel_txt ? txt_cq : sel_obj ? obj_cq : sel_ram ? ram_q : sel_io ? io_q : open_bus;
end
always @(posedge bus_clk) if (bus_step) begin
	sdi <= !s_iorq_n ? (!s_m1_n ? 8'hFF : (sa[7:0] == 8'hC0) ? ay1_q : (sa[7:0] == 8'h30) ? ay2_q : 8'hFF) :
	       (sa[15:13] == 3'd0) ? srom_q : (sa[15:11] == 5'b10000) ? sram_q : 8'hFF;
end

// ---------------------------------------------------------------- picture

wire [23:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip2(latch[5] & ~mame_rules), .osd_flip(osd_flip),
	.h(h), .v(v), .scroll_x(scroll_x), .scroll_y(scroll_y),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.bg_a(bg_a), .bg_q(bg_q), .col_q(col_q), .txt_a(txt_a), .txt_q(txt_q), .obj_a(obj_a), .obj_q(obj_q),
	.rgb(colour)
);

// The program sets E006 to 0 while it clears the picture and to 1 when the new
// one is ready, so the picture must be off in between. MAME leaves it on.
wire on = latch[6] | mame_rules;
always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb | ~on) ? 24'd0 : colour;
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound
// C0/40 first chip, 30/10 second one: register number and data. The first
// chip's port A has the code from the game, port B the counter that sets the
// tempo: the program plays one step each time bit 6 goes from 1 to 0.
// In MAME the counter steps with every read, so there the tempo depends on the
// speed of the program.

wire       ay1_reg = sio & (sa[7:0] == 8'hC0);
wire       ay1_dat = sio & (sa[7:0] == 8'h40);
wire       ay2_reg = sio & (sa[7:0] == 8'h30);
wire       ay2_dat = sio & (sa[7:0] == 8'h10);

reg  [3:0] ay1_sel = 0;
reg [20:0] tempo = 0;
reg  [7:0] mame_tempo = 0;
always @(posedge clk) begin
	if (ay1_reg) ay1_sel <= sdo[3:0];
	if (run) tempo <= tempo + 1'd1;
	if (srd_now && !srd_old && sa[7:0] == 8'hC0 && ay1_sel == 4'd15) mame_tempo <= mame_tempo + 1'd1;
	if (!rst_n) begin tempo <= 0; mame_tempo <= 0; end
end
wire [7:0] tempo_q = mame_rules ? mame_tempo : tempo[TEMPO_BIT+7 -: 8];
localparam TEMPO_BIT = 11;

wire [9:0] ay1_sound, ay2_sound;
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay1_reg | ay1_dat), .bc1(~ay1_dat), .din(sdo),
	.sel(1'b1), .dout(ay1_q), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(sound_code), .IOA_out(), .IOA_oe(), .IOB_in(tempo_q), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay2_reg | ay2_dat), .bc1(~ay2_dat), .din(sdo),
	.sel(1'b1), .dout(ay2_q), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors: a high pass of a few Hz centres
// the level. COMP 7: volume levels and 16 envelope steps of the AY-3-8910.
wire signed [16:0] raw = $signed({2'b00, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = paused ? 16'd0 : ac[15:0];

endmodule
