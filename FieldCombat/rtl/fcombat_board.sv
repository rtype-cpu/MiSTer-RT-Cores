//============================================================================
//  Field Combat (Jaleco, 1985)
//
//  ROM image: 00000 program (8000), 08000 sound program (4000), 0C000
//  background tiles (4000), 10000 sprites (C000), 1C000 background map (4000),
//  20000 terrain map (4000), 24000 characters (2000), 26000 colour PROMs:
//  characters, sprites, background (100 each), palette (20).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module fcombat_board #(parameter [8:0] HTOTAL = 9'd425, EXTRA = 9'd14, parameter SHORT = 0)
(
	input             clk,         // 53.248 MHz
	input             reset,
	input             pause,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw0,        // e100
	input       [3:0] dsw1,        // e200 bits 4-1
	input       [5:0] in_p1,       // e000
	input       [5:0] in_p2,       // e000 while the picture is turned
	input       [1:0] in_start,    // e000 bits 7-6
	input             coin,

	input             flip,        // not on the board: turns the picture by 180 degrees
	input             orig,        // line rate of the board, below 15 kHz
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input       [1:0] shorter,     // not on the board: 1, 2: the picture in 15/16, 7/8 of the time

	output            ce_pix,      // clock of the pixels that are put out
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 53.248 MHz / 8 = 6.656 MHz pixels, / 16 = 3.328 MHz processors, / 32 = 1.664 MHz sound
reg [4:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
// (SHORT, for the simulation of the program without a picture: everything 4 times as fast)
wire   ce     = SHORT ? div[0] : (div[2:0] == 3'd7);
wire ce_p  = (SHORT ? (div[1:0] == 2'd3) : (div[3:0] == 4'd15)) & ~pause;
wire ce_n  = (SHORT ? (div[1:0] == 2'd1) : (div[3:0] == 4'd7)) & ~pause;
wire ce_ym = (SHORT ? (div[2:0] == 3'd7) : (div == 5'd31)) & ~pause;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h;
wire [7:0] v;
wire       hb, vb, hs, vs, line_end;
wire [1:0] mode;
video_timing #(HTOTAL, EXTRA) timing
(
	.clk(clk), .ce_pix(ce), .orig(orig), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .mode(mode),
	.h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

wire vbl_tick = line_end && (v == 8'd239);

// The program waits for the blanking by reading this bit in a loop
reg vbl_bit = 0;
always @(posedge clk) if (line_end) begin
	if (v == 8'd239) vbl_bit <= 1;
	if (v == 8'd15)  vbl_bit <= 0;
end

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        mreq_n, rd_n, wr_n;
wire  [7:0] prg_q, ram_q, vram_q, obj_q, terrain_q;
wire        mem_wr  = ~mreq_n & ~wr_n;
wire        cs_ram  = (a[15:11] == 5'b1100_0);
wire        cs_vram = (a[15:11] == 5'b1101_0);
wire        cs_obj  = (a[15:8]  == 8'hD8);
wire        cs_io   = (a[15:12] == 4'hE);

reg   [7:0] video_reg = 0, scroll_y = 0, terrain_y = 0, terrain_x = 0, sound_latch = 0;
reg  [15:0] scroll_x = 0;
wire        turned = video_reg[0];
wire  [4:0] chip_q;

reg [7:0] din;
always @* begin
	din = 8'h00;
	if (~a[15])       din = prg_q;
	else if (cs_ram)  din = ram_q;
	else if (cs_vram) din = vram_q;
	else if (cs_obj)  din = obj_q;
	else if (cs_io)   case (a[11:8])
		4'h0: din = {in_start, turned ? in_p2 : in_p1};
		4'h1: din = dsw0;
		4'h2: din = {3'b111, dsw1, vbl_bit};
		4'h3: din = terrain_q;
		4'h4: din = {2'b11, chip_q, 1'b1};
		default: ;
	endcase
end

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(~coin), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(mreq_n), .IORQ_n(), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

rom #(15) prg (.clk(clk), .we(rom_wr && rom_addr[17:15] == 3'b000), .waddr(rom_addr[14:0]), .din(rom_data), .addr(a[14:0]), .dout(prg_q));
rom #(11) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[10:0]), .din(dout), .addr(a[10:0]), .dout(ram_q));

always @(posedge clk) begin
	if (mem_wr & cs_io) case (a[11:8])
		4'h8: video_reg      <= dout;
		4'h9: scroll_y       <= dout;
		4'hA: scroll_x[7:0]  <= dout;
		4'hB: scroll_x[15:8] <= dout;
		4'hC: terrain_y      <= dout;
		4'hD: terrain_x      <= dout;
		4'hF: sound_latch    <= dout;
		default: ;
	endcase
	if (reset) begin video_reg <= 0; scroll_y <= 0; scroll_x <= 0; terrain_y <= 0; terrain_x <= 0; sound_latch <= 0; end
end

// Ground at a place of the background, one byte for every 16 x 16 pixels
wire [8:0]  gy = terrain_y + {1'b0, scroll_y};
wire [12:0] gx = {4'd0, terrain_x, 1'b0} + scroll_x[12:0];
rom #(14) terrain (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h8), .waddr(rom_addr[13:0]), .din(rom_data), .addr({gx[12], gy[8:4], gx[11:4]}), .dout(terrain_q));

counter_chip chip (.clk(clk), .reset(reset), .count(mem_wr & cs_io & (a[11:8] == 4'hE)), .din(dout[1:0]), .segments(chip_q));

////////////////////   VIDEO   ////////////////////

wire [7:0] c;
video video
(
	.clk(clk), .ce_pix(ce), .h(h), .v(v), .line_end(line_end), .flip(flip),
	.turned(turned), .char_pal(video_reg[2:1]), .char_bank(video_reg[3]), .spr_bank(video_reg[7:6]),
	.scroll_x(scroll_x[12:0]), .scroll_y(scroll_y),
	.a(a[10:0]), .din(dout), .vram_we(mem_wr & cs_vram), .obj_we(mem_wr & cs_obj), .vram_q(vram_q), .obj_q(obj_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.color(c)
);

// Colour resistors: 1000, 470 and 220 ohm for red and green, 470 and 220 for blue
function [7:0] rg(input [2:0] b);
	case (b)
		3'd0: rg = 8'd0;   3'd1: rg = 8'd33;  3'd2: rg = 8'd71;  3'd3: rg = 8'd104;
		3'd4: rg = 8'd151; 3'd5: rg = 8'd184; 3'd6: rg = 8'd222; 3'd7: rg = 8'd255;
	endcase
endfunction
function [7:0] bl(input [1:0] b);
	case (b) 2'd0: bl = 8'd0; 2'd1: bl = 8'd81; 2'd2: bl = 8'd174; 2'd3: bl = 8'd255; endcase
endfunction

reg hb_d, vb_d, hs_d, vs_d;
always @(posedge clk) if (ce) {hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs};

wire [7:0] o;
wire       o_hb, o_vb;
shorter out
(
	.clk(clk), .ce(ce), .mode(mode), .h(h), .v(v), .c(c), .c_hb(hb_d), .c_vb(vb_d),
	.ce_pix(ce_pix), .o(o), .o_hb(o_hb), .o_vb(o_vb)
);

always @(posedge clk) if (ce_pix) begin
	{hblank, vblank, hsync, vsync} <= {o_hb, o_vb, hs_d, vs_d};
	rgb <= {rg(o[2:0]), rg(o[5:3]), bl(o[7:6])};
end

////////////////////   SOUND   ////////////////////

wire [15:0] sa;
wire  [7:0] sdout, sprg_q, sram_q;
wire        smreq_n, srd_n, swr_n;
wire        smem_wr = ~smreq_n & ~swr_n;
wire  [7:0] ym_q[0:2];
wire  [9:0] ym_s[0:2];

reg [7:0] sdin;
always @* casez (sa[15:13])
	3'b000:  sdin = sa[14] ? 8'h00 : sprg_q;
	3'b001:  sdin = sprg_q;
	3'b010:  sdin = sram_q;
	3'b011:  sdin = sound_latch;
	3'b100:  sdin = ym_q[0];
	3'b101:  sdin = ym_q[1];
	3'b110:  sdin = ym_q[2];
	default: sdin = 8'h00;
endcase

T80pa sound_cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(smreq_n), .IORQ_n(), .RD_n(srd_n), .WR_n(swr_n),
	.A(sa), .DI(sdin), .DO(sdout)
);

rom #(14) sprg (.clk(clk), .we(rom_wr && rom_addr[17:14] == 4'h2), .waddr(rom_addr[13:0]), .din(rom_data), .addr(sa[13:0]), .dout(sprg_q));
rom #(11) sram (.clk(clk), .we(smem_wr & (sa[15:13] == 3'b010)), .waddr(sa[10:0]), .din(sdout), .addr(sa[10:0]), .dout(sram_q));

// Three YM2149 at 8000, a000 and c000: 1 read, 2 write, 3 register number
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : yms
	ym ym (.clk(clk), .reset(reset), .ce(ce_ym), .cs(smem_wr && sa[15:13] == 3'd4 + i[2:0]), .a(sa[1:0]), .din(sdout), .dout(ym_q[i]), .sound(ym_s[i]));
end endgenerate

// All nine voices at full volume just fit: 9 x 255 x 14 = 32130
reg [11:0] snd;
always @(posedge clk) begin
	snd   <= 12'd0 + ym_s[0] + ym_s[1] + ym_s[2];
	audio <= {snd, 4'd0} - {3'd0, snd, 1'd0};
end

endmodule

//============================================================================
//  The unmarked chip at e400 / ee00
//
//  The program sends it 4096 pulses on bit 1 (and program bits on bit 0) and
//  reads five bits back. They must be one of ten values (76F0), and these are
//  the segments a, b, e, f, g of the digits 0 to 9: a counter that drives a
//  display. The value must also change from one time to the next (03E0), or the
//  program stops as soon as the ninth score is in the list. What the chip does
//  with bit 0, and with which number it starts, can not be seen by the program.
//============================================================================
module counter_chip
(
	input            clk,
	input            reset,
	input            count,
	input      [1:0] din,
	output reg [4:0] segments      // g f e b a
);

reg       clk_old = 0;
reg [3:0] digit = 0;
always @(posedge clk) begin
	if (count) begin
		clk_old <= din[1];
		if (din[1] & ~clk_old) digit <= (digit == 4'd9) ? 4'd0 : digit + 1'd1;
	end
	if (reset) begin clk_old <= 0; digit <= 0; end
	case (digit)
		4'd0: segments <= 5'h0F; 4'd1: segments <= 5'h02; 4'd2: segments <= 5'h17; 4'd3: segments <= 5'h13;
		4'd4: segments <= 5'h1A; 4'd5: segments <= 5'h19; 4'd6: segments <= 5'h1D; 4'd7: segments <= 5'h0B;
		4'd8: segments <= 5'h1F; default: segments <= 5'h1B;
	endcase
end

endmodule

module ym
(
	input            clk,
	input            reset,
	input            ce,
	input            cs,
	input      [1:0] a,
	input      [7:0] din,
	output     [7:0] dout,
	output     [9:0] sound
);

reg [3:0] sel = 0;
always @(posedge clk) if (cs & (a == 2'd3)) sel <= din[3:0];

// The measured levels of the YM2149: a volume n is step 2n + 1 of the envelope. Period 0 sounds like period 1.
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) psg
(
	.rst_n(~reset), .clk(clk), .clk_en(ce), .addr(sel), .cs_n(1'b0), .wr_n(~(cs & a == 2'd2)), .din(din),
	.sel(1'b1), .dout(dout), .sound(sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

endmodule
