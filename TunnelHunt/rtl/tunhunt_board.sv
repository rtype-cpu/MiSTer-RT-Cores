//============================================================================
//  Atari / Centuri Tunnel Hunt board (384-17-0300)
//
//  Follows the schematics in the service manual, sheets 1 to 8. The names of
//  the chips (K8, P10, ...) are the ones on the schematics.
//
//    Crystal 12.096 MHz, pixels 6.048 MHz, processor and POKEYs 1.512 MHz.
//    The line counter runs from 128 to 511: 384 pixels, 15.750 kHz.
//      128-255  next line is put together ("setup")
//      256-511  picture, positions of the next line are worked out
//    The picture is 4 pixels late: 260 to 131.
//
//  "Lines": 32 objects with a start and stop row, a start column, a colour and
//  a slope. All that cover a row write their colour at their column into the
//  line buffer. When it is read out, each colour lasts until the next one.
//  Objects 0 and 1 are the shells (16x16 pictures), 2 is the motion object (run
//  length coded). For these the "column" is the row of their picture, and the
//  slope how much further it goes with each row: this is how they are zoomed.
//
//  The cabinet shows the monitor through a mirror. "turn_v" is not on the
//  original board: it makes the same circuit work from the last row to the
//  first, which mirrors the picture the other way.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The runs of the motion object have six bits of length, from the schematics (sheet 7, P6 and
// P7); this differs from MAME, which uses five.
//
// At slope 1 each line of the motion object is four rows high, from the schematics (sheets 5
// and 7); this differs from MAME, which has three.
//
// The slope memory has 4 bits with a sign, from the schematics (B6, 2101A-2); this differs
// from MAME, which keeps the whole number.
//
// The processor runs at 1.512 MHz, from the divider in the schematics; this differs from MAME,
// which has 2.016 MHz.
module tunhunt_board
#(parameter SIM_MAME = 0)    // simulation only: processor at 2.016 MHz as in MAME, no usable picture
(
	input             clk,        // 48.384 MHz
	input             reset,
	input             pause,
	input             turn_v,

	input             rom_wr,     // 0000-2FFF program (5000-7FFF), 3000 alpha C10,
	input      [13:0] rom_addr,   // 3400 shell A8, 3600 shell B8, 3800 D11, 3820 C11,
	input       [7:0] rom_data,   // 3840 sync N4, 3940 priority H9, 3D3F last

	input       [7:0] in0,        // LS251 inputs, low = pressed; bit 7 not used
	input       [7:0] dsw_b4,     // 1 = switch on, bit 0 = switch 1
	input       [4:0] dsw_b3,     // 1 = switch on, bit 0 = switch 1
	input       [7:0] pot_y,      // POKEY counts of the stick
	input       [7:0] pot_x,

	output            ce_half,    // 12.096 MHz, the picture changes on half pixels
	output      [3:0] shade,
	output      [7:0] prom_bg,    // colour PROM outputs
	output      [7:0] prom_r,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,
	output reg  [8:0] h,
	output      [7:0] vpos,

	output reg  [7:0] out0,       // coin counters 0 and 1, start lamp 6
	output     [15:0] vol0, vol1,
	output            pokey_ce
);

////////////////////   CLOCKS AND COUNTERS   ////////////////////

