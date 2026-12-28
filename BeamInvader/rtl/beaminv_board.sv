//============================================================================
//  Beam Invader family (Teknon Kogyo, 1979) and Dora-chan (Craul Denshi, 1980)
//
//  Z80, 2 KB work RAM, 8 KB bitmap with one bit per pixel. Dora-chan adds a
//  colour PROM, more program and a small protection part.
//
//  ROM image (8000 bytes): the program as the processor sees it, 0000-77ff,
//  and the colour PROM of Dora-chan at 7800.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module beaminv_board
#(
	parameter DW = 4,          // clocks per processor clock, 2^DW. 4 in the core, 2 for a fast simulation
	parameter MAME_TIMING = 0  // simulation only: interrupts exactly as in MAME
)
(
	input             clk,         // 38.928 MHz
	input             reset,
	input             pause,
	input      [15:0] int_at,      // simulation only: fine position of the interrupt and of V128
	input      [15:0] v128_at,

	input       [2:0] game,        // 0 beaminv, 1 pacominv, 2 ctainv, 3 dorachan, 4 worldinv

	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,         // 2400 (not Dora-chan)
	input       [7:0] in0,         // 2800
	input       [7:0] in1,         // Dora-chan 2c00, else paddle of player 1
	input       [7:0] in2,         // paddle of player 2

	input             flip,        // added: turns the picture round
	input             p2_upright,  // added: turns only the picture of player 2 back
	input             overlay,     // coloured sheet of the cabinet
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input       [1:0] shorter,     // added: the dots of a line faster, see video_timing.sv

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output            frame,       // one clock per picture
	output reg        halted,      // Pause is on for this picture
	output      [3:0] lamps        // output 1: start lamps, play, coin counter
);

