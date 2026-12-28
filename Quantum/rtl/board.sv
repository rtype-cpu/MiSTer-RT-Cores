//============================================================================
//  Quantum (General Computer / Atari, 1982): the game board
//
//  After the schematics SP-221: 68000, two POKEYs, X2212, vector generator.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter FAST = 0)   // simulation: 1 is a quarter of the clocks and no picture
(
	input             clk,          // 48.384 MHz: four times the crystal
	input             reset,
	input             pause,
	output reg        held,         // the game stands
	input             as_mame,      // simulation only: the waits and the start as MAME has them

	input             rom_wr,       // 00000-13FFF program, 14000-140FF state PROM
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] sw1, sw2,     // 1: closed
	input       [5:0] sys_n,        // self test, left coin, right coin, start 2, start 1, aux coin; 0: closed
	input       [3:0] track_h, track_v,     // counters 9P and 8N
	output            track_2,      // FLIP: the counters listen to the second ball
	output      [1:0] led, coin_count,

	input             nv_hold,              // the SD card side reads or writes
	input             nv_wr,
	input       [7:0] nv_addr, nv_din,
	output      [7:0] nv_dout,
	output            nv_change,

	input             flip, softer,
	input signed [3:0] h_adj, v_adj,
	output            ce_pix,
	output      [7:0] r, g, b,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

//////////////////   clocks (sheet 3B)   //////////////////

// A pause begins at once and ends when the raster is at the same place again. So the vector generator,
// which goes on showing the picture, is as far as it was, and the pause changes nothing for the program.
wire [20:0] place;
reg  [20:0] held_at;
initial held = 0;
always @(posedge clk) begin
	if (!held) begin held <= pause; held_at <= place; end
	else if (!pause && place == held_at) held <= 0;
	if (reset) held <= 0;
end

reg [5:0] div = FAST ? 6'd3 : 6'd0;                              // [2] 6 MHz, [3] 3 MHz, [4] 1.5 MHz, [5] 750 kHz
always @(posedge clk) if (!held) div <= div + (FAST ? 6'd4 : 6'd1);
wire ce_h   = !held && div[2:0] == 3;          // 6 MHz goes up
wire ce_l   = !held && div[2:0] == 7;          // and down
wire ce_750 = !held && div == 63;

reg  [7:0] div_3k;                              // 4R, 5R
reg  [3:0] div_irq;                             // 6R
reg  [7:0] wd;                                  // 4R, 5R
reg        in_reset;                            // 4L
wire       wdclr;
wire       tick_3k = ce_750 && &div_3k;
wire       tick    = tick_3k && div_irq == 14;  // carry of 6R goes up: 246.09 Hz

always @(posedge clk) begin
	if (ce_750) div_3k <= div_3k + 1'd1;
	if (tick_3k) begin
		div_irq <= &div_irq ? 4'd4 : div_irq + 1'd1;
		if (div_irq[0]) begin                   // its bit 0 goes down
			wd <= wd + 1'd1;
			if (wd == 127) in_reset <= ~in_reset;
		end
	end
	if (wdclr) wd <= 0;
	if (reset) begin div_3k <= 0; div_irq <= as_mame ? 4'd3 : 4'd4; wd <= 0; in_reset <= ~as_mame; end
end

//////////////////   processor (sheet 4A)   //////////////////

wire [23:1] a;
wire [15:0] cpu_do;
reg  [15:0] cpu_di;
wire        rw, as_n, lds_n, uds_n, e, vma_n;
wire  [2:0] fc;
wire        dtack_n, vpa_n;
reg         irq_n;
reg         mame_irq_n = 1;                  // simulation: the interrupt line, set by the test bench

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(reset | in_reset), .pwrUp(reset | in_reset),
	.enPhi1(ce_h), .enPhi2(ce_l),
	.eRWn(rw), .ASn(as_n), .LDSn(lds_n), .UDSn(uds_n), .E(e), .VMAn(vma_n),
	.FC0(fc[0]), .FC1(fc[1]), .FC2(fc[2]), .BGn(), .oRESETn(), .oHALTEDn(),
	.DTACKn(dtack_n), .VPAn(vpa_n), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(as_mame ? mame_irq_n : irq_n), .IPL1n(1'b1), .IPL2n(1'b1),
	.iEdb(cpu_di), .oEdb(cpu_do), .eab(a)
);

