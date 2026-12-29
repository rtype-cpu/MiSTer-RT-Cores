//============================================================================
//  Sky Army (Shoei, 1982)
//
//  ROM image: 0000 program (8000), 8000 tiles (2 x 800), 9000 sprites
//  (2 x 800), A000 palette PROM (20).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module skyarmy_board #(parameter [8:0] INT_EARLY = 9'd8)
(
	input             clk,         // 49.152 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,         // a000
	input       [7:0] in_p1,       // a001
	input       [7:0] in_p2,       // a002
	input       [7:0] in_sys,      // a003

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg [15:0] audio
);

wire [8:0] h, v;

////////////////////   CLOCKS   ////////////////////

// 49.152 MHz / 8 = 6.144 MHz pixels, / 16 = 3.072 MHz processor, / 32 = 1.536 MHz sound
reg [4:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div[2:0] == 3'd7);
wire ce_p  = (div[3:0] == 4'd15) & ~halt;
wire ce_n  = (div[3:0] == 4'd7)  & ~halt;
wire ce_ay = (div == 5'd31) & ~halt;

// The pause starts and ends at the same point of the picture, so that it lasts whole
// pictures and the game goes on in step with the interrupts, as if there was no pause.
reg halt = 0;
always @(posedge clk) begin
	if (ce_pix && h == 9'd128 && v == 9'd120) halt <= pause;
	if (reset) halt <= 0;
end

////////////////////   VIDEO TIMING   ////////////////////

wire       hb, vb, hs, vs, line_end;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Interrupt at the end of the picture. The NMI drives the sound: at the start
// of every 16th line, 16 times per picture (lines 0 to 240). T80 looks at both
// pins some clocks before the end of an instruction, so they come a bit early.
// The program turns the NMI on again at its end; that still counts until just before the line start.
wire vbl_tick = line_end && (v == 9'd247);
wire int_time = ce_pix && (h == 9'd383 - INT_EARLY);
wire irq_tick = int_time && (v == 9'd247);
wire nmi_time = (h > 9'd383 - INT_EARLY) && (h < 9'd381) && ((v[3:0] == 4'd15 && v < 9'd240) || v == 9'd263);

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         nmi_en = 0, nmi = 0, irq = 0, flip_x = 0, flip_y = 0;

wire  [7:0] prg_q, ram_q, vram_q, cram_q, obj_q, ay0_q, ay1_q;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        io_wr  = ~iorq_n & ~wr_n;
wire        io_rd  = ~iorq_n & ~rd_n & m1_n;

wire cs_ram  = (a[15:11] == 5'b1000_0);
wire cs_vram = (a[15:11] == 5'b1000_1);
wire cs_cram = (a[15:10] == 6'b1001_00);
wire cs_obj  = (a[15:10] == 6'b1001_10);
wire cs_io   = (a[15:12] == 4'hA);

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (io_rd)        din = a[2] ? ay1_q : ay0_q;
	else if (~a[15])  din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_vram) din = vram_q;
	else if (cs_cram) din = cram_q;
	else if (cs_obj)  din = obj_q;
	else if (cs_io)   case (a[1:0])
		2'd0: din = dsw;
		2'd1: din = in_p1;
		2'd2: din = in_p2;
		2'd3: din = in_sys;
	endcase
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(15) prg (.clk(clk), .we(rom_wr && ~rom_addr[15]), .waddr(rom_addr[14:0]), .din(rom_data), .addr(a[14:0]), .dout(prg_q));

rom #(11) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

// 74LS259 at a000: 0 coin counter, 4 NMI enable, 5 and 6 turn the picture.
// The program also sets 7 to 0 while it plays the sound; what the board does
// with it is not known.
always @(posedge clk) begin
	if (irq_tick & ~halt) irq <= 1;
	if (~iorq_n & ~m1_n) irq <= 0;
	if (nmi_time & nmi_en & ~halt) nmi <= 1;
	if (~nmi_en) nmi <= 0;
	if (mem_wr & cs_io) case (a[2:0])
		3'd4: nmi_en <= dout[0];
		3'd5: flip_x <= dout[0];
		3'd6: flip_y <= dout[0];
		default: ;
	endcase
	if (reset) begin irq <= 0; nmi <= 0; nmi_en <= 0; flip_x <= 0; flip_y <= 0; end
end

////////////////////   VIDEO   ////////////////////

wire       gfx_wr = rom_wr && (rom_addr[15:13] == 3'b100);
wire [7:0] c;

video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .flip_x(flip_x), .flip_y(flip_y),
	.a(a[10:0]), .din(dout),
	.vram_we(mem_wr & cs_vram), .cram_we(mem_wr & cs_cram), .obj_we(mem_wr & cs_obj),
	.vram_q(vram_q), .cram_q(cram_q), .obj_q(obj_q),
	.rom_addr(rom_addr[10:0]), .rom_data(rom_data),
	.tile_wr({gfx_wr && rom_addr[12:11] == 2'd0, gfx_wr && rom_addr[12:11] == 2'd1}),
	.spr_wr ({gfx_wr && rom_addr[12:11] == 2'd2, gfx_wr && rom_addr[12:11] == 2'd3}),
	.pal_wr (rom_wr && rom_addr[15:5] == 11'b1010_0000_000),
	.color(c)
);

// Colour resistors: 21, 47, 97 (hex) for the three bits, 47, 97 for blue
function [7:0] level(input [2:0] b);
	level = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction

reg hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce_pix) begin
	{hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs};
	{hblank, vblank, hsync, vsync} <= {hb_d, vb_d, hs_d, vs_d};
	rgb <= {level(c[2:0]), level(c[5:3]), level({c[7:6], 1'b0})};
end

////////////////////   SOUND   ////////////////////

// Two AY-3-8910 at ports 0-2 and 4-6: register number, write, read.
wire [9:0] snd0, snd1;
ay ay0 (.clk(clk), .reset(reset), .ce(ce_ay), .cs(~a[2]), .a(a[1:0]), .wr(io_wr), .din(dout), .dout(ay0_q), .sound(snd0));
ay ay1 (.clk(clk), .reset(reset), .ce(ce_ay), .cs(a[2]), .a(a[1:0]), .wr(io_wr), .din(dout), .dout(ay1_q), .sound(snd1));

// Room for four of the six voices at full volume. The game does not use more.
wire [10:0] snd = {1'b0, snd0} + {1'b0, snd1};
always @(posedge clk) audio <= snd[10] ? 16'h7FFF : {1'b0, snd[9:0], 5'd0};

endmodule

module ay
(
	input            clk,
	input            reset,
	input            ce,
	input            cs,
	input      [1:0] a,
	input            wr,
	input      [7:0] din,
	output     [7:0] dout,
	output     [9:0] sound
);

reg [3:0] sel = 0;
always @(posedge clk) if (cs & wr & (a == 2'd0)) sel <= din[3:0];

// Levels and the 16 envelope steps of the AY-3-8910. The load resistor of the board is
// not known; 1 kOhm as MAME assumes. Period 0 sounds like period 1.
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) psg
(
	.rst_n(~reset), .clk(clk), .clk_en(ce), .addr(sel), .cs_n(~cs), .wr_n(~(wr & a == 2'd1)), .din(din),
	.sel(1'b1), .dout(dout), .sound(sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

endmodule
