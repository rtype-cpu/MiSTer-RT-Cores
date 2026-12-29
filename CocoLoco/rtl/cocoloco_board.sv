//============================================================================
//  Coco Loco board 112-020 (Petaco, 1981)
//
//    Crystal 20 MHz. Dots 20/4 = 5 MHz, AY-3-8910 20/8 = 2.5 MHz, processor
//    6502 20/16 = 1.25 MHz. The memory serves the picture and the processor in
//    turns, so the processor never waits.
//
//      0000-3FFF  RAM, 11 chips of 16K x 1: a byte and 3 bits of colour.
//                 2000-3FFF is the picture, 256 x 256 dots, one bit per dot,
//                 one colour for 8 dots
//      6001 R / 6002 W / 6003 W   AY-3-8910 read, write, address
//      8003 W     colour for the bytes written from now on (bits 3-1)
//      8005 W     coin counters; on board 112-025 also bits 5 and 4, which of
//                 the two joysticks can be read
//      A000 R     controls, coins, bit 7 low while the beam is in the border
//      A005       read or written now and then, not needed for anything known
//      D000-FFFF  ROM
//
//  Picture: 320 dots a line (15.625 kHz) and 312 lines (50.08 Hz). No drawing
//  of the board is known; these numbers follow from the crystal, the 256 dots
//  of 5 MHz and the 50 Hz television standard the monitor was made for.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cocoloco_board
#(
	parameter [2:0] DOT_LAST = 3'd7,     // clocks per dot less one, the simulation takes 4 clocks
	parameter [8:0] H_LAST   = 9'd319,   // the comparison with MAME takes 384 x 262
	parameter [8:0] V_LAST   = 9'd311
)
(
	input             clk,
	input             reset,
	input             pause,

	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input             two_sticks,  // board 112-025
	input       [3:0] stick1,      // up, down, right, left; high = pressed
	input       [3:0] stick2,
	input       [2:0] buttons,     // bit 2 speed, 1 start, 0 coin; high = pressed
	input       [7:0] dsw1,
	input       [7:0] dsw2,

	input       [1:0] rate,        // 0 55.8 Hz picture, 1 board, 2 55.8 Hz and the game follows it
	input             flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input             shorter,     // each line of the picture in 7/8 of the time

	output            ce_pix,
	output reg  [3:0] color,       // bit 3 dot is lit, 2-0 colour
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg        halted = 0,  // the pause, for whole pictures of the game

	output signed [15:0] audio
);

localparam [8:0] V_LAST_FAST = 9'd279;   // 15.625 kHz / 280 = 55.80 Hz

reg [2:0] sub = 0;
reg [1:0] phase = 0;
always @(posedge clk) sub <= ce_dot ? 3'd0 : sub + 1'd1;
always @(posedge clk) if (ce_dot) phase <= phase + 1'd1;
assign ce_dot = (sub == DOT_LAST);

