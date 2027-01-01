//============================================================================
//  Sun Electronics SIV-01 board (1979)
//
//  Dai 3 Wakusei (Third Planet), Warp-1 and Runaway. Z80 at 2.5 MHz, 1 KB of
//  work RAM, a one bit per pixel screen of 256 x 240 and up to six SN76477.
//
//  clk is 40 MHz, 8 times the pixel clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The colours of Runaway are read from the photo of an original machine's screen on its flyer;
// this differs from MAME, which uses the table of Dai 3 Wakusei.
module siv01_board #(parameter [2:0] STEP = 3'd1)   // more than 1 only to speed up simulation
(
	input             clk,
	input             reset,
	input             pause,

	input             black_white,  // the bootleg has no colours
	input             runaway,      // Runaway has its own colours
	input             protection,   // Warp-1 reads back bit 0 of the first sound port
	input             upright,      // added: never turn the picture for player 2
	input             osd_flip,     // added: turn the picture

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,
	input       [7:0] in1,
	input             white_dip,    // switch 1 or 2: white and yellow instead of cyan and green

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
always @(posedge clk) div <= div + STEP;
assign ce_pix = (div == 3'd0 - STEP);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

reg rst_n = 0;
always @(posedge clk) rst_n <= ~reset;

// A pause starts and ends right after the end of the picture, so it always lasts
// whole screens and the game goes on in step with its interrupt.
reg  run = 1;
always @(posedge clk) begin
	if (!rst_n) run <= 1;
	else if (ce_pix && h == 9'd1 && v == 9'd248) run <= ~pause;
end
wire cpu_cen_p = ce_pix &  h[0] & run;
wire cpu_cen_n = ce_pix & ~h[0] & run;

// ---------------------------------------------------------------- CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         int_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(cpu_cen_p), .CEN_n(cpu_cen_n),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// One interrupt per screen, at the end of the picture. It stays until it is taken.
reg vb_old;
wire screen_end = vb & ~vb_old & (v > 9'd128);
always @(posedge clk) begin
	vb_old <= vb;
	if (!rst_n || (!iorq_n && !m1_n)) int_n <= 1;
	else if (screen_end) int_n <= 0;
end

// ---------------------------------------------------------------- memory

wire mem_wr   = ~mreq_n & ~wr_n;
wire vram_sel = a[15] & ~a[14];                 // 8000-BFFF
wire io_area  = (a[15:13] == 3'b001);           // 2000-3FFF
wire ram_sel  = io_area & (a[12:10] == 3'd0);   // 2000-23FF
wire in0_sel  = io_area & (a[12:10] == 3'd1);   // 2400-27FF
wire in1_sel  = io_area & (a[12:10] == 3'd2);   // 2800-2BFF
wire snd1_sel = io_area & (a[12:10] == 3'd4);   // 3000
wire snd2_sel = io_area & (a[12:10] == 3'd5);   // 3400
wire snd3_sel = io_area & (a[12:10] == 3'd6);   // 3800

wire [7:0] rom_q, ram_q;
dpram #(13) rom
(
	.clk(clk),
	.a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(),
	.b_addr(a[12:0]), .b_dout(rom_q)
);

dpram #(10) ram
(
	.clk(clk),
	.a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & ram_sel), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

// Four chips of 16K x 1, so the upper half of the byte does not exist.
wire  [3:0] vram_q, vid_q;
reg  [13:0] vid_a;
dpram #(14, 4) vram
(
	.clk(clk),
	.a_addr(a[13:0]), .a_din(cpu_do[3:0]), .a_we(mem_wr & vram_sel), .a_dout(vram_q),
	.b_addr(vid_a), .b_dout(vid_q)
);

always @(posedge clk) begin
	if (!iorq_n)        cpu_di <= 8'hFF;
	else if (vram_sel)  cpu_di <= {4'h0, vram_q};
	else if (ram_sel)   cpu_di <= ram_q;
	else if (in0_sel)   cpu_di <= in0 ^ {3'b000, protection & snd1[0], 4'h0};
	else if (in1_sel)   cpu_di <= in1;
	else if (!a[15:13]) cpu_di <= rom_q;
	else                cpu_di <= 8'h00;
end

// ---------------------------------------------------------------- sound and picture ports

reg [7:0] snd1, snd2, snd3;
reg       snd_wr, snd2_wr, snd3_wr;
always @(posedge clk) begin
	snd_wr  <= mem_wr;
	snd2_wr <= mem_wr & ~snd_wr & snd2_sel;
	snd3_wr <= mem_wr & ~snd_wr & snd3_sel;
	if (!rst_n) {snd1, snd2, snd3} <= 0;
	else if (mem_wr) begin
		if (snd1_sel) snd1 <= cpu_do;
		if (snd2_sel) snd2 <= cpu_do;
		if (snd3_sel) snd3 <= cpu_do;
	end
end

sound #(STEP) sound
(
	.clk(clk), .reset(~rst_n), .pause(~run), .bootleg(black_white),
	.port1(snd1), .port2(snd2), .port3(snd3), .port2_wr(snd2_wr), .port3_wr(snd3_wr),
	.audio(audio)
);

// ---------------------------------------------------------------- picture

// The board turns the picture itself for player 2.
reg flip, red_all, red_top;
always @(posedge clk) if (vb) begin
	flip    <= (snd2[4] & ~upright) ^ osd_flip;
end
always @(posedge clk) begin
	red_all <= ~snd2[5];
	red_top <=  snd2[6];
end

// Each fetch takes 4 pixels, the left one in bit 0. The address of the next
// four is ready 4 pixels ahead.
wire       last_cell = (h[8:2] == 7'd79);
wire [5:0] next_x = last_cell ? 6'd0 : h[7:2] + 1'd1;
wire [7:0] next_y = last_cell ? v[7:0] + 1'd1 : v[7:0];
always @(posedge clk) vid_a <= {next_y, next_x} ^ {14{flip}};

reg [3:0] dots;
reg [8:0] col_a;         // row and column of the cell the dots came from
always @(posedge clk) if (ce_pix && h[1:0] == 2'd3) begin
	dots  <= vid_q;
	col_a <= {vid_a[13:11], vid_a[5:0]};
end
wire dot = dots[h[1:0] ^ {2{flip}}];

// The colour depends on the place on the screen and turns with the picture.
// Bits: green, red, blue. The first column is one cell wide, the others eight.
wire [2:0] row  = col_a[8:6];
wire [5:0] cell_x = col_a[5:0];
wire [6:0] zone = cell_x + 7'd7;
reg  [2:0] color;
always @(*) begin
	case (zone[6:3])
		4'd3, 4'd5: color = 3'd3;
		4'd4:       color = {1'b1, white_dip, (row != 3'd3 && row != 3'd4)};
		4'd6:       color = 3'd2;
		4'd8:       color = 3'd4;
		default:    color = 3'd6;
	endcase
	if (row >= 3'd5 && cell_x < 6'd3) color = 3'd3;
	// Runaway: read from the photo of the screen on the original flyer.
	if (runaway) begin
		color = (cell_x < 6'd8) ? 3'd4 : (cell_x < 6'd24) ? 3'd6 : (cell_x < 6'd44) ? 3'd5 : 3'd4;
		if (row == 3'd3 || row == 3'd4) color = (cell_x >= 6'd24 && cell_x < 6'd42) ? 3'd3 : 3'd6;
	end
	if (red_top && (cell_x == 6'd3 || cell_x == 6'd4)) color = 3'd2;
	if (red_all) color = 3'd2;
	if (black_white) color = 3'd7;
end

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb | ~dot) ? 24'd0 : {{8{color[1]}}, {8{color[2]}}, {8{color[0]}}};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

endmodule
