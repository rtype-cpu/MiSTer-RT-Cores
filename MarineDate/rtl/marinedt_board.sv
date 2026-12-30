//============================================================================
//  Marine Date (Taito, 1981), boards MGN00001 to MGN00003
//
//  ROM image: 0000 program (3800, the rest FF), 4000 characters (3 x 800),
//  5800 empty, 6000 object 1 (1000), 7000 object 2 (1000),
//  8000 PROMs mg14, mg15, mg16, mg17 (20 each).
//
//  The analogue sound board is not known and is not in this core.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module marinedt_board
(
	input             clk,         // 39.948 MHz, four times the crystal
	input             reset,
	input             pause,       // asks for a pause, see paused
	input             mame,        // simulation only: frame length and sea of MAME
	input             fast,        // simulation only: half the clocks for the same work
	input             turn,        // added: turns the finished picture
	input             round,       // added, a guess: collision shape from PROM mg16, see video.sv

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,        // port 0
	input       [7:0] dsw2,        // port 4
	input       [7:0] sys,         // port 3: coins, buttons, all active high
	input      [31:0] ball,        // port 1: {P2 Y, P1 Y, P2 X, P1 X}, free running counters

	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input       [1:0] shorter,     // added: 1, 2: the picture in 15/16, 7/8 of the time

	output            ce_pix,      // clock of the pixels that are put out
	output            ce_dot,      // clock of the board's pixels, always every 8 clocks
	output     [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output reg        paused,      // the game stands still, always for whole pictures
	output            frame,       // one clock at the start of the vertical blanking
	output reg  [7:0] bgm,         // port 5, note
	output reg  [7:0] sfx          // port 6, effects
);

////////////////////   CLOCKS   ////////////////////

// 39.948 MHz / 8 = 4.9935 MHz pixels, / 16 = 2.49675 MHz processor
reg [3:0] div = 0;
always @(posedge clk) div <= fast ? {div[3], (div[2:0] == 3'd7) ? 3'd4 : div[2:0] + 1'd1} + {div[2:0] == 3'd7, 3'd0} : div + 1'd1;
wire   ce     = (div[2:0] == 3'd7);
wire ce_p = (div == 4'd15) & ~paused;
wire ce_n = (div == 4'd7)  & ~paused;

wire [8:0] h, v;
wire       hb, vb, hs, vs, quiet;
wire [1:0] mode;
video_timing timing
(
	.clk(clk), .ce_pix(ce), .mame(mame), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .mode(mode),
	.h(h), .v(v), .quiet(quiet), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
// A pause begins and ends at the same point of a picture. So the processor stays in
// step with the beam and the game goes on exactly as without the pause.
reg turned = 0;
initial paused = 0;
always @(posedge clk) begin
	if (quiet) paused <= pause;
	if (reset) paused <= 0;
	if (frame) turned <= turn;
end
assign ce_dot = ce;
assign frame = ce && (h == 0) && (v == 9'd256);
// The interrupt comes one processor clock earlier: then every port write is at
// the same clock as in MAME. The moment on the board is not known.
wire irq_tick = ce && (v == 9'd255) && (h == (mame ? 9'd326 : 9'd318));

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;

wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;
wire        io_rd  = ~iorq_n & ~rd_n & m1_n;
wire        ack    = ~iorq_n & ~m1_n;

// A15 is not decoded
wire cs_rom  = ~a[14];
wire cs_ram  = (a[14:11] == 4'b1000);     // 4000-43ff and mirror
wire cs_vram = (a[14:11] == 4'b1001);     // 4800-4bff and mirror

wire  [7:0] prg_q, ram_q, vram_q, col_q;
reg   [7:0] din;
always @* begin
	if (ack) din = 8'hFF;
	else if (io_rd) case (a[3:0])
		4'h0:                   din = dsw1;
		4'h1:                   din = ball[{sel, 3'd0} +: 8];
		4'h2, 4'h6, 4'hA, 4'hE: din = col_q;
		4'h3:                   din = {sys[7:2], sys[1:0] & {2{coin_ok}}};
		4'h4:                   din = dsw2;
		default:                din = 8'h00;
	endcase
	else if (cs_rom)  din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_vram) din = vram_q;
	else              din = 8'h00;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(14) prg (.clk(clk), .we(rom_wr && rom_addr[15:14] == 0), .waddr(rom_addr[13:0]), .din(rom_data), .addr(a[13:0]), .dout(prg_q));

wire [7:0] unused;
dpram #(10) ram (.clk(clk), .a_addr(a[9:0]), .a_din(dout), .a_we(mem_wr & cs_ram), .a_dout(ram_q), .b_addr(10'd0), .b_dout(unused));

////////////////////   REGISTERS   ////////////////////

reg [7:0] obj1_pic, obj1_x, obj1_y, obj2_pic, obj2_x, obj2_y;
reg [4:0] layer;
reg [1:0] sel;         // trackball: 1 Y, 0 player 2
reg       flip;
reg       coin_ok;     // coin slots open

always @(posedge clk) begin
	if (irq_tick & ~paused) irq <= 1;
	if (ack) irq <= 0;
	if (io_wr) case (a[3:0])
		4'h2: obj1_pic <= dout;
		4'h3: obj1_x   <= dout;
		4'h4: obj1_y   <= dout;
		4'h5: bgm      <= dout;
		4'h6: sfx      <= dout;
		4'h8: obj2_pic <= dout;
		4'h9: obj2_x   <= dout;
		4'hA: obj2_y   <= dout;
		4'hD: layer    <= dout[4:0];
		4'hF: {sel, flip, coin_ok} <= dout[3:0];
		default: ;     // 0E: probably the watchdog, its time is not known
	endcase
	if (reset) begin
		{obj1_pic, obj1_x, obj1_y, obj2_pic, obj2_x, obj2_y, bgm, sfx} <= 0;
		layer <= 0; sel <= 0; flip <= 0; coin_ok <= 1; irq <= 0;
	end
end

////////////////////   VIDEO   ////////////////////

wire [23:0] o_rgb;
wire        o_hb, o_vb, o_hs, o_vs;
video video
(
	.clk(clk), .reset(reset), .hold(paused), .ce_pix(ce), .mame(mame), .round(round), .h(h), .v(v),
	.hblank_in(hb), .vblank_in(vb), .hsync_in(hs), .vsync_in(vs),
	.flip(flip), .turn(turned), .layer(layer),
	.obj1_pic(obj1_pic), .obj1_x(obj1_x), .obj1_y(obj1_y),
	.obj2_pic(obj2_pic), .obj2_x(obj2_x), .obj2_y(obj2_y),
	.vram_addr(a[9:0]), .vram_din(dout), .vram_we(mem_wr & cs_vram), .vram_dout(vram_q),
	.col_reg(a[3:2]), .col_dout(col_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.rgb(o_rgb), .hblank(o_hb), .vblank(o_vb), .hsync(o_hs), .vsync(o_vs)
);

shorter shorter_i
(
	.clk(clk), .ce(ce), .mode(mode), .h(h), .v(v), .c(o_rgb), .c_hb(o_hb), .c_vb(o_vb), .c_hs(o_hs), .c_vs(o_vs),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

endmodule
