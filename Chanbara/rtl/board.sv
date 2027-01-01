//============================================================================
//  Data East DE-0207-0: Chanbara (1985)
//
//  One MC68B09E at 1.5 MHz and one YM2203. The timers of the YM2203 make the only
//  interrupt, and its two ports hold the scroll position, the flip bit and the ROM bank.
//
//  clk is 48 MHz, 4 times the crystal of the board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The sound interrupt comes every 2321 us, near the 2346 us of a recording of a real board;
// this differs from MAME, which takes 2700 us.
module board
#(parameter MAME_BUSY = 0)        // 1 only to compare with MAME, see the busy flag below
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // clk, only when the part has something to do
	input             fm_clk,
	output            cpu_go,
	output            fm_go,
`endif
	input             reset,
	input             pause,

	// 00000 program CP01, CP00  08000 banked CP02  10000 text CP12
	// 12000 background CP14  14000 background CP13  18000 sprites, 3 x 48 KB
	// 3C000 colour PROMs, red green blue
	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,          // 2000
	input       [6:0] in_sys,       // 2001, bit 7 is the blanking. Low = pressed
	input       [7:0] in_p2,        // 2002
	input       [7:0] in_p1,        // 2003

	input             turn,         // added: turns the picture by 180 degrees
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [4:0] count = 0;                // one cycle of the processor
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
assign ce_pix  = (div == 3'd7);

reg run = 0;                        // the pause starts and ends between two cycles
always @(posedge clk) if (count == 5'd31) run <= ~pause;
wire e_fall = run && count == 5'd31;
wire q_fall = run && count == 5'd23;
wire fm_cen = run && count == 5'd31;

reg [9:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (count == 5'd31 && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// The simulation runs these parts' clocks only when they have something to do
`ifndef VERILATOR
wire cpu_clk = clk, fm_clk = clk;
`else
assign cpu_go = e_fall | q_fall;
assign fm_go  = ~rst_n | (count[4:1] == 4'd15) | (count == 5'd16) | (count == 5'd17);
`endif

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// ---------------------------------------------------------------- processor

wire [15:0] cpu_a;
wire  [7:0] cpu_do;
wire        cpu_rnw, ym_irq_n;
reg   [7:0] cpu_di;
mc6809i cpu
(
	.D(cpu_di), .DOut(cpu_do), .ADDR(cpu_a), .RnW(cpu_rnw), .clk(cpu_clk), .cen_E(e_fall), .cen_Q(q_fall),
	.BS(), .BA(), .nIRQ(ym_irq_n), .nFIRQ(1'b1), .nNMI(1'b1), .AVMA(), .BUSY(), .LIC(),
	.nHALT(1'b1), .nRESET(rst_n), .nDMABREQ(1'b1), .RegData()
);

