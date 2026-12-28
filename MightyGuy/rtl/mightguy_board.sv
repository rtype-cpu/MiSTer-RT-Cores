//============================================================================
//  Mighty Guy (Nichibutsu, 1986)
//
//  ROM image: 00000 program (C000), 0C000 sound program (4000), 10000 1412M2
//  (8000), 18000 and 20000 sprites 80-27f (2 x 8000), 28000 tiles (8000),
//  30000 text (2000), 32000 and 34000 sprites 0-7f (2 x 2000), 36000 PROMs:
//  red, green, blue, tile table, sprite table (5 x 100).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mightguy_board #(parameter [8:0] HT = 9'd384, VT = 9'd263, INT_EARLY = 9'd4, parameter MAME_PRIORITY = 0)
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1,       // port 00
	input       [7:0] in_p2,       // port 01
	input       [7:0] in_sys,      // port 02
	input       [7:0] dsw1,        // port 03
	input       [7:0] dsw2,        // port 04

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output     [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 48 MHz / 8 = 6 MHz pixels and processor
reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 3'd7);
reg halt = 0;                      // Pause, from the end of one picture to the end of another
wire ce_p = (div == 3'd7) & ~halt;
wire ce_n = (div == 3'd3) & ~halt;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h, v;
wire       hb, vb, hs, vs, line_end;
video_timing #(HT, VT) timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Interrupt at the end of the picture. T80 looks at the pin some clocks before
// the end of an instruction, so it comes a bit early.
wire vbl_tick = line_end && (v == 9'd239);
always @(posedge clk) begin
	if (vbl_tick) halt <= pause;
	if (reset) halt <= 0;
end
wire irq_tick = ce_pix && (h == HT - 9'd1 - INT_EARLY) && (v == 9'd239);

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout, prg_q, ram_q, bg_q;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;

wire cs_ram = (a[15:12] == 4'hC);
wire cs_bg  = (a[15:12] == 4'hD);
wire cs_obj = (a[15:8]  == 8'hE0);
wire cs_fg  = (a[15:10] == 6'b1111_00);

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~iorq_n) begin
		if (~m1_n) din = 8'hFF;
		else case (a[7:0])
			8'h00: din = in_p1;
			8'h01: din = in_p2;
			8'h02: din = in_sys;
			8'h03: din = dsw1;
			8'h04: din = dsw2;
			default: ;
		endcase
	end
	else if (a[15:14] != 2'b11) din = prg_q;
	else if (cs_ram) din = ram_q;
	else if (cs_bg)  din = bg_q;
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(16, 8, 49152) prg (.clk(clk), .we(rom_wr && rom_addr[17:16] == 2'd0 && rom_addr[15:14] != 2'b11), .waddr(rom_addr[15:0]), .din(rom_data), .addr(a), .dout(prg_q));
rom #(12) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[11:0]), .din(dout), .addr(a[11:0]), .dout(ram_q));

// 40: 0, 1 coin counters, 2 turns the picture, 4 and 5 sprite bank   41: scroll X
// 42: 0 scroll X bit 8 (3 and 4 follow the tile colour, use not known)   43: scroll Y
// 44: sound command   45: interrupt taken
reg        flip = 0;
reg  [1:0] bank = 0;
reg  [8:0] scroll_x = 0;
reg  [7:0] scroll_y = 0;
reg        io_wr_d = 0;
always @(posedge clk) begin
	io_wr_d <= io_wr;
	if (irq_tick & ~halt) irq <= 1;
	if (io_wr) case (a[7:0])
		8'h40: begin flip <= dout[2]; bank <= dout[5:4]; end
		8'h41: scroll_x[7:0] <= dout;
		8'h42: scroll_x[8] <= dout[0];
		8'h43: scroll_y <= dout;
		8'h45: irq <= 0;
		default: ;
	endcase
	if (reset) begin irq <= 0; flip <= 0; bank <= 0; scroll_x <= 0; scroll_y <= 0; end
end
wire snd_wr = io_wr & ~io_wr_d & (a[7:0] == 8'h44);

////////////////////   VIDEO   ////////////////////

wire        high = rom_wr & (rom_addr[17:16] == 2'd3);
wire [11:0] c;

video #(VT, MAME_PRIORITY) video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .flip(flip), .scroll_x(scroll_x), .scroll_y(scroll_y), .bank(bank),
	.a(a[11:0]), .din(dout), .bg_we(mem_wr & cs_bg), .obj_we(mem_wr & cs_obj), .fg_we(mem_wr & cs_fg), .bg_q(bg_q),
	.rom_addr(rom_addr[14:0]), .rom_data(rom_data),
	.tile_wr(rom_wr && rom_addr[17:15] == 3'b101),
	.char_wr(high && rom_addr[15:13] == 3'd0),
	.obj0_wr({high && rom_addr[15:13] == 3'd2, high && rom_addr[15:13] == 3'd1}),
	.obj1_wr({rom_wr && rom_addr[17:15] == 3'b100, rom_wr && rom_addr[17:15] == 3'b011}),
	.pal_wr({high && rom_addr[15:8] == 8'h64, high && rom_addr[15:8] == 8'h63, high && rom_addr[15:8] == 8'h62, high && rom_addr[15:8] == 8'h61, high && rom_addr[15:8] == 8'h60}),
	.rgb(c)
);

reg hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	{hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs};
	{hblank, vblank, hsync, vsync} <= {hb_d, vb_d, hs_d, vs_d};
	rgb <= {{2{c[11:8]}}, {2{c[7:4]}}, {2{c[3:0]}}};
end

////////////////////   SOUND   ////////////////////

sound sound
(
	.clk(clk), .reset(reset), .pause(halt), .latch_wr(snd_wr), .latch_d(dout),
	.rom_wr(rom_wr && rom_addr[17:14] == 4'b0011), .prot_wr(rom_wr && rom_addr[17:15] == 3'b010),
	.rom_addr(rom_addr[14:0]), .rom_data(rom_data), .audio(audio)
);

endmodule
