//============================================================================
//  Zaccaria 1B11106 game board and 1B11107 sound board: Cat'n Mouse (1982)
//
//  clk is 57.27 MHz, 4 times the crystal. Processor clk / 32, dots clk / 12.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The interrupt and SENSE are the 42 lines of the vertical reset, from the schematics of the
// sister board Lazarian; this differs from MAME, which uses 65 lines of blanking.
//
// The processor runs at 1.79 MHz, from the schematics of Lazarian; this differs from MAME,
// which has 3.58 MHz.
module catnmouse_board #(parameter MAME = 0,     // simulation only: line by line and interrupts at MAME's times
                         parameter RETC_LONG = MAME,     // simulation only: the longer returns of MAME's 2650
                         parameter MAME_PIC = MAME)      // simulation only: MAME's places for the layers
(
	input             clk,
	input             reset,
	input             pause,

	input             osd_flip,     // added: turn the picture
	input             fast,         // added: 284 instead of 312 lines
	input             short_pic,    // added: dots of 11 instead of 12 clk, the picture ends 244 clk earlier

	// 0000 program (22K), 6000 characters (6K), 8000 object (4K), 9000 PLA, A000 sound (12K)
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] row0,         // all active low
	input       [7:0] row1,
	input       [7:0] row2,
	input       [7:0] sw1,
	input       [7:0] sw2,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	input             sim_cpu,      // only with MAME = 1
	input             sim_raster,
	input             sim_sense,
	input             sim_irq,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio
);

reg rst = 1;
always @(posedge clk) rst <= reset;

// ---------------------------------------------------------------- raster
//
// The sync chip (2621, PAL) counts 227 periods of 16 clk per line and 312
// lines. 44 periods are the horizontal reset, 42 lines the vertical reset.
// The dots start again with the end of each horizontal reset.
//
//   clk in the line   0-2927 picture (244 dots), 3008-3279 sync
//   lines             8-254 picture, 270-311 vertical reset, 280-284 sync

localparam [11:0] H_TOTAL = 12'd3632, H_PIC = 12'd2928, HS_START = 12'd3008, HS_LEN = 12'd272;