// Address and data are taken over once they are stable
reg [15:0] ma;
reg  [7:0] md;
reg        mwr;                     // high in the second half of a write cycle
always @(posedge clk) begin
	if (count == 5'd12) begin ma <= cpu_a; md <= cpu_do; end
	if (count == 5'd15) mwr <= run & rst_n & ~cpu_rnw;
	if (count == 5'd31) mwr <= 0;
end
wire we = mwr && count == 5'd20;

wire sel_work = ma[15:11] == 5'b00000;          // 0000-07FF
wire sel_txt  = ma[15:10] == 6'b000010;         // 0800-0BFF
wire sel_txtc = ma[15:10] == 6'b000011;         // 0C00-0FFF
wire sel_obj  = ma[15:8]  == 8'h10;             // 1000-10FF
wire sel_bg   = ma[15:9]  == 7'b0001100;        // 1800-19FF
wire sel_bgc  = ma[15:9]  == 7'b0001101;        // 1A00-1BFF
wire sel_in   = ma[15:11] == 5'b00100;          // 2000-2003
wire sel_ym   = ma[15:11] == 5'b00111;          // 3800, 3801
wire sel_bank = ma[15:14] == 2'b01;             // 4000-7FFF

wire [7:0] port_a, port_b;                      // of the YM2203
wire [8:0] scroll   = {port_b[0], port_a};
wire       flip     = port_b[1];
wire       rom_bank = port_b[2];

wire [7:0] work_q, txt_q, txtc_q, obj_q, bg_q, bgc_q, prog_q, bank_q, ym_q;
wire [9:0] txt_a;
wire [8:0] bg_a;
wire [7:0] obj_a, txt_code, txt_attr, bg_code, bg_attr, obj_d;
dpram #(11) work_ram (.clk(clk), .a_addr(ma[10:0]), .a_din(md), .a_we(we & sel_work), .a_dout(work_q), .b_addr(11'd0), .b_dout());
dpram #(10) txt_ram  (.clk(clk), .a_addr(ma[9:0]),  .a_din(md), .a_we(we & sel_txt),  .a_dout(txt_q),  .b_addr(txt_a), .b_dout(txt_code));
dpram #(10) txtc_ram (.clk(clk), .a_addr(ma[9:0]),  .a_din(md), .a_we(we & sel_txtc), .a_dout(txtc_q), .b_addr(txt_a), .b_dout(txt_attr));
dpram #(9)  bg_ram   (.clk(clk), .a_addr(ma[8:0]),  .a_din(md), .a_we(we & sel_bg),   .a_dout(bg_q),   .b_addr(bg_a),  .b_dout(bg_code));
dpram #(9)  bgc_ram  (.clk(clk), .a_addr(ma[8:0]),  .a_din(md), .a_we(we & sel_bgc),  .a_dout(bgc_q),  .b_addr(bg_a),  .b_dout(bg_attr));
dpram #(8)  obj_ram  (.clk(clk), .a_addr(ma[7:0]),  .a_din(md), .a_we(we & sel_obj),  .a_dout(obj_q),  .b_addr(obj_a), .b_dout(obj_d));

rom #(15, 32768) prog_rom (.clk(clk), .wr_a(rom_addr[14:0]), .wr_d(rom_data), .we(rom_wr && rom_addr[17:15] == 3'd0), .a(ma[14:0]), .q(prog_q));
rom #(15, 32768) bank_rom (.clk(clk), .wr_a(rom_addr[14:0]), .wr_d(rom_data), .we(rom_wr && rom_addr[17:15] == 3'd1), .a({rom_bank, ma[13:0]}), .q(bank_q));

// The program reads the busy flag 5 cycles after each write. If it is set by then, the
// interrupt takes so long that the timer misses a step of its slow counter, and the music is
// 15 % slower than on a board. That is what MAME does. A recording of a board fits a flag
// that is not set yet, so it shows a little later here. When exactly is not known.
wire      busy;
generate if (MAME_BUSY) begin : busy_as_mame            // 32 x the prescaler after each data write
	reg [2:0] prescaler = 3'd6;
	reg [7:0] left = 0;
	always @(posedge clk) begin
		if (!rst_n) prescaler <= 3'd6;
		else if (we & sel_ym & ~ma[0]) case (md)
			8'h2D: prescaler <= 3'd6;
			8'h2E: prescaler <= 3'd3;
			8'h2F: prescaler <= 3'd2;
			default: ;
		endcase
		if (we & sel_ym & ma[0]) left <= {prescaler, 5'd0};
		else if (e_fall && left != 0) left <= left - 1'd1;
	end
	assign busy = left != 0;
end else begin : busy_late
	reg [2:0] fresh = 0;
	always @(posedge clk) begin
		if (we & sel_ym & ma[0]) fresh <= 3'd7;
		else if (e_fall && fresh != 0) fresh <= fresh - 1'd1;
	end
	assign busy = ym_q[7] && fresh == 0;
end endgenerate

reg [7:0] in_q;
always @(posedge clk) begin
	case (ma[1:0])
		2'd0: in_q <= dsw;
		2'd1: in_q <= {vb, in_sys};
		2'd2: in_q <= in_p2;
		2'd3: in_q <= in_p1;
	endcase
	if (count == 5'd22)
		cpu_di <= ma[15] ? prog_q : sel_bank ? bank_q : sel_work ? work_q : sel_txt ? txt_q : sel_txtc ? txtc_q :
		          sel_obj ? obj_q : sel_bg ? bg_q : sel_bgc ? bgc_q : sel_in ? in_q : sel_ym ? {ma[0] ? ym_q[7] : busy, ym_q[6:0]} : 8'h00;
end

// ---------------------------------------------------------------- picture

wire [12:0] txt_rom_a, bg_rom2_a;
wire [13:0] bg_rom_a;
wire [15:0] obj_rom_a;
wire  [7:0] txt_rom_q, bg_rom_q, bg_rom2_q, pen;
wire [23:0] obj_rom_q;
rom #(13, 8192)  txt_rom (.clk(clk), .wr_a(rom_addr[12:0]), .wr_d(rom_data), .we(rom_wr && rom_addr[17:13] == 5'd8), .a(txt_rom_a), .q(txt_rom_q));
rom #(13, 8192)  bg_rom2 (.clk(clk), .wr_a(rom_addr[12:0]), .wr_d(rom_data), .we(rom_wr && rom_addr[17:13] == 5'd9), .a(bg_rom2_a), .q(bg_rom2_q));
rom #(14, 16384) bg_rom  (.clk(clk), .wr_a(rom_addr[13:0]), .wr_d(rom_data), .we(rom_wr && rom_addr[17:14] == 4'd5), .a(bg_rom_a),  .q(bg_rom_q));

wire [3:0] part = rom_addr[17:14] - 4'd6;       // 16 KB parts of the sprites
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : plane
	wire [3:0] in_plane = part - 4'd3 * g[3:0];
	rom #(16, 49152) obj_rom
	(
		.clk(clk), .wr_a({in_plane[1:0], rom_addr[13:0]}), .wr_d(rom_data), .we(rom_wr && rom_addr[17:14] >= 4'd6 && in_plane < 4'd3),
		.a(obj_rom_a), .q(obj_rom_q[8*g+:8])
	);
end endgenerate

video video
(
	.clk(clk), .div(div), .h(h), .v(v), .turn(flip ^ turn), .scroll(scroll),
	.txt_a(txt_a), .txt_code(txt_code), .txt_attr(txt_attr), .bg_a(bg_a), .bg_code(bg_code), .bg_attr(bg_attr), .obj_a(obj_a), .obj_q(obj_d),
	.txt_rom_a(txt_rom_a), .txt_rom_q(txt_rom_q), .bg_rom_a(bg_rom_a), .bg_rom_q(bg_rom_q), .bg_rom2_a(bg_rom2_a), .bg_rom2_q(bg_rom2_q),
	.obj_rom_a(obj_rom_a), .obj_rom_q(obj_rom_q), .pen(pen)
);

wire [3:0] c[0:2];
generate for (g = 0; g < 3; g = g + 1) begin : prom
	dpram #(8, 4) ram
	(
		.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr && rom_addr[17:8] == 10'h3C0 + g[9:0]), .a_dout(),
		.b_addr(pen), .b_dout(c[g])
	);
end endgenerate

// three bits for each colour, stretched to the full range
function [7:0] level(input [2:0] n);
	level = {n, n, n[2:1]};
endfunction

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : {level(c[0][2:0]), level(c[1][2:0]), level(c[2][2:0])};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

wire signed [15:0] fm;
wire         [9:0] psg;
jt03 ym
(
	.rst(~rst_n), .clk(fm_clk), .cen(fm_cen | ~rst_n), .din(md), .addr(ma[0]), .cs_n(~sel_ym), .wr_n(~mwr), .dout(ym_q), .irq_n(ym_irq_n),
	.IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(port_a), .IOB_out(port_b), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm), .psg_snd(psg), .snd(), .snd_sample(), .debug_view()
);

// A square wave voice at its loudest is half as loud as an FM voice at the limit of the
// converter, as in MAME. The amplifier is coupled through capacitors, so the level is
// centred slowly.
reg  signed [17:0] raw;
reg  signed [34:0] mean = 0;                                // about 7 Hz
wire signed [17:0] ac = raw - $signed(mean[32:15]);
always @(posedge clk) begin
	raw <= fm + $signed({2'b00, psg, 6'd0});
	if (!rst_n) mean <= {{2{raw[17]}}, raw, 15'd0};
	else if (fm_cen) mean <= mean + ac;
	audio <= !run ? 16'd0 : (ac > 18'sd32767) ? 16'h7FFF : (ac < -18'sd32768) ? 16'h8000 : ac[15:0];
end

endmodule
