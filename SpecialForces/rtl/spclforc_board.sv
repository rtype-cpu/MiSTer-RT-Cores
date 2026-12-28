//============================================================================
//  Special Forces (Senko, 1985): a Donkey Kong board whose processor is
//  replaced by a small board with a Signetics 2650 and an SN76496
//
//  The crystal of the video board is 61.44 MHz. Dots 6.144 MHz, DMA and sound
//  chip 3.072 MHz, processor 1.536 MHz (as MAME has it, not known for sure).
//
//  The sound part of the Donkey Kong board is not used: its program is gone and
//  the game never touches the lines of its analog effects.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module spclforc_board
#(parameter DOT = 8)                  // clocks for each dot: 8 is 49.152 MHz. 3 is enough, for the simulation
(
	input             clk,
	input             reset,
	input             pause,
	input             as_mame,        // simulation: time of each instruction as in MAME

	// 0000 program, 4000 characters, 5000 objects, 9000 colours
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0, in1, in2, dsw,
	input       [2:0] coin,           // coin 1, coin 2, service: see coins.sv

	input             turn,
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output     [23:0] rgb,
	output      [7:0] pen,
	output            hblank, vblank, hsync, vsync,
	output     [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg [3:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 4'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

// A pause begins and ends with the end of a picture, so it is always a number of
// whole pictures long. To the program no time has passed: the beam is where it
// was, and the interrupts in between are left out.
reg       hold = 0;
reg [3:0] ddiv = 0;                                                  // 3.072 MHz
reg [7:0] ndiv = 0;                                                  // and a sixteenth of it
wire      ce_dma = !hold && ddiv == 0;
wire      ce_snd = !hold && ndiv == 0;
always @(posedge clk) if (!hold) begin
	ddiv <= (ddiv == 2 * DOT - 1) ? 4'd0 : ddiv + 1'd1;
	ndiv <= (ndiv == 32 * DOT - 1) ? 8'd0 : ndiv + 1'd1;
end

// a cycle of the processor is three of its clocks
localparam signed [11:0] CYCLE = 12 * DOT;
wire       first, stopped, ret_taken;
reg  [6:0] cdiv = 0;
reg        ce_cpu = 0;
`ifdef VERILATOR
// MAME does an instruction at once and then lets its time pass
reg signed [11:0] owe = 0;
reg        ret_old = 0;
always @(posedge clk) begin
	ce_cpu <= 0;
	if (as_mame) begin
		if (!hold) begin
			cdiv <= cdiv[1:0] + 1'd1;
			owe  <= owe - 1'd1;
			if (ret_taken && !ret_old) begin owe <= owe + 2 * CYCLE - 1'd1; ret_old <= 1; end
			else if (ce_cpu) begin owe <= owe + CYCLE - 1'd1; ret_old <= 0; end
			else if (first && (owe > 0 || stopped)) begin cdiv <= 0; if (stopped && owe < 0) owe <= 0; end
			else if (cdiv[1:0] == 3) ce_cpu <= 1;
		end
		if (reset) owe <= 0;
	end
	else if (!hold) begin
		cdiv   <= (cdiv == CYCLE - 1) ? 7'd0 : cdiv + 1'd1;
		ce_cpu <= (cdiv == CYCLE - 1);
	end
end
`else
always @(posedge clk) if (!hold) begin
	cdiv   <= (cdiv == CYCLE - 1) ? 7'd0 : cdiv + 1'd1;
	ce_cpu <= (cdiv == CYCLE - 1);
end
else ce_cpu <= 0;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
wire blank = v >= 9'd240 || v < 9'd16;
wire picture_end = line_start && v == 9'd239;

// ---------------------------------------------------------------- processor

wire [14:0] ca;
wire  [7:0] cdo;
wire        rd, wr, io, io_ext, intack, fo;
reg   [7:0] cdi;
reg         irq = 0;
wire        hrq;
assign      stopped = hrq;

s2650 cpu
(
	.clk(clk), .ce(ce_cpu), .reset(reset),
	.addr(ca), .dout(cdo), .din(cdi), .rd(rd), .wr(wr), .io(io), .io_ext(io_ext), .intack(intack),
	.irq(irq), .halt_n(~hrq), .sense(~blank), .flag(fo), .first(first), .ret_taken(ret_taken)
);

// The interrupt comes with the end of the picture and waits until it is taken
always @(posedge clk) begin
	if (ce_cpu && intack) irq <= 0;
	if (picture_end && !hold) irq <= 1;
	if (picture_end) hold <= pause;
	if (reset) begin irq <= 0; hold <= 0; end
end

// ---------------------------------------------------------------- memory map

// Address lines 13 and 14 choose one of four parts of the program at 0000-0FFF.
// 1000-1FFF is the Donkey Kong board, in another order than its own processor
// had it. The PROM 82s147 on the small board does that:
//   1000 objects (7000)   1400 switches (7C00)   1600 RAM (6600)
//   1800 characters (7400)   1C00 RAM (6000)   1F80 DMA controller (7800)
wire w      = ce_cpu & wr & ~io;
wire board  = ca[12];
wire sel_io = board && ca[11:9] == 3'b010;                           // 1400-15FF
wire sel_dc = board && ca[11:7] == 5'b11111;                         // 1F80-1FFF
wire w_ram  = w & board & ~sel_io & ~sel_dc;
wire w_io   = w & sel_io;

wire [7:0] rom_q, ram_q;
dpram #(14) main_rom
(
	.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:14] == 0), .a_dout(),
	.b_addr({ca[14:13], ca[11:0]}), .b_dout(rom_q)
);

// The controller has the addresses of the Donkey Kong board
wire [15:0] da;
wire  [7:0] latch;
wire        dma_wr;
reg   [2:0] dma_part;
always @(*) case (da[14:10])
	5'h18:   dma_part = 3'b111;                                      // 6000 -> 1C00
	5'h19:   dma_part = 3'b101;                                      // 6400 -> 1400
	5'h1D:   dma_part = 3'b110;                                      // 7400 -> 1800
	default: dma_part = 3'b100;                                      // 7000 -> 1000
endcase

// One memory for everything the processor can read back. The picture has copies.
reg  [11:0] clr = 0;                                                 // cleared before the start, as MAME has it
always @(posedge clk) clr <= reset ? clr + 1'd1 : 12'd0;
wire        dma_bus = hrq & first;
wire [11:0] ma = reset ? clr : dma_bus ? {dma_part[1:0], da[9:0]} : ca[11:0];
wire  [7:0] md = reset ? 8'd0 : dma_bus ? latch : cdo;
wire        mw = reset | w_ram | dma_wr;
dpram #(12) ram (.clk(clk), .a_addr(ma), .a_din(md), .a_we(mw), .a_dout(ram_q), .b_addr(12'd0), .b_dout());

wire [9:0] vram_a, obj_a;
wire [7:0] vram_q, obj_q;
dpram #(10) obj_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(md), .a_we(mw && ma[11:10] == 2'd0), .a_dout(), .b_addr(obj_a),  .b_dout(obj_q));
dpram #(10) chr_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(md), .a_we(mw && ma[11:10] == 2'd2), .a_dout(), .b_addr(vram_a), .b_dout(vram_q));

dma8257 dma
(
	.clk(clk), .ce(ce_dma), .reset(reset), .wr(w & sel_dc), .a(ca[3:0]), .din(cdo),
	.drq(drq), .hrq(hrq), .hlda(first), .addr(da), .mdi(ram_q), .latch(latch), .mwr(dma_wr)
);

// Latches of the Donkey Kong board at 1580-1587: 2 flip, 3 half of the object
// memory, 5 start of the DMA, 6 and 7 colours. 4 was its interrupt mask, which
// the program still writes. 1400 and 1500-1507 went to the sound part.
reg       flip, obj_bank, drq;
reg [1:0] pal_bank;
always @(posedge clk) begin
	if (w_io && ca[8:7] == 2'b11) case (ca[6:0])
		2: flip        <= cdo[0];
		3: obj_bank    <= cdo[0];
		5: drq         <= cdo[0];
		6: pal_bank[0] <= cdo[0];
		7: pal_bank[1] <= cdo[0];
		default: ;
	endcase
	if (reset) {flip, obj_bank, drq, pal_bank} <= 0;
end

// Port 0 belongs to a PAL that nobody has read. The program looks at it once,
// after the start: with the flag output at 0 it must stand still for half a
// second, with 1 it must have changed. After each write to the sound chip it
// is read again and nothing is done with it. As in MAME: a counter.
reg [7:0] guard;
reg       fo_old;
always @(posedge clk) begin
	fo_old <= fo;
	if (ce_cpu && rd && io_ext && ca[7:0] == 0 && fo) guard <= guard - 1'd1;
	if (fo & ~fo_old) guard <= 8'hFB;
	if (reset) begin guard <= 0; fo_old <= 0; end
end

wire coin_line;
coins coins
(
	.clk(clk), .reset(reset), .sw(coin), .line(coin_line),
	.seen(ce_cpu && rd && !io && sel_io && ca[8:0] == 9'h100)
);

reg [7:0] in_q;
always @(posedge clk) begin
	case (ca[8:7])
		0: in_q <= in0;
		1: in_q <= in1;
		2: in_q <= {in2[7] | coin_line, in2[6:0]};
		3: in_q <= dsw;
	endcase
	cdi <= intack ? 8'h03 : io ? (io_ext && ca[7:0] == 0 ? guard : 8'h00)
	     : !board ? rom_q : sel_io ? in_q : sel_dc ? 8'h00 : ram_q;
end

// ---------------------------------------------------------------- sound

wire [14:0] psg;
sn76489a sn (.clk(clk), .ce(ce_snd), .reset(reset), .wr(ce_cpu & wr & io & ~io_ext & ca[14]), .din(cdo), .out(psg));
assign audio = {1'b0, psg};

// ---------------------------------------------------------------- picture

video video
(
	.clk(clk), .ce_pix(ce_pix), .line_start(line_start), .h(h), .v(v),
	.flip(flip), .turn(turn), .obj_bank(obj_bank), .pal_bank(pal_bank),
	.vram_a(vram_a), .vram_q(vram_q), .obj_a(obj_a), .obj_q(obj_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.pen(pen), .rgb(rgb)
);

endmodule