wire ce_cycle = ce_dot && (phase == 2'd3);
wire ce_cpu   = ce_cycle && !halted && !clearing;

// The RAM is cleared at a reset, as the program expects some of page 0 to be 0.
reg        clearing = 1;
reg [13:0] clear_a  = 0;
always @(posedge clk) begin
	if (reset) begin clearing <= 1; clear_a <= 0; end
	else if (clearing) begin clear_a <= clear_a + 1'd1; if (&clear_a) clearing <= 0; end
end
wire rst = reset | clearing;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
wire        cpu_we, cpu_sync;
reg   [7:0] cpu_di;
wire        coin = buttons[0];

cpu6502 cpu
(
	.clk(clk), .ce(ce_cpu), .reset(rst), .irq_n(1'b1), .nmi_n(~coin),
	.addr(a), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .sync(cpu_sync)
);

wire wr      = ce_cpu && cpu_we;
wire cs_ram  = (a[15:14] == 2'b00);
wire cs_ay   = (a[15:13] == 3'b011);
wire cs_out  = (a[15:13] == 3'b100);
wire cs_in   = (a[15:13] == 3'b101);

reg [2:0] pen = 0;          // the hardware keeps no bit 0
reg [7:0] out = 0;
always @(posedge clk) begin
	if (wr && cs_out && a[2:0] == 3) pen <= cpu_do[3:1];
	if (wr && cs_out && a[2:0] == 5) out <= cpu_do;
	if (rst) begin pen <= 0; out <= 0; end
end

wire [3:0] stick = !two_sticks ? stick1 : (out[4] && !out[5]) ? stick2 : stick1;
wire [7:0] in_a000 = {~g_vblank, stick, buttons};

////////////////////   MEMORY   ////////////////////

wire [7:0] ram_do, rom_do, ay_do, v_data;
wire [2:0] v_col;
wire [12:0] va;

dpram #(14, 8) ram (.clk(clk), .a_addr(clearing ? clear_a : a[13:0]), .a_din(clearing ? 8'd0 : cpu_do), .a_we(clearing | (wr & cs_ram)), .a_dout(ram_do), .b_addr({1'b1, va}), .b_dout(v_data));
dpram #(13, 3) col (.clk(clk), .a_addr(clearing ? clear_a[12:0] : a[12:0]), .a_din(clearing ? 3'd0 : pen), .a_we(clearing | (wr & cs_ram & a[13])), .a_dout(), .b_addr(va), .b_dout(v_col));
dpram #(14, 8) rom (.clk(clk), .a_addr(rom_wr ? rom_addr : a[13:0] - 14'h1000), .a_din(rom_data), .a_we(rom_wr), .a_dout(rom_do), .b_addr(14'd0), .b_dout());

always_comb begin
	if      (cs_ram)                              cpu_di = ram_do;
	else if (a[15:14] == 2'b11 && a[13:12] != 0)  cpu_di = rom_do;
	else if (cs_ay && a[1:0] == 1)                cpu_di = ay_do;
	else if (cs_in && a[2:0] == 0)                cpu_di = in_a000;
	else                                          cpu_di = 8'h00;
end

////////////////////   PICTURE   ////////////////////

// The beam as the game knows it
reg [8:0] gh = 0, gv = 0;
wire g_vblank = gv[8];
wire g_last   = (gh == H_LAST);
wire g_end    = (gv >= (rate == 2 ? V_LAST_FAST : V_LAST));
wire [8:0] gh_n = g_last ? 9'd0 : gh + 1'd1;
wire [8:0] gv_n = !g_last ? gv : g_end ? 9'd0 : gv + 1'd1;

// The beam of the monitor: the same, or at rate 0 one that runs faster and
// shows the last finished picture of the game, as the shorter picture also does
reg [8:0] h = 0, v = 0;
reg  short_q = 0;
wire own    = (rate == 0) | short_q;
wire h_last = (h == H_LAST);
always @(posedge clk) if (ce_dot) begin
	gh <= gh_n; gv <= gv_n;
	if (own) begin
		h <= h_last ? 9'd0 : h + 1'd1;
		if (h_last) v <= (v >= (rate == 1 ? V_LAST : V_LAST_FAST)) ? 9'd0 : v + 1'd1;
	end
	else begin h <= gh_n; v <= gv_n; end
end

// A pause starts and ends at the end of a picture of the game. The program watches the beam,
// so it must find it where it left it.
always @(posedge clk) begin
	if (ce_dot && g_last && g_end) halted <= pause;
	if (reset) halted <= 0;
end

// Shorter picture (not on the board): 7 clocks a dot instead of 8 in a line of the same length, so
// 44.8 us instead of 51.2. It starts 2.45 us later: the tube of the cabinet showed less of the end of
// a line than of its beginning.
localparam [8:0] S_START = 9'd14;
reg  [2:0] s_sub = 0;
reg  [8:0] s_dot = 0;
wire       ce_short = (s_sub == 3'd6);
always @(posedge clk) begin
	s_sub <= ce_short ? 3'd0 : s_sub + 1'd1;
	if (ce_short) s_dot <= s_dot + 1'd1;
	if (ce_dot && h_last) begin s_sub <= 0; s_dot <= 0; end
end
wire [8:0] s_x  = s_dot - S_START;
wire [7:0] sx   = s_x[7:0];
wire       s_bl = s_x[8];
assign ce_pix = short_q ? ce_short : ce_dot;

// The byte of the picture at a place: 32 columns of 256 lines, the lowest line first
wire [7:0] hx = (short_q ? sx : h[7:0]) ^ {8{flip}};
wire [7:0] vx = v[7:0] ^ {8{flip}};
assign va = own ? {gh[7:3], ~gv[7:0]} : {hx[7:3], ~vx};

// Three stores for finished pictures: one being filled, one ready, one on show
reg  [1:0] st_w = 0, st_ready = 1, st_show = 2;
wire       g_done = ce_dot && g_last && gv == 9'd255;
wire       m_done = ce_dot && h_last && v == 9'd255;
wire [1:0] show_n = m_done ? st_ready : st_show;
always @(posedge clk) begin
	st_show <= show_n;
	if (g_done) begin
		st_ready <= st_w;
		st_w <= (st_w != 0 && show_n != 0) ? 2'd0 : (st_w != 1 && show_n != 1) ? 2'd1 : 2'd2;
	end
end

wire [10:0] store_q;
dpram #(15, 11) store
(
	.clk(clk),
	.a_addr({st_w, va}), .a_din({v_col, v_data}), .a_we(own && ce_dot && gh[2:0] == 4 && !gh[8] && !gv[8]), .a_dout(),
	.b_addr({st_show, hx[7:3], ~vx}), .b_dout(store_q)
);

wire [10:0] cell_q = own ? store_q : {v_col, v_data};
wire        dot    = cell_q[hx[2:0]];

// A new position counts from the middle of the picture on, so no sync pulse is cut
reg [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_dot && h_last && v == 9'd128) begin h_pos <= h_adj; v_pos <= v_adj; short_q <= shorter; end

wire signed [9:0] ha = {{6{h_pos[3]}}, h_pos};
wire signed [9:0] va_ = {{6{v_pos[3]}}, v_pos};
wire        [9:0] hs_at = 10'd268 + ha;
wire signed [9:0] vs_w  = (rate == 1 ? 10'sd273 : 10'sd260) + va_;
wire        [9:0] vs_at = (vs_w < 10'sd256) ? 10'd256 : vs_w;

always @(posedge clk) if (ce_pix) begin
	color  <= {dot, cell_q[10:8]};
	hblank <= short_q ? s_bl : h[8];
	vblank <= v[8];
end

always @(posedge clk) if (ce_dot) begin
	hsync  <= ({1'b0, h} >= hs_at) && ({1'b0, h} < hs_at + 10'd24);
	if ({1'b0, h} == hs_at) vsync <= ({1'b0, v} >= vs_at) && ({1'b0, v} < vs_at + 10'd3);
end

////////////////////   SOUND   ////////////////////

wire [3:0] la, lb, lc;
ay8910 ay
(
	.clk(clk), .ce(ce_dot && phase[0] && !halted), .reset(rst),
	.wr_addr(wr && cs_ay && a[1:0] == 3), .wr_data(wr && cs_ay && a[1:0] == 2), .din(cpu_do), .dout(ay_do),
	.port_a(dsw1), .port_b(dsw2),
	.lev_a(la), .lev_b(lb), .lev_c(lc)
);

// Each output is a resistance to 5 V that depends on the level. It goes
// through 4.7k to the volume control, 5k to ground. Conductances in 0.1 uS.
function [10:0] g(input [3:0] l);
	case (l)
		0: g = 0; 1: g = 19; 2: g = 26; 3: g = 38;
		4: g = 55; 5: g = 81; 6: g = 117; 7: g = 186;
		8: g = 221; 9: g = 351; 10: g = 474; 11: g = 576;
		12: g = 712; 13: g = 851; 14: g = 985; 15: g = 1115;
	endcase
endfunction

// Voltage at the volume control: G / (G + 2000)
reg [15:0] volt_rom[0:1023];
integer k, gs;
initial for (k = 0; k < 1024; k = k + 1) begin
	gs = 8 * k + 4;
	volt_rom[k] = (gs * 50000) / (gs + 2000);
end

reg [12:0] gsum;
reg [15:0] volt;
always @(posedge clk) begin
	gsum <= {2'd0, g(la)} + {2'd0, g(lb)} + {2'd0, g(lc)};
	volt <= volt_rom[gsum[12:3]];
end

// The capacitor to the amplifier: high-pass at about 10 Hz, one step per processor cycle
reg signed [31:0] dc = 0;
wire signed [17:0] ac = $signed({2'b00, volt}) - $signed({{2{dc[31]}}, dc[30:15]});
always @(posedge clk) if (ce_cycle && !halted) dc <= dc + ac;
assign audio = halted ? 16'sd0 : (ac > 18'sd32767) ? 16'sd32767 : (ac < -18'sd32768) ? -16'sd32768 : ac[15:0];

endmodule