// address decoders 1B, 1D and 4H/J. A17 to A21 aren't looked at below 400000
wire as      = ~as_n;
wire low     = as && a[23:22] == 0;
wire rom_s   = low && a[16:14] < 5;
wire ram0_s  = low && a[16:14] == 6;
wire ram1_s  = low && a[16:14] == 7;
wire vmem_s  = as && a[23:18] == 6'b100000;
wire ios_s   = as && a[23:18] == 6'b100001;
wire nvram_s = as && a[23:18] == 6'b100100;
wire io_s    = as && a[23:18] == 6'b100101;
wire [7:0] io = io_s ? 8'd1 << a[17:15] : 8'd0; // 0 ball, 1 switches, 2 colour, 3 control, 4 recall, 5 VGRST, 6 VGGO, 7 watchdog

wire uwe = ~rw & ~uds_n;
wire lwe = ~rw & ~lds_n;

assign wdclr = io[7];
wire   iack  = as & (&fc);
assign vpa_n = as_mame | ~(ios_s | iack);
reg    mame_ack = 1;                         // simulation: the test bench answers the interrupt when MAME does

reg  [31:0] tick_l;                             // simulation: MAME's processor starts a little earlier
reg   [4:0] mame_delay = 8;
always @(posedge clk) tick_l <= {tick_l[30:0], tick};
always @(posedge clk) begin
	if (as_mame ? tick_l[mame_delay] : tick) irq_n <= 0;
	if (~vpa_n | iack | reset | in_reset) irq_n <= 1;  // sound accesses clear the interrupt, too
end

// answer to the processor: at once, for the vector memory after the arbiter (sheets 4B, 6B)
reg  mdtack_n, slot_n, v68k_n, vbufen_n;
always @(posedge clk) begin
	if (ce_h) begin
		mdtack_n <= a[23] | as_n;
		slot_n   <= div[3] | div[4];
		vbufen_n <= v68k_n;
	end
	if (as_n) vbufen_n <= 1;
	if (~vmem_s) v68k_n <= 1; else if (~slot_n) v68k_n <= 0;