reg [2:0] sub = 0;
reg [7:0] v = 0;
initial h = 9'd128;
wire [8:0] hn   = (h == 9'd511) ? 9'd128 : h + 1'd1;
wire edge_px  = (sub == 7);          // start of a pixel: 1H.. change, 6MHZ falls
wire edge_mid = (sub == 3);          // 6MHZ rises
assign ce_half = (sub[1:0] == 3);
assign vpos = v;

always @(posedge clk) begin
	sub <= sub + 1'd1;
	if (edge_px) h <= hn;
end

// N4 and M4: vertical blanking, reset and sync from a PROM
reg        vbl = 0, vbl_d = 0, vrst_n = 1, vs = 0;
wire       new_line = edge_px && (hn == 9'd128);
wire [7:0] n4;
always @(posedge clk) if (new_line) begin
	v      <= vrst_n ? v + 1'd1 : 8'd0;
	vbl    <= n4[3];
	vbl_d  <= vbl;
	vrst_n <= ~n4[2];               // the board uses the inverted output
	vs     <= n4[0];
end
wire vbl_n = ~vbl & ~vbl_d;          // /VBLANK*

// L2: horizontal sync from 176 to 207
assign hsync = (h >= 9'd176) && (h < 9'd208);
assign vsync = vs;

// L3: 256H DEL
reg hdel = 0;
always @(posedge clk) if (edge_px && hn[2:0] == 3'd4) hdel <= hn[8];

// The board blanks by row at 128, 4 pixels before the row ends: the last row is
// short. For the turned picture that is the first one.
reg first_end = 0;
always @(posedge clk) if (edge_px) begin
	if (hn == 9'd128) first_end <= vbl_n && (v == 8'd1);
	if (hn == 9'd132) first_end <= 0;
end
reg  vis_d = 0;
always @(posedge clk) if (edge_px && hn == 9'd127 + 9'd256) vis_d <= vbl_n;
wire row_end   = (h[8:2] == 7'b0100000);
wire vis       = !turn_v ? vbl_n : row_end ? vis_d & ~first_end : vbl_n;
wire blanket_n = hdel & vis;
assign hblank = ~hdel;
assign vblank = ~vbl_n;

wire setup   = ~h[8];
wire h_load  = h[8] & ~hdel;
wire scan_clr = h_load & h[1];

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
wire        cpu_we;
reg   [7:0] cpu_di;
reg         irq_n = 1;

// The cycle ends when 2H falls. Writes happen in its last pixel.
reg [4:0] div24 = 0;
always @(posedge clk) div24 <= (div24 == 5'd23) ? 5'd0 : div24 + 1'd1;
wire cpu_ce = (SIM_MAME ? div24 == 5'd23 : edge_px && (h[1:0] == 3)) && !pause;
wire wr     = (SIM_MAME ? div24 == 5'd19 : edge_mid && (h[1:0] == 3)) && cpu_we && !pause;
assign pokey_ce = cpu_ce;

// J3 counts pictures without a watchdog write. Counts 8 and 9 hold the reset.
reg [3:0] wdog = 9;
reg       v7_old = 0;
wire      cpu_reset = wdog[3];

cpu6502 cpu
(
	.clk(clk), .ce(cpu_ce), .reset(cpu_reset | reset), .irq_n(irq_n), .nmi_n(1'b1),
	.addr(a), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .sync()
);

wire [2:0] page = a[14:12];
wire cs_ram = (page == 0);
wire wr_vid = wr && (page == 1);
wire wr_io  = wr && (page == 2);
wire wr_hstart = wr_vid && (a[11:9] == 0);
wire wr_delta  = wr_vid && (a[11:9] == 1);
wire wr_vss    = wr_vid && (a[11:9] == 2);
wire wr_col    = wr_vid && (a[11:9] == 3);
wire wr_mot0   = wr_vid && (a[11:9] == 4);
wire wr_mot1   = wr_vid && (a[11:9] == 5);
wire wr_moth   = wr_vid && (a[11:9] == 6);
wire wr_alpha  = wr_vid && (a[11:9] == 7);
wire wr_wdog   = wr_io && (a[11:10] == 0);
wire wr_ack    = wr_io && (a[11:10] == 1);
wire wr_out0   = wr_io && (a[11:10] == 2);
wire wr_mobj   = wr_io && (a[11:10] == 3);

wire [7:0] ram_do, rom_do, pok0_do, pok1_do;
wire [7:0] r12 = {vbl, in0[6:0]};

// Nothing drives the bus at the write-only places and for bits 0-6 of the
// switches: the last byte, the high half of the address, stays on it.
always_comb begin
	case (page)
		0: cpu_di = ram_do;
		1: cpu_di = a[15:8];
		2: cpu_di = (a[11:10] == 0) ? {r12[a[2:0]], a[14:8]} : a[15:8];
		3: cpu_di = pok0_do;
		4: cpu_di = pok1_do;
		default: cpu_di = rom_do;
	endcase
end

initial out0 = 0;
always @(posedge clk) begin
	v7_old <= v[7];
	if (wr_wdog) wdog <= 0;
	else if (v7_old && !v[7] && !pause) wdog <= (wdog == 9) ? 4'd0 : wdog + 1'd1;

	// L3: rows 48, 112, 176 and 240
	if (wr_ack) irq_n <= 1;
	else if (new_line && vrst_n && (v[5:0] == 6'd47)) irq_n <= 0;

	if (wr_out0) out0 <= cpu_do;
	if (reset) begin wdog <= 9; irq_n <= 1; out0 <= 0; end
end

////////////////////   SOUND AND SWITCHES   ////////////////////

wire [7:0] pot0[0:7];
wire [7:0] pot1[0:7];
genvar g;
generate
	for (g = 0; g < 8; g = g + 1) begin : b4 assign pot0[g] = dsw_b4[g] ? 8'd255 : 8'd0; end
	for (g = 3; g < 8; g = g + 1) begin : b3 assign pot1[g] = dsw_b3[7 - g] ? 8'd255 : 8'd0; end
endgenerate
assign pot1[0] = pot_y;
assign pot1[1] = pot_x;
assign pot1[2] = 8'd0;               // restarts the ramp the stick is compared with

wire [7:0] all0, all1;
pokey pokey0
(
	.clk(clk), .ce(cpu_ce), .reset(reset), .addr(a[3:0]), .din(cpu_do),
	.we(cpu_we && page == 3), .dout(pok0_do), .pot(pot0), .vol(vol0)
);
pokey pokey1
(
	.clk(clk), .ce(cpu_ce), .reset(reset), .addr(a[3:0]), .din(cpu_do),
	.we(cpu_we && page == 4), .dout(pok1_do), .pot(pot1), .vol(vol1)
);

////////////////////   PROGRAM MEMORY   ////////////////////

dpram #(10) ram
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(wr && cs_ram), .a_dout(ram_do),
	.b_addr(10'd0), .b_dout()
);

reg [7:0] rom[0:12287];
reg [7:0] rom_q;
wire [13:0] rom_a = {a[13:12] - 2'd1, a[11:0]};
always @(posedge clk) begin
	if (rom_wr && rom_addr < 14'h3000) rom[rom_addr] <= rom_data;
	rom_q <= rom[rom_a];
end
assign rom_do = rom_q;

////////////////////   OBJECT MEMORY   ////////////////////

// Which row the picture circuit works on. Turned, row 0 of the picture
// becomes the last one.
localparam [7:0] V_TOP = 8'd1, V_BOTTOM = 8'd239;
// The motion object of a row is set up one row earlier, so row 0 counts too.
wire       turn = turn_v && (vbl_n || v == 8'd0);
wire [7:0] vg   = turn ? V_TOP + V_BOTTOM - v : v;

// Video address, used while 2H is low. In the setup part 4H picks objects
// 16-31, in the picture part it picks start or stop.
wire       h4 = h[2];
wire       swap = ~h4 & vbl;
wire       m4h  = (h4 & ~h[8]) | ~h[7];
wire [4:0] mad  = {m4h, h[6:3]};
wire       mad5 = ((h4 | ~h[8]) ^ v[0]) & ~swap;

wire [6:0] vid_h  = {swap, mad5, mad};
wire [5:0] vid_v  = {h4, mad};
wire [5:0] vid_d  = {~h[8], mad};

wire       bphi2 = h[1] | (SIM_MAME != 0);
wire [7:0] h_q, vss_q;
wire [3:0] del_q;
reg  [7:0] cur_h = 0;                // D5
reg  [3:0] col = 0;                  // A5, COL/SHAD
reg  [7:0] vlim = 0;                 // D7
wire [7:0] h_sum = cur_h + {{4{col[3]}}, col};   // B5 and C5
reg        begun = 1;                // K8
wire       vert_end = ({1'b0, v} + {1'b0, vlim}) > 9'd255;

// Sequence for the turned picture, see below
reg  [6:0] t_ha;
reg  [5:0] t_va, t_da;

wire       rewr = hdel & begun & h[2] & ~h[1] & h[0] & (sub == 2);
wire [6:0] ha = bphi2 ? {a[7], a[5:0]} : turn & setup ? t_ha : vid_h;
wire [5:0] va = bphi2 ? {a[7], a[4:0]} : turn & setup ? t_va : vid_v;
wire [5:0] da = bphi2 ? {a[7], a[4:0]} : turn & setup ? t_da : vid_d;

spram #(7) e6 (.clk(clk), .addr(ha), .din(bphi2 ? cpu_do : h_sum), .we(wr_hstart | rewr), .dout(h_q));
spram #(6) c6 (.clk(clk), .addr(va), .din(cpu_do), .we(wr_vss), .dout(vss_q));
spram #(6, 4) b6 (.clk(clk), .addr(da), .din(cpu_do[3:0]), .we(wr_delta), .dout(del_q));

// R10
reg [4:0] act_add = 0;
reg       r10_256 = 0, r10_4 = 0;
wire      latch_n = r10_256 & r10_4;             // no BPHI2A in the second half of the 8

// P10: which objects cover the next row
reg [31:0] active = 0;
wire       moet_b = active[act_add];
reg        t_active = 0;
wire       moet = turn ? t_active : moet_b;

reg [7:0] t_cur = 0;
reg [3:0] t_col = 0;
wire [7:0] alpha_q;
reg  [7:0] alpha = 0;                // D10

always @(posedge clk) begin
	if (edge_px) begin
		if (hn[0]) begin act_add <= mad; r10_256 <= h[8]; r10_4 <= h[2]; end
		if (hn[1:0] == 2) begin
			vlim <= vss_q;
			if (!latch_n) begin
				alpha <= alpha_q;
				if (turn && setup) begin cur_h <= t_cur; col <= t_col; end
				else begin cur_h <= h_q; col <= del_q; end
			end
		end
	end
	if (vbl) col <= 0;
	if (edge_mid && h[2:0] == 3) begun <= vert_end;
	if (vbl) begun <= 1;
	if (sub == 5 && h[2:0] == 7 && hdel) active[act_add] <= begun & ~vert_end;
end

// Turned picture: the rows come in the wrong order for adding up the slope, so
// the column is worked out for each row: start + slope * rows since the start.
// The motion object goes through one more latch, so it is a row further on.
// In the setup part each object has two pixels (16 clocks) for its 5 reads.
wire [3:0] t_n   = {h[0], sub};
wire       is_mob = (mad == 5'd2);
wire [7:0] t_row = vg - (is_mob ? 8'd3 : 8'd1);
reg  [7:0] t_start, t_vs, t_slope;
wire [8:0] t_sum_s = {1'b0, t_row} + {1'b0, t_vs};
wire [8:0] t_sum_e = {1'b0, t_row} + {1'b0, vss_q};
reg  [7:0] t_mul;
reg        t_active_n = 0;

always_comb begin
	t_ha = {2'b10, mad};
	t_va = {(t_n >= 4), mad};
	t_da = {(t_n >= 4), mad};
end

always @(posedge clk) begin
	case (t_n)
		3: begin t_start <= h_q; t_vs <= vss_q; t_slope <= {{4{del_q[3]}}, del_q}; end
		5: t_mul <= t_slope * t_sum_s[7:0];
		8: begin
			t_cur <= t_start + t_mul;
			t_col <= del_q;
			if (setup && !h[1]) t_active_n <= t_sum_s[8] & ~t_sum_e[8];
		end
		default: ;
	endcase
	if (edge_px && hn[1:0] == 2) t_active <= t_active_n;
end


////////////////////   LINE BUFFER   ////////////////////

// P8 (8): objects 0 to 2 don't go into the line buffer
wire small_obj = setup && (h[6:5] == 0) && (h[4:3] != 3);
wire line_supp = small_obj & ~h4;

reg  [7:0] lb_cnt = 0;               // M8 and L8
reg        lb_sel = 0;               // K8 (6)
wire [3:0] lb_q;
reg  [3:0] k9 = 0, line_col = 0;     // J9

dpram #(8, 4) lbuf
(
	.clk(clk), .a_addr(lb_cnt), .a_din(hdel ? 4'hF : col), .a_we(lb_sel && sub == 1), .a_dout(),
	.b_addr(lb_cnt), .b_dout(lb_q)
);

always @(posedge clk) begin
	if (edge_mid) begin
		lb_cnt <= scan_clr ? 8'd0 : hdel ? lb_cnt + 1'd1 : cur_h;
		lb_sel <= hdel | ((h[1:0] == 3) & setup & moet & ~line_supp);
	end
	if (edge_px) begin
		k9 <= lb_sel ? lb_q : 4'd0;
		if (k9 != 4'hF) line_col <= k9;
	end
	if (!blanket_n) line_col <= 0;
end

////////////////////   SHELLS   ////////////////////

wire mover = edge_px && small_obj && (h[2:0] == 3);
reg  [2:0] pic0 = 0, pic1 = 0;       // B7 and A7
reg  [3:0] row0 = 0, row1 = 0;
reg        en0 = 0, en1 = 0;
reg  [7:0] sh0 = 0, sh1 = 0;         // E8/C8 and F8/D8
reg  [3:0] b9 = 0, a9 = 0;
wire [7:0] b8_q, a8_q;
wire       win0 = blanket_n & en0 & ((&sh0[7:4]) | out0[3]);
wire       win1 = blanket_n & en1 & ((&sh1[7:4]) | out0[4]);
wire       mot0 = b9[3] & win0, mot1 = a9[3] & win1;

rom8 #(9) b8 (.clk(clk), .wr(rom_wr && rom_addr[13:9] == 5'b11011), .wa(rom_addr[8:0]), .wd(rom_data), .addr({pic0, row0, sh0[3:2]}), .q(b8_q));
rom8 #(9) a8 (.clk(clk), .wr(rom_wr && rom_addr[13:9] == 5'b11010), .wa(rom_addr[8:0]), .wd(rom_data), .addr({pic1, row1, sh1[3:2]}), .q(a8_q));

// A10 and C9: noise, makes shell 1 sparkle
reg [15:0] spark = 0;
wire spark0 = spark[15], spark1 = spark[2];

// The last row counts 252 of its 256 pixels (or the first one, turned), so the
// shells move on by 4 pixels with each picture until the program sets their
// place again. In Pause it can't: keep what they had where the picture starts.
wire        pic_start = (sub == 5) && (h == 9'd258) && vbl_n && (v == V_TOP);
reg         new0 = 0, new1 = 0;      // set by the program since then
reg   [7:0] sh0_first = 0, sh1_first = 0;
reg  [15:0] spark_first = 0;

always @(posedge clk) begin
	if (mover && h[4:3] == 0) begin pic0 <= col[2:0]; en0 <= moet; row0 <= cur_h[3:0]; end
	if (mover && h[4:3] == 1) begin pic1 <= col[2:0]; en1 <= moet; row1 <= cur_h[3:0]; end

	if (edge_mid) begin
		if (blanket_n) begin sh0 <= sh0 + 1'd1; sh1 <= sh1 + 1'd1; end
		b9 <= (sh0[1:0] == 0) ? b8_q[3:0] : {b9[2:0], 1'b0};
		a9 <= (sh1[1:0] == 0) ? a8_q[3:0] : {a9[2:0], 1'b0};
	end
	if (!win0) b9 <= 0;
	if (!win1) a9 <= 0;

	if (edge_px && hn[1:0] == 2) spark <= {spark[14:0], ~(spark[0] ^ spark[15])};

	// Not on the board: in Pause every picture starts with the same values
	if (pic_start) begin
		new0 <= 0;
		new1 <= 0;
		if (pause && !new0) sh0 <= sh0_first;
		else sh0_first <= sh0;
		if (pause && !new1) begin sh1 <= sh1_first; spark <= spark_first; end
		else begin sh1_first <= sh1; spark_first <= spark; end
	end

	if (wr_mot0) begin sh0 <= cpu_do; new0 <= 1; end
	if (wr_mot1) begin sh1 <= cpu_do; spark <= 0; new1 <= 1; end
end

wire [1:0] mcol = {(mot1 & spark1) | mot0, (mot1 & spark0) | mot0};

////////////////////   MOTION OBJECT   ////////////////////

reg  [7:0] k7 = 0, k6 = 0;           // row, off, blank
reg  [7:0] mob_h = 0;                // N5
wire [7:0] mob_q;
wire [9:0] mob_va = {k6[7:2], h[6:3]};

spram #(10) m6
(
	.clk(clk), .addr(bphi2 ? a[9:0] : mob_va), .din(cpu_do), .we(wr_mobj), .dout(mob_q)
);

reg  [7:0] n6[0:15];                 // one row of runs
reg  [3:0] k5 = 0;
reg  [7:0] len = 0;                  // P6 and P7
reg  [2:0] r7 = 0;                   // end, colour
wire [7:0] run     = h_load ? 8'hFF : ~n6[k5];
wire       len_rip = (len == 8'hFF);
wire       len_ld  = len_rip & ~r7[2];
wire       last    = ((k5 == 4'hF) & len_ld) | (run == 8'd0);
wire       mob_clr_n = k6[0] & blanket_n;
wire [1:0] mot_vid = r7[2] ? 2'd0 : r7[1:0];

always @(posedge clk) begin
	// For the same reason the board never shows it in the first visible row. Turned, that is the last one.
	if (mover && h[4:3] == 2) k7 <= {cur_h[7:2], ~moet, turn_v ? turn && v < V_BOTTOM - 8'd1 : vbl_n};
	if (edge_px && hn == 9'd132) k6 <= k7;
	if (sub == 5 && h[2:0] == 5 && setup) n6[k5] <= mob_q;

	if (edge_mid) begin
		if (!hdel) k5 <= h[6:3];
		else if (len_ld) k5 <= k5 + 1'd1;
		if (scan_clr) len <= mob_h;
		else if (len_ld) len <= {2'b11, run[5:0]};
		else len <= len + 1'd1;
		if (len_ld && !k6[1]) r7 <= {last, run[7:6]};
	end
	if (scan_clr) k5 <= 0;
	if (!mob_clr_n) r7 <= 0;
	if (wr_moth) mob_h <= cpu_do;
end

////////////////////   CHARACTERS   ////////////////////

wire [7:0] al_va = {h[5:3], vg[7:3]};
wire [7:0] c10_q;
reg  [3:0] b10 = 0;
reg  [1:0] hilite = 0;               // D9
wire       al_load = h[7] & h[6] & h[1] & h[0];

spram #(8) e9 (.clk(clk), .addr(bphi2 ? a[7:0] : al_va), .din(cpu_do), .we(wr_alpha), .dout(alpha_q));
rom8 #(10) c10 (.clk(clk), .wr(rom_wr && rom_addr[13:10] == 4'b1100), .wa(rom_addr[9:0]), .wd(rom_data), .addr({alpha[5:0], vg[2:0], h[2]}), .q(c10_q));

always @(posedge clk) begin
	if (edge_mid) begin
		b10 <= al_load ? c10_q[3:0] : {b10[2:0], 1'b0};
		if (al_load) hilite <= alpha[7:6];
	end
	if (!blanket_n) begin b10 <= 0; hilite <= 0; end
end
wire alphavid = b10[3];

////////////////////   PRIORITY AND COLOUR   ////////////////////

wire [9:0] pa = rom_addr[9:0] - 10'h140;       // 3940-3D3F
wire [7:0] h9_q;
rom8 #(10) h9
(
	.clk(clk), .wr(rom_wr && rom_addr >= 14'h3940 && rom_addr < 14'h3D40), .wa(pa), .wd(rom_data),
	.addr({hilite, mcol, mot_vid, line_col}), .q(h9_q)
);

wire [7:0] sa = rom_addr[7:0] - 8'h40;         // 3840-393F
rom8 #(8) n4_rom
(
	.clk(clk), .wr(rom_wr && rom_addr >= 14'h3840 && rom_addr < 14'h3940), .wa(sa), .wd(rom_data),
	.addr({vbl, v[7:5], v[3:0]}), .q(n4)
);

reg        alpha_d = 0;
wire [3:0] pen = (!vis | (!vbl_n & wr_col)) ? a[3:0] : alpha_d ? 4'd4 : h9_q[3:0];
reg  [7:0] cram[0:15];               // H11 and F11, their outputs are inverted
reg  [7:0] color = 0, color_q = 0;
always @(posedge clk) begin
	alpha_d <= alphavid;
	if (wr_col) cram[pen] <= cpu_do;
	color <= ~cram[pen];
end

rom8 #(5) d11 (.clk(clk), .wr(rom_wr && rom_addr[13:5] == 9'b111000000), .wa(rom_addr[4:0]), .wd(rom_data), .addr({~vis, color[3:0]}), .q(prom_bg));
rom8 #(5) c11 (.clk(clk), .wr(rom_wr && rom_addr[13:5] == 9'b111000001), .wa(rom_addr[4:0]), .wd(rom_data), .addr({~vis, color[3:0]}), .q(prom_r));
reg [3:0] shade_r = 0;
always @(posedge clk) begin shade_r <= color[7:4]; color_q <= vis ? color : 8'd0; end
assign shade = shade_r;

endmodule
