//============================================================================
//  Lady Frog (Mondial Games, 1990) and Touche Me on the same board
//
//  Two Z80 at 4 MHz, AY-3-8910, MSM5232, 8 bit DAC.
//
//  ROM image: 00000 main program (10000), 10000 sound program (8000), 18000
//  pictures (60000, two ROMs side by side), kept in the SDRAM from 0.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ladyfrog_board
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,       // stops and goes on at the start of the blanking

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input             spr_high,    // Lady Frog has its sprites in the third pair of ROMs
	input             flip,        // turns the whole picture, not on the board
	input             as_mame,     // simulation: MAME's guesses in place of the board's rules

	input       [7:0] dsw1,        // d800
	input       [7:0] dsw2,        // d801
	input       [7:0] in_p,        // d804
	input       [7:0] in_sys,      // d806

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            gfx_rd,
	output     [16:0] gfx_addr,
	input      [31:0] gfx_q,
	input             gfx_ok,

	output            frame,       // one clock for every picture that the game runs
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

// 48 MHz / 12 = 4 MHz processors, / 24 = 2 MHz sound chips
reg [4:0] div = 0;
always @(posedge clk) div <= (div == 5'd23) ? 5'd0 : div + 1'd1;
wire ce_p   = (div == 5'd11 || div == 5'd23) & ~stop;
wire ce_n   = (div == 5'd5  || div == 5'd17) & ~stop;
wire ce_snd = (div == 5'd23) & ~stop;

////////////////////   VIDEO TIMING   ////////////////////

wire [8:0] h, v;
wire       ce_out;
wire       hb, vb, hs, vs, line_end, line_early;
video_timing timing
(
	.clk(clk), .h_adj(h_adj), .v_adj(v_adj), .ce_pix(ce_pix), .ce_out(ce_out),
	.h(h), .v(v), .line_end(line_end), .line_early(line_early), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Interrupt at the end of the picture. T80 looks at the pin some clocks before
// the end of an instruction, so it comes 4 processor clocks early.
wire vbl_tick = line_end   && (v == 9'd239);
wire irq_tick = line_early && (v == 9'd239);

// A pause lasts whole pictures (801720 clocks, 33405 rounds of div), so the
// processors find everything where it was
reg stop = 0;
always @(posedge clk) begin
	if (vbl_tick) stop <= pause;
	if (reset)    stop <= 0;
end
assign frame = vbl_tick & ~stop;

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        mem_rd = ~mreq_n & ~rd_n;

wire cs_rom   = (a[15:14] != 2'b11);
wire cs_vram  = (a[15:12] == 4'hC);
wire cs_bank  = (a[15:10] == 6'b1101_00);
wire cs_snd   = (a[15:10] == 6'b1101_01);
wire cs_in    = (a[15:10] == 6'b1101_10);
wire cs_obj   = (a[15:8] == 8'hDC);
wire cs_pal_l = (a[15:8] == 8'hDD);
wire cs_pal_h = (a[15:8] == 8'hDE);
wire cs_ctrl  = (a[15:8] == 8'hDF);
wire cs_ram   = (a[15:13] == 3'b111);

wire [7:0] prg_q, ram_q, vram_q, obj_q, pal_l_q, pal_h_q;
reg  [7:0] to_snd = 0, to_main = 0;
reg        to_snd_full = 0, to_main_full = 0;

reg [7:0] din;
always @* begin
	din = 8'h00;
	// Touche Me takes its first interrupts in mode 0: the open bus reads FF, RST 38
	if (~iorq_n)       din = 8'hFF;
	else if (cs_rom)        din = prg_q;
	else if (cs_ram)   din = ram_q;
	else if (cs_vram)  din = vram_q;
	else if (cs_obj)   din = obj_q;
	else if (cs_pal_l) din = pal_l_q;
	else if (cs_pal_h) din = pal_h_q;
	else if (cs_snd)   case (a[1:0])
		2'd0:    din = to_main;
		// bit 0: the sound processor has taken the last command
		2'd1:    din = {6'h3F, to_main_full, ~to_snd_full | as_mame};
		default: din = 8'h00;
	endcase
	else if (cs_in)    case (a[2:0])
		3'd0:    din = dsw1;
		3'd1:    din = dsw2;
		3'd4:    din = in_p;
		3'd6:    din = in_sys;
		default: din = 8'h00;
	endcase
end

T80pa main
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

prgrom #(16, 49152) prg (.clk(clk), .we(rom_wr && rom_addr[18:16] == 3'd0 && rom_addr[15:14] != 2'b11), .waddr(rom_addr[15:0]), .din(rom_data), .addr(a), .dout(prg_q));
rom #(13) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[12:0]), .din(dout), .addr(a[12:0]), .dout(ram_q));

// d000: bits 2, 3 and 4 are low for the pair of picture ROMs the tiles come from.
// df03: bit 0 turns the picture up down, bit 1 left right (as the monitor
// scans), both when low. The program normally writes 16 and 36, and Touche Me
// 05 for player 2 at a table cabinet. Bit 5 is the colour bank the program sees.
reg [1:0] tile_bank = 0;
reg       pal_bank = 0;
reg       ctrl_0 = 0, ctrl_1 = 1;
reg       snd_reset = 0;
reg       rd_d400_old = 0;
wire      rd_d400 = mem_rd & cs_snd & (a[1:0] == 2'd0);
wire      wr_d400 = mem_wr & cs_snd & (a[1:0] == 2'd0);
reg       wr_d400_old = 0;

always @(posedge clk) begin
	if (irq_tick & ~stop) irq <= 1;
	if (~iorq_n & ~m1_n) irq <= 0;
	if (mem_wr & cs_bank) tile_bank <= ~dout[4] ? 2'd2 : ~dout[3] ? 2'd1 : 2'd0;
	if (mem_wr & cs_ctrl & (a[1:0] == 2'd3)) begin pal_bank <= dout[5]; ctrl_0 <= dout[0]; ctrl_1 <= dout[1]; end
	if (mem_wr & cs_snd & (a[1:0] == 2'd3)) snd_reset <= dout[0];
	rd_d400_old <= rd_d400;
	wr_d400_old <= wr_d400;
	if (reset) begin irq <= 0; tile_bank <= 0; pal_bank <= 0; ctrl_0 <= 0; ctrl_1 <= 1; snd_reset <= 0; end
end

////////////////////   VIDEO   ////////////////////

wire [8:0] c;
video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .line_end(line_end),
	.flip_x((~ctrl_1 & ~as_mame) ^ flip), .flip_y((~ctrl_0 | as_mame) ^ flip), .tile_bank(tile_bank), .spr_high(spr_high),
	.a(a[10:0]), .din(dout), .vram_we(mem_wr & cs_vram), .obj_we(mem_wr & cs_obj), .vram_q(vram_q), .obj_q(obj_q),
	.gfx_rd(gfx_rd), .gfx_addr(gfx_addr), .gfx_q(gfx_q), .gfx_ok(gfx_ok), .color(c)
);

wire [7:0] col_l, col_h;
dpram #(9) pal_l (.clk(clk), .a_addr({pal_bank, a[7:0]}), .a_din(dout), .a_we(mem_wr & cs_pal_l), .a_dout(pal_l_q), .b_addr(c), .b_dout(col_l));
dpram #(9) pal_h (.clk(clk), .a_addr({pal_bank, a[7:0]}), .a_din(dout), .a_we(mem_wr & cs_pal_h), .a_dout(pal_h_q), .b_addr(c), .b_dout(col_h));

reg hb_d, vb_d, hs_d, vs_d, hb_e, vb_e, hs_e, vs_e;
reg [11:0] col_e;
always @(posedge clk) begin
	if (ce_pix) begin
		{hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs};
		{hb_e, vb_e, hs_e, vs_e} <= {hb_d, vb_d, hs_d, vs_d};
		col_e <= {col_l[3:0], col_l[7:4], col_h[3:0]};
	end
	if (ce_out) begin
		{hblank, vblank, hsync, vsync} <= {hb_e, vb_e, hs_e, vs_e};
		rgb <= {{2{col_e[11:8]}}, {2{col_e[7:4]}}, {2{col_e[3:0]}}};
	end
end

////////////////////   SOUND PROCESSOR   ////////////////////

wire [15:0] sa;
wire  [7:0] sdout;
wire        sm1_n, smreq_n, siorq_n, srd_n, swr_n;
wire        s_wr = ~smreq_n & ~swr_n;
wire        s_rd = ~smreq_n & ~srd_n;
wire        s_reset = reset | snd_reset;

// Interrupt: 8 MHz / 65536 = 122 Hz as on Taito's boards with this sound part
// (MAME has 120 Hz here). Also 4 processor clocks early.
reg [18:0] tcnt = 0;
reg        sirq = 0, nmi_en = 0;
always @(posedge clk) begin
	if (~stop) tcnt <= (tcnt == (as_mame ? 19'd399999 : 19'd393215)) ? 19'd0 : tcnt + 1'd1;
	if (reset | (as_mame & snd_reset)) tcnt <= 0;                // MAME starts it again with the processor
	if (tcnt == (as_mame ? 19'd399951 : 19'd393167)) sirq <= 1;
	if ((~siorq_n & ~sm1_n) | s_reset) sirq <= 0;
end

wire cs_srom = ~sa[15];
wire cs_sram = (sa[15:11] == 5'b1100_0);
wire cs_ay   = (sa[15:8] == 8'hC8) & sa[1];
wire cs_msm  = (sa[15:8] == 8'hC9);
wire cs_lat  = (sa[15:8] == 8'hD0);
wire cs_en   = (sa[15:8] == 8'hD2);
wire cs_dis  = (sa[15:8] == 8'hD4);
wire cs_dac  = (sa[15:8] == 8'hD6);

wire [7:0] sprg_q, sram_q;
reg  [7:0] sdin;
always @* begin
	sdin = 8'h00;
	if (~siorq_n)     sdin = 8'hFF;
	else if (cs_srom)      sdin = sprg_q;
	else if (cs_sram) sdin = sram_q;
	else if (cs_lat)  sdin = to_snd;
	else if (cs_en)   sdin = as_mame ? 8'h00 : {6'h00, to_main_full, ~to_snd_full};
end

T80pa sound
(
	.RESET_n(~s_reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(~sirq), .NMI_n(~(to_snd_full & nmi_en)), .BUSRQ_n(1'b1),
	.M1_n(sm1_n), .MREQ_n(smreq_n), .IORQ_n(siorq_n), .RD_n(srd_n), .WR_n(swr_n),
	.A(sa), .DI(sdin), .DO(sdout)
);

rom #(15) sprg (.clk(clk), .we(rom_wr && rom_addr[18:15] == 4'b0010), .waddr(rom_addr[14:0]), .din(rom_data), .addr(sa[14:0]), .dout(sprg_q));
rom #(11) sram (.clk(clk), .we(s_wr & cs_sram), .waddr(sa[10:0]), .din(sdout), .addr(sa[10:0]), .dout(sram_q));

// The two latches. A command asks for an NMI until it is read, as far as the
// sound program allows it (d200 on, d400 off).
reg  [7:0] dac = 8'h80;
reg  [3:0] ay_reg = 0;
reg        s_rd_lat_old = 0, s_wr_old = 0;
wire       s_rd_lat = s_rd & cs_lat;
wire       s_wr_1   = s_wr & ~s_wr_old;
always @(posedge clk) begin
	s_rd_lat_old <= s_rd_lat;
	s_wr_old     <= s_wr;
	if (s_rd_lat_old & ~s_rd_lat) to_snd_full <= 0;
	if (wr_d400) begin to_snd <= dout; to_snd_full <= 1; end
	if (rd_d400_old & ~rd_d400) to_main_full <= 0;
	if (s_wr & cs_lat) begin to_main <= sdout; to_main_full <= 1; end
	if (s_wr & cs_en)  nmi_en <= 1;
	if (s_wr & cs_dis) nmi_en <= 0;
	if (s_wr & cs_dac) dac <= sdout;
	if (s_wr & cs_ay & ~sa[0]) ay_reg <= sdout[3:0];
	if (s_reset) nmi_en <= 0;
	if (reset) begin to_snd_full <= 0; to_main_full <= 0; to_main <= 0; to_snd <= 0; dac <= 8'h80; end
end

////////////////////   SOUND   ////////////////////

// The AY's port A and address ca00 set volumes on Taito's boards. This board
// has no volume chip, they do nothing.
wire [9:0] ay_snd;
// The levels of an AY-3-8910 with 1 kOhm load; period 0 plays as period 1; writing R13 restarts the envelope
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) psg
(
	.rst_n(~reset), .clk(clk), .clk_en(ce_snd), .addr(ay_reg), .cs_n(~cs_ay), .wr_n(~(s_wr & sa[0])), .din(sdout),
	.sel(1'b1), .dout(), .sound(ay_snd), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

wire signed [15:0] msm_snd;
msm5232 msm (.clk(clk), .reset(reset), .ce(ce_snd), .we(s_wr_1 & cs_msm), .a(sa[3:0]), .din(sdout), .sound(msm_snd));

// MAME's levels: AY 0.15 for every voice (= 9.6 here), MSM5232 1.0, DAC 0.25
wire signed [17:0] mix = 18'(msm_snd) + 18'($signed({1'b0, ay_snd, 3'd0})) + 18'($signed({1'b0, ay_snd, 1'b0})) + 18'($signed({~dac[7], dac[6:0], 6'd0}));
always @(posedge clk) audio <= (mix > 18'sd32767) ? 16'sh7FFF : (mix < -18'sd32768) ? 16'sh8000 : mix[15:0];

endmodule

// Program ROM whose size is no power of two
module prgrom #(parameter AW = 16, N = 49152)
(
	input               clk,
	input               we,
	input      [AW-1:0] waddr,
	input         [7:0] din,
	input      [AW-1:0] addr,
	output reg    [7:0] dout
);

reg [7:0] mem[0:N-1];

always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[addr];
end

endmodule