wire        run_raster = (MAME == 0) || sim_raster;
reg  [11:0] hc = 0;
reg   [8:0] vc = 0;
reg   [3:0] sub = 0;                // clk in the dot
reg   [7:0] hd = 8'd8;              // dot
wire        h_end = (hc == H_TOTAL - 1'd1);
wire  [8:0] v_total = fast ? 9'd284 : 9'd312;
wire  [8:0] v_reset = v_total - 9'd42;                    // the program needs all of its 42 lines
wire  [8:0] v_next = (vc >= v_total - 1'd1) ? 9'd0 : vc + 1'd1;
reg         narrow = 0;
wire  [3:0] dot_end = narrow ? 4'd10 : 4'd11;
wire        hb = (hc >= (narrow ? 12'd2684 : H_PIC));     // 244 dots
wire        vb = (vc < 9'd8) || (vc > 9'd254);

always @(posedge clk) if (run_raster) begin
	hc <= h_end ? 12'd0 : hc + 1'd1;
	if (h_end) begin vc <= v_next; sub <= 0; hd <= 8'd8; end
	else if (sub == dot_end) begin sub <= 0; hd <= hd + 1'd1; end
	else sub <= sub + 1'd1;
end
assign ce_pix = run_raster && (sub == dot_end);

wire vrst = (MAME_PIC != 0) ? vb : (vc >= v_reset);     // MAME uses its blanking time
reg  vrst_old;
always @(posedge clk) vrst_old <= vrst;

// the board's counters, turned if wanted
reg  flip = 0;
always @(posedge clk) if (vb) flip <= osd_flip;
always @(posedge clk) if (vb && hc >= H_PIC) narrow <= short_pic;
wire [7:0] h  = flip ? 8'd3 - hd : hd;                   // 8-251: 259 - h
wire [8:0] v  = flip ? 9'd262 - vc : vc;
wire [8:0] nv = flip ? 9'd262 - v_next : v_next;

wire line_prep = run_raster && (hc == H_PIC + 12'd8);

// ---------------------------------------------------------------- processor

reg  [4:0] cdiv = 0;
reg        ce_cpu = 0;
always @(posedge clk) begin
	if (MAME == 0) begin
		cdiv <= cdiv + 1'd1;
		ce_cpu <= (cdiv == 5'd31) & ~pause;
	end
	else begin
		cdiv <= sim_cpu ? ((cdiv == 5'd3) ? 5'd0 : cdiv + 1'd1) : cdiv;
		ce_cpu <= sim_cpu && cdiv == 5'd3;
	end
end

wire [14:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        cpu_rd, cpu_wr, cpu_mem, cpu_ext, inta, opcode;
reg         irq;
s2650 #(.RETC_LONG(RETC_LONG)) cpu
(
	.clk(clk), .reset(rst), .ce(ce_cpu),
	.addr(a), .dout(cpu_do), .din(cpu_di), .rd(cpu_rd), .wr(cpu_wr),
	.mem(cpu_mem), .ext(cpu_ext), .dc(), .opcode(opcode),
	.int_req((MAME != 0) ? sim_irq : irq), .inta(inta), .sense((MAME != 0) ? sim_sense : vrst), .flag()
);

always @(posedge clk) begin
	if (rst || (inta && cpu_rd)) irq <= 0;
	if (vrst && !vrst_old && !rst && !pause) irq <= 1;
end

// ---------------------------------------------------------------- memory
//
//   0000-13FF, 2000-33FF, 3800-3BFF and the same + 4000: program
//   1500, 1600, 1700 object chips
//   1800 characters or effects, write only, chosen by CNT NAV bit 4
//   1C00 work RAM
//   1400-1FFF appears in every 8K

wire mem_wr = cpu_wr & cpu_mem & ~inta;
wire mem_rd = cpu_rd & cpu_mem & ~inta;
wire [2:0] k = a[12:10];
wire last_rom = a[13] & (k == 3'd4 || k == 3'd6);        // 2B is twice as large
wire rom_sel = (k < 3'd5) | last_rom;
wire pvi_any = (k == 3'd5);
wire [2:0] pvi_sel;
assign pvi_sel[0] = pvi_any & (a[9:8] == 2'd1);
assign pvi_sel[1] = pvi_any & (a[9:8] == 2'd2);
assign pvi_sel[2] = pvi_any & (a[9:8] == 2'd3);
wire scr_sel = (k == 3'd6);
wire ram_sel = (k == 3'd7);

wire  [3:0] rom_n = a[13] ? 4'd5 + {1'b0, k} : {1'b0, k};
wire [14:0] rom_a = last_rom ? {4'd9 + {3'd0, ~a[11]}, a[14], a[9:0]} : {rom_n, a[14], a[9:0]};

wire [7:0] rom_q, ram_q;
wire [7:0] pvi_q[0:2];
dpram #(15) rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && !rom_addr[15] && rom_addr[14:13] != 2'b11), .a_dout(),
	.b_addr(rom_a), .b_dout(rom_q)
);
dpram #(10) ram
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & ram_sel), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

reg [7:0] cnt_eff = 0, cnt_nav = 0, wcoh = 0, wcov = 0, snd1 = 0, snd2 = 0;
reg [5:0] ct_io = 0;                                      // 0-2 coin counters, 3 player 2, 4-5 input row

reg [7:0] rows;
always @(*) begin
	if (cnt_eff[7]) rows = row2;
	else case (ct_io[5:4])
		2'd0: rows = row0;
		2'd1: rows = row1;
		2'd2: rows = sw1;
		2'd3: rows = sw2;
	endcase
end

always @(posedge clk) begin
	if (inta)            cpu_di <= 8'h0A;
	else if (!cpu_mem)   cpu_di <= (cpu_ext && a[1:0] == 2'd2) ? rows : (cpu_ext && a[1:0] == 2'd0) ? 8'h00 : 8'hFF;
	else if (rom_sel)    cpu_di <= rom_q;
	else if (ram_sel)    cpu_di <= ram_q;
	else if (pvi_sel[0]) cpu_di <= pvi_q[0];
	else if (pvi_sel[1]) cpu_di <= pvi_q[1];
	else if (pvi_sel[2]) cpu_di <= pvi_q[2];
	else                 cpu_di <= 8'hFF;
end

always @(posedge clk) begin
	if (cpu_wr && !cpu_mem && cpu_ext && !a[7]) case (a[2:0])
		3'd0: cnt_eff <= cpu_do;
		3'd1: cnt_nav <= cpu_do;
		3'd2: snd1    <= cpu_do;
		3'd4: wcoh    <= cpu_do;
		3'd5: wcov    <= cpu_do;
		3'd6: ct_io   <= cpu_do[5:0];
		3'd7: snd2    <= cpu_do;
		default: ;
	endcase
	if (rst) begin ct_io <= 0; cnt_eff <= 0; cnt_nav <= 0; wcoh <= 0; wcov <= 0; snd1 <= 0; snd2 <= 0; end
end

wire [9:0] bg_a;
wire [8:0] eff_a;
wire [7:0] bg_q, eff_q;
dpram #(10) characters
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & scr_sel & ~cnt_nav[4]), .a_dout(),
	.b_addr(bg_a), .b_dout(bg_q)
);
dpram #(9) effects
(
	.clk(clk), .a_addr(a[8:0]), .a_din(cpu_do), .a_we(mem_wr & scr_sel & cnt_nav[4]), .a_dout(),
	.b_addr(eff_a), .b_dout(eff_q)
);

// ---------------------------------------------------------------- object chips
//
// An object with HC is seen from h = HC - 8 on. That is MAME's placing, found
// by eye; the diagram gives the clock but not the delays inside the chip.
// MAME starts its line counters with the first line of the picture.

wire [2:0] drawn;
wire [2:0] pcol[0:2];
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : pvi
	wire [2:0] tone;
	s2636 #(.VRLE(MAME == 0), .FIRST((MAME_PIC != 0) ? 8 : 0), .Y0((MAME_PIC != 0) ? 8 : 0)) chip
	(
		.clk(clk), .reset(rst),
		.addr(a[7:0]), .din(cpu_do), .dout(pvi_q[g]), .wr(mem_wr & pvi_sel[g]), .rd(mem_rd & pvi_sel[g]),
		.vrst(vrst), .line_prep(line_prep), .first(v_next == ((MAME_PIC != 0) ? 9'd8 : 9'd0)), .line_off(v_next < 9'd8 || v_next > 9'd254),
		.flip(flip), .line(nv),
		.px({1'b0, h} + 9'd9), .ce(ce_pix & ~hb & ~vb), .drawn(drawn[g]), .color(pcol[g]), .tone(tone[0])
	);
end endgenerate
wire [2:0] pc = ({3{drawn[0]}} & pcol[0]) | ({3{drawn[1]}} & pcol[1]) | ({3{drawn[2]}} & pcol[2]);

// ---------------------------------------------------------------- picture

video #(.MAME(MAME_PIC)) video
(
	.clk(clk), .ce_dot(ce_pix), .ce_pla(sub == dot_end - 4'd3), .eff1_time(hc >= H_TOTAL - 12'd48 && hc < H_TOTAL - 12'd16),
	.h(h), .v((hc >= H_PIC) ? nv : v), .pvi_n({~pc[0], ~pc[1], ~pc[2]}), .blank(hb | vb),
	.bg_a(bg_a), .bg_q(bg_q), .eff_a(eff_a), .eff_q(eff_q),
	.cnt_eff(cnt_eff), .cnt_nav(cnt_nav), .wcoh(wcoh), .wcov(wcov), .nav_bank(snd2[0]), .coarse(1'b1),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.rgb(rgb)
);

// ---------------------------------------------------------------- blanking and sync

wire [11:0] hs_at = HS_START - {{5{h_adj[3]}}, h_adj, 3'd0};
wire  [8:0] vs_at = (fast ? 9'd262 : 9'd280) - {{5{v_adj[3]}}, v_adj};
reg   [8:0] hs_cnt = 0;
reg   [2:0] vs_cnt = 0;
reg         hs = 0, vs = 0;
always @(posedge clk) if (run_raster) begin
	if (hc == hs_at) begin
		hs <= 1; hs_cnt <= HS_LEN[8:0] - 1'd1;
		if (vc == vs_at) begin vs <= 1; vs_cnt <= 3'd4; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vs <= 0;
	end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hs <= 0;
end
always @(posedge clk) if (ce_pix) begin
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

generate if (MAME == 0) begin : snd
sound sound
(
	.clk(clk), .reset(rst), .pause(pause), .board_reset(snd2[7]), .cmd(snd1),
	.rom_wr(rom_wr && rom_addr >= 16'hA000 && rom_addr < 16'hD000), .rom_addr(rom_addr[13:0] - 14'h2000), .rom_data(rom_data),
	.audio(audio)
);
end else assign audio = 0;
endgenerate

endmodule