end
assign dtack_n = mdtack_n & vbufen_n & ~(as && a[23:20] == 4'b1001) & ~(as_mame & (vmem_s | ios_s | (iack & mame_ack)));

//////////////////   memories   //////////////////

wire [15:0] rom_q, ram0_q, ram1_q, vram_q, vdata;
wire [11:0] vaddr;
wire  [7:0] paddr;
wire  [3:0] pdata;

progrom #(8) rom_h(.clk(clk), .waddr(rom_addr[16:1]), .din(rom_data), .we(rom_wr && !rom_addr[0] && rom_addr < 17'h14000), .raddr(a[16:1]), .dout(rom_q[15:8]));
progrom #(8) rom_l(.clk(clk), .waddr(rom_addr[16:1]), .din(rom_data), .we(rom_wr &&  rom_addr[0] && rom_addr < 17'h14000), .raddr(a[16:1]), .dout(rom_q[7:0]));

spram #(11, 8) ram_2n(.clk(clk), .addr(a[11:1]), .din(cpu_do[15:8]), .we(ram0_s & uwe), .dout(ram0_q[15:8]));
spram #(11, 8) ram_3n(.clk(clk), .addr(a[11:1]), .din(cpu_do[7:0]),  .we(ram0_s & lwe), .dout(ram0_q[7:0]));
spram #(11, 8) ram_2m(.clk(clk), .addr(a[11:1]), .din(cpu_do[15:8]), .we(ram1_s & uwe), .dout(ram1_q[15:8]));
spram #(11, 8) ram_3m(.clk(clk), .addr(a[11:1]), .din(cpu_do[7:0]),  .we(ram1_s & lwe), .dout(ram1_q[7:0]));

// the vector memory has one write line for both bytes
dpram #(12, 16) vram(.clk(clk), .a_addr(a[12:1]), .a_din(cpu_do), .a_we((as_mame ? vmem_s : ~vbufen_n) & ~rw & (uwe | lwe)), .a_dout(vram_q), .b_addr(vaddr), .b_dout(vdata));

wire       prom_w = rom_wr && rom_addr[16:8] == 9'h140;     // while loading its output doesn't matter
spram #(8, 4) prom_6h(.clk(clk), .addr(prom_w ? rom_addr[7:0] : paddr), .din(rom_data[3:0]), .we(prom_w), .dout(pdata));

//////////////////   inputs, control latch, non-volatile memory   //////////////////

wire       halt;
wire [3:0] nv_q;
reg  [7:0] control;                             // 5N
always @(posedge clk) begin
	if (io[3] & lwe) control <= cpu_do[7:0];
	if (reset) control <= 0;
end
assign coin_count = control[1:0];               // left is bit 1
assign track_2    = control[3];
assign led        = control[5:4];

// The board stores when the power goes off (UPDATE and POR, sheet 6A); the program only sets UPDATE once.
// Nobody tells the core about that moment, so it stores a while (22 ms) after the last write.
reg [19:0] nv_quiet = 0;
reg        nv_new = 0, nv_store = 0;
reg        mame_store = 1;                      // simulation: 1 stores when UPDATE is set, as MAME does
always @(posedge clk) begin
	nv_store <= 0;
	if (nvram_s & lwe) begin nv_new <= 1; nv_quiet <= 0; end
	else if (nv_new & control[2]) begin
		nv_quiet <= nv_quiet + 1'd1;
		if (&nv_quiet) begin nv_store <= 1; nv_new <= 0; end
	end
	if (reset) nv_new <= 0;
end

nvram nvram
(
	.clk(clk), .addr(a[8:1]), .din(cpu_do[3:0]), .we(nvram_s & lwe), .dout(nv_q),
	.store(as_mame & mame_store ? control[2] : nv_store), .recall(io[4]),
	.hps_hold(nv_hold), .hps_wr(nv_wr), .hps_addr(nv_addr), .hps_din(nv_din), .hps_dout(nv_dout), .change(nv_change)
);

wire [7:0] pokey1_q, pokey2_q;

always @(posedge clk)
	cpu_di <= iack    ? 16'h0019 :              // only looked at with as_mame
	          rom_s   ? rom_q :
	          ram0_s  ? ram0_q :
	          ram1_s  ? ram1_q :
	          vmem_s  ? vram_q :
	          nvram_s ? {as_mame ? 12'h000 : 12'hFFF, nv_q} :
	          io[0]   ? {as_mame ? 8'h00 : 8'hFF, track_h, track_v} :
	          io[1]   ? {8'hFF, sys_n[5], as_mame, sys_n[4:0], halt} :
	          ios_s   ? {as_mame ? 8'h00 : 8'hFF, a[5] ? pokey2_q : pokey1_q} : 16'hFFFF;

//////////////////   sound (sheet 8A)   //////////////////

reg  e_old;
wire ce_e = e_old & ~e;                         // E goes down
always @(posedge clk) e_old <= e;

reg  [10:0] mame_acc = 0;                       // simulation: MAME's 600 kHz for the sound chips
wire        mame_ce  = mame_acc < 25;
always @(posedge clk) mame_acc <= mame_acc >= (FAST ? 11'd504 : 11'd2016) - 11'd25 ? mame_acc - ((FAST ? 11'd504 : 11'd2016) - 11'd25) : mame_acc + 11'd25;
wire        snd_ce   = as_mame ? mame_ce : ce_e;

wire [10:0] snd1, snd2;
wire        cs = ios_s & (~vma_n | as_mame);
reg         cs_l, we_l; reg [4:0] a_l; reg [7:0] d_l;
always @(posedge clk)
	if (as_mame ? cs : e) begin cs_l <= cs; we_l <= ~rw & ~lds_n; a_l <= a[5:1]; d_l <= cpu_do[7:0]; end
	else if (as_mame & snd_ce) cs_l <= 0;     // without the wait for E an access is kept until E

pokey pokey1(.clk(clk), .ce(snd_ce), .reset(reset), .cs(cs_l & ~a_l[4]), .we(we_l), .addr((as_mame ? cs : e) ? a[4:1] : a_l[3:0]), .din(d_l), .dout(pokey1_q), .pot(sw2), .audio(snd1));
pokey pokey2(.clk(clk), .ce(snd_ce), .reset(reset), .cs(cs_l &  a_l[4]), .we(we_l), .addr((as_mame ? cs : e) ? a[4:1] : a_l[3:0]), .din(d_l), .dout(pokey2_q), .pot(sw1), .audio(snd2));

mixer mixer(.clk(clk), .ce(snd_ce), .mute(held), .snd1(snd1), .snd2(snd2), .audio(audio));

//////////////////   picture (sheets 6B to 10A)   //////////////////

reg [3:0] colorram[16];                         // 7F, its outputs are inverted
always @(posedge clk) if (io[2] & (uwe | lwe)) colorram[a[4:1]] <= cpu_do[3:0];

wire               start, stop, beam;
wire signed [31:0] x, y;
wire         [3:0] color, z;
avg avg
(
	.clk(clk), .ce(1'b1), .hold(held), .vgrst(io[5] | reset | in_reset), .vggo(io[6]), .start(start), .stop(stop), .halt(halt), .busy(),
	.vaddr(vaddr), .vdata(vdata), .paddr(paddr), .pdata(pdata),
	.beam(beam), .x(x), .y(y), .color(color), .z(z), .done_vec(), .done_center()
);

// the monitor stands on its side: Y runs along the raster lines. INVERTX and INVERTY are bits 6 and 7
reg signed [31:0] bx, by;
reg               bb;
reg         [3:0] bc, bz;
always @(posedge clk) begin
	bb <= beam; bz <= z;
	bc <= ~colorram[color];
	bx <= control[7] ? y : ~y;
	by <= control[6] ? ~x : x;
end

picture #(FAST) picture
(
	.clk(clk), .beam(bb), .x(bx), .y(by), .color(bc), .z(bz), .flip(flip), .softer(softer), .start(start), .stop(stop),
	.h_adj(h_adj), .v_adj(v_adj), .ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .place(place)
);

endmodule

//////////////////////////////////////////////////////////////////////////////

module progrom #(parameter DW = 8)
(
	input               clk,
	input        [15:0] waddr,
	input      [DW-1:0] din,
	input               we,
	input        [15:0] raddr,
	output reg [DW-1:0] dout
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem[40960];
always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[raddr];
end
endmodule

//////////////////////////////////////////////////////////////////////////////
// POKEY 1 goes through a 33 Hz low pass (R212, C80), both through 7 Hz high passes

module mixer
(
	input             clk, ce, mute,
	input      [10:0] snd1, snd2,
	output reg signed [15:0] audio
);

// states have 22 more bits; the factors are clock / RC * 2^22 at 604.8 kHz
localparam signed [11:0] LP = 12'sd1433;        // 220k, 22 nF
localparam signed [11:0] HP = 12'sd315;         // 220k, 100 nF

reg  signed [34:0] dc1 = 0, lp1 = 0, dc2 = 0;
wire signed [34:0] in1 = {2'b0, snd1, 22'd0};
wire signed [34:0] in2 = {2'b0, snd2, 22'd0};
reg  signed [34:0] ac1, dl, dm;
reg  signed [46:0] p1, p2, p3;
reg          [1:0] step = 0;
wire signed [34:0] level = dm >>> 18;           // all volumes at 15 are 1868: 16 times that is about full scale

always @(posedge clk) begin
	step <= {step[0], ce};
	if (ce) begin
		ac1 <= in1 - dc1;
		dl  <= in1 - dc1 - lp1;
		dm  <= in2 - lp1 - dc2;
	end
	if (step[0]) begin
		p1 <= ac1 * HP;
		p2 <= dl * LP;
		p3 <= dm * HP;
		audio <= mute ? 16'sd0 : level > 32767 ? 16'sd32767 : level < -32768 ? 16'sh8000 : level[15:0];
	end
	if (step[1]) begin
		dc1 <= dc1 + $signed(p1[46:22]);
		lp1 <= lp1 + $signed(p2[46:22]);
		dc2 <= dc2 + $signed(p3[46:22]);
	end
end

endmodule