wire dora = (game == 3'd3);
wire cta  = (game == 3'd2);

////////////////////   CLOCKS   ////////////////////

// 38.928 MHz / 8 = 4.866 MHz pixels, / 16 = 2.433 MHz processor
reg [DW-1:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
wire ce = &div[DW-2:0];
wire ce_n = ce & ~div[DW-1] & ~halted;
wire ce_p = ce &  div[DW-1] & ~halted;

// Pause starts and ends between two pictures: the program stands still for whole
// pictures and does not notice.
initial halted = 0;
always @(posedge clk) if (reset) halted <= 0; else if (frame) halted <= pause;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h, v;
wire [7:0] x;
wire       hb, vb, hs, vs, line_end, restart;
video_timing #(.STEP(4'd1 << (4 - DW))) timing
(
	.clk(clk), .ce(ce), .restart(restart), .tall(dora), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .ce_pix(ce_pix), .x(x),
	.h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
assign frame = MAME_TIMING ? restart : line_end && (v == (dora ? 9'd247 : 9'd231));

// Interrupt at both edges of V128: at line 128 and 128 lines later
wire v128, irq_tick;
generate if (MAME_TIMING) begin : mt
	// MAME: 40550 processor clocks per picture, 256 equal lines, no lines more.
	// It starts just below the visible picture.
	reg [15:0] mc = 0;
	wire [15:0] first = dora ? 16'd39283 : 16'd36749;
	wire tick = &div;
	always @(posedge clk) if (reset) mc <= first; else if (tick) mc <= (mc == 16'd40549) ? 16'd0 : mc + 1'd1;
	assign irq_tick = tick && (mc == (int_at == 0 ? 16'd40549 : int_at - 1'd1) || mc == int_at + 16'd20274);
	assign v128 = (mc >= v128_at + 16'd20275) || (mc < v128_at);
	assign restart = tick && (mc == first - 1'd1);
end else begin : bt
	assign irq_tick = line_end && (v == 9'd127 || v == 9'd255);
	assign v128 = v[7];
	assign restart = 1'b0;
end endgenerate

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, vram_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;

wire mem_wr = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n;

wire cs_ram  = (a[15:11] == 5'b0001_1);
wire cs_vram = (a[15:13] == 3'b010);
wire cs_prg  = (a[15:13] == 3'b000 && a[12:11] != 2'b11) || (a[15:10] == 6'b0010_00)
             || (dora && a[15:13] == 3'b011 && a[12:11] != 2'b11);

wire [7:0] prot_q;
wire [7:0] pot = (sel[0] ? in1 : 8'h00) | (sel[1] ? in2 : 8'h00);

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n)      din = 8'hFF;       // interrupt acknowledge; no program reads a port
	else if (cs_prg)  din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_vram) din = vram_q;
	else case (a[15:10])
		6'b0010_01: din = dora ? prot_q : dsw;            // 2400
		6'b0010_10: din = in0;                            // 2800
		6'b0010_11: din = dora ? in1 : cta ? pot : 8'h00; // 2c00
		6'b0011_01: din = (dora | cta) ? 8'h00 : pot;     // 3400
		6'b0011_10: din = {{7{dora}}, v128};              // 3800
		default: ;
	endcase
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(15) prg (.clk(clk), .we(rom_wr), .waddr(rom_addr), .din(rom_data), .addr(a[14:0]), .dout(prg_q));
rom #(11) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

// Outputs. 0: paddle select. 1 and 3: lamps and sound, 3 bit 6 of Dora-chan:
// player 2 in the cocktail table. 2 of Dora-chan: protection.
reg [1:0] sel = 0;
reg [3:0] out1 = 0;
reg       turn = 0;
reg       io_old = 0;
always @(posedge clk) begin
	io_old <= io_wr;
	if (irq_tick & ~halted) irq <= 1;
	if (~iorq_n & ~m1_n) irq <= 0;
	if (io_wr & ~io_old) case (a[7:0])
		8'h00: sel  <= dout[1:0];
		8'h01: out1 <= dout[3:0];
		8'h03: turn <= dout[6];
		default: ;
	endcase
	if (reset) begin irq <= 0; sel <= 0; turn <= 0; out1 <= 0; end
end
assign lamps = dora ? 4'd0 : out1;

// Protection of Dora-chan. What the part does inside is not known. The program
// uses three pairs of commands and wants these answers (from MAME). F3 comes
// after each command and does nothing.
reg [15:0] cmd = 0;
always @(posedge clk) begin
	if (io_wr & ~io_old & dora & a[7:0] == 8'h02 & dout != 8'hF3) cmd <= {cmd[7:0], dout};
	if (reset) cmd <= 0;
end
assign prot_q = (cmd == 16'hFBF7) ? 8'hF2 : (cmd == 16'hF9F7) ? 8'hD5 : (cmd == 16'hF7F4) ? 8'hCB : 8'h00;

////////////////////   VIDEO   ////////////////////

// The programs draw the picture of player 2 upside down for the far side of
// the table. "turned" is on while they do.
wire       turned = dora ? turn : sel[1];
wire       rot    = flip ^ (p2_upright & turned);
wire [7:0] px     = rot ? ~x : x;
wire [7:0] py     = rot ? (dora ? ~v[7:0] : 8'd247 - v[7:0]) : v[7:0];

wire [7:0] vq, cq;
dpram #(13) vram
(
	.clk(clk), .a_addr(a[12:0]), .a_din(dout), .a_we(mem_wr & cs_vram), .a_dout(vram_q),
	.b_addr({px[7:3], py}), .b_dout(vq)
);
rom #(10) prom (.clk(clk), .we(rom_wr && rom_addr[14:10] == 5'b11110), .waddr(rom_addr[9:0]), .din(rom_data),
	.addr({py[7:3], px[7:3]} + 10'd1), .dout(cq));

// The coloured sheet lies on the glass: it turns with Flip Screen only
wire [7:0] sx = flip ? ~x : x;          // 255 is the top of the upright picture
localparam [23:0] WHITE = 24'hFFFFFF, RED = 24'hFF3333, GREEN = 24'h33FF33, YELLOW = 24'hFFFF33, BLUE = 24'h3399FF;
reg [23:0] sheet;
always @* begin
	sheet = WHITE;
	if (overlay) case (game)
		3'd0, 3'd4: sheet = (sx >= 8'd192) ? BLUE : (sx >= 8'd64) ? YELLOW : RED;
		3'd1:       sheet = (sx >= 8'd224) ? RED : (sx >= 8'd192) ? GREEN : (sx >= 8'd64) ? YELLOW : (sx >= 8'd32) ? GREEN : RED;
		3'd2:       sheet = 24'h1AFF4D;
		default: ;
	endcase
end

wire       bit_on = vq[px[2:0]];
wire [2:0] col = turn ? cq[5:3] : cq[2:0];        // red, green, blue
always @(posedge clk) if (ce_pix) begin
	{hblank, vblank, hsync, vsync} <= {hb, vb, hs, vs};
	rgb <= (~bit_on | hb | vb) ? 24'd0 : dora ? {{8{col[2]}}, {8{col[1]}}, {8{col[0]}}} : sheet;
end

endmodule
