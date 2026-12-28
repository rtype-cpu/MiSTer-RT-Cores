//============================================================================
//  SNK Micon-Kit board (1978): Micon-Kit Part II, Space Micon Kit
//
//  8080A at 18.432 MHz / 9, 8255, 1 bit per pixel picture from 4 KB of RAM,
//  10 MHz picture crystal, tone generator with 15 pitches.
//
//  No schematic of the board is known. Memory map, ports and tone pitch are
//  from the notes in MAME's miconkit.cpp; the picture timing is the one that
//  file proposes: 5 MHz dots, 320 a line, 262 lines = 15.625 kHz, 59.64 Hz.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module miconkit
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,

	input             space,        // 0 = Micon-Kit Part II, 1 = Space Micon Kit

	// controls, active low as on the board
	input       [1:0] serve_n,      // player 2, player 1
	input       [6:0] paddle1,
	input       [6:0] paddle2,
	input       [7:1] in4,          // lives, coinage, replay x2, coin, start 2, start 1

	// picture
	input             flip,         // not on the board
	input             overlay,      // colour sheet of the cabinet
	output reg        ce_pix,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg [23:0] rgb,
	output reg        frame,        // one clock at the start of vertical blanking

	output     [15:0] audio,        // signed
	output      [1:0] lamp,         // start 2, start 1
	output            p2_turn,      // input select: player 2 is at the controls

	input             dl_wr,
	input      [12:0] dl_addr,
	input       [7:0] dl_data

`ifdef SIM
	, input           ext_en
	, input     [1:0] ext_flag     // PC6, PC4
	, output    [1:0] dbg_flag
	, output   [15:0] dbg_a
	, output    [7:0] dbg_st
	, output          dbg_rd
	, output          dbg_wr
	, output    [7:0] dbg_di
	, output    [7:0] dbg_do
`endif
);

//////////////////////////// CPU clock: 40 MHz * 32 / 625 = 2.048 MHz

reg [9:0] cdiv;
reg [4:0] cph;
`ifdef SIM_FAST                         // simulation only: 4 clocks a CPU clock
wire      ctick = cph == 3;
localparam F2 = 1;
`else
wire      ctick = cdiv >= 10'd593;
localparam F2 = 8;
`endif
always @(posedge clk) begin
	if(~pause) begin
		cdiv <= ctick ? cdiv - 10'd593 : cdiv + 10'd32;
		cph  <= ctick ? 5'd0 : cph + 1'd1;
	end
end
reg f1, f2;
always @(posedge clk) begin
	f1 <= ~pause & ctick;
	f2 <= ~pause & (cph == F2);
end

//////////////////////////// CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        sync, wr_n;

cpu8080 cpu
(
	.clk(clk),
	.f1(f1),
	.f2(f2),
	.reset(reset),
	.a(a),
	.dout(cpu_do),
	.din(cpu_di),
	.sync(sync),
	.wr_n(wr_n),
	.irq(1'b0),                   // the board uses no interrupts
	.inte()
);

// 8228: status byte, taken while SYNC is high
reg [7:0] st;
always @(posedge clk) if(f1 & sync) st <= cpu_do;
wire st_out = st[4];
wire st_inp = st[6];
wire st_mem = ~st_out & ~st_inp;

// DBIN: from f2 of T2 to f2 of T3 in every machine cycle that reads (status bit 1), but not in a halt (bit 3)
reg dbin;
always @(posedge clk) begin
	if(reset)   dbin <= 0;
	else if(f2) dbin <= sync & st[1] & ~st[3];
end

reg dbin_d, wr_d;
always @(posedge clk) begin
	dbin_d <= dbin;
	wr_d   <= wr_n;
end
wire rd_end = dbin_d & ~dbin;
wire wr_stb = wr_d & ~wr_n;

//////////////////////////// memory

wire rom_cs  = space ? ~|a[15:13]            : ~|a[15:12];
wire ram_cs  = space ? a[15:10] == 6'b010000 : a[15:8] == 8'h40;
wire vram_cs = a[15:12] == 4'h7;

reg [7:0] rom[8192];
reg [7:0] rom_q;
always @(posedge clk) begin
	if(dl_wr) rom[dl_addr] <= dl_data;
	rom_q <= rom[a[12:0]];
end

reg [7:0] ram[1024] /*verilator public_flat_rw @(posedge clk)*/;
reg [7:0] ram_q;
initial for(int i=0; i<1024; i++) ram[i] = 0;
always @(posedge clk) begin
	if(wr_stb & st_mem & ram_cs) ram[a[9:0]] <= cpu_do;
	ram_q <= ram[a[9:0]];
end

reg [7:0] vram[4096] /*verilator public_flat_rd*/ /* synthesis ramstyle = "no_rw_check" */;
reg [7:0] vram_q, vid_q;
initial for(int i=0; i<4096; i++) vram[i] = 0;
always @(posedge clk) begin
	if(wr_stb & st_mem & vram_cs) vram[a[11:0]] <= cpu_do;
	vram_q <= vram[a[11:0]];
end
always @(posedge clk) vid_q <= vram[vid_a];

//////////////////////////// ports

wire       io_block = a[7:4] == (space ? 4'h3 : 4'h0) && ~a[3];
wire       ppi_cs   = io_block & ~a[2];
wire       in4_cs   = io_block & a[2:0] == 3'd4;
wire [7:0] ppi_do;
wire [7:0] pb /*verilator public_flat_rd*/;
wire [7:0] pc /*verilator public_flat_rd*/;
wire       flag6, flag4;

ppi8255 ppi
(
	.clk(clk),
	.reset(reset),
	.a(a[1:0]),
	.din(cpu_do),
	.dout(ppi_do),
	.wr(wr_stb & st_out & ppi_cs),
	.rd_end(rd_end & st_inp & ppi_cs),
	.pa_i({1'b0, pc[0] ? paddle2 : paddle1}),
	.pb_o(pb),
	.pc_i({1'b1, flag6, 1'b1, flag4, 4'hF}),
	.pc_o(pc)
);

assign lamp    = pc[2:1];
assign p2_turn = pc[0];

always @(*) begin
	cpu_di = 8'h00;                // nothing there: as MAME
	if(st_inp) begin
		if(ppi_cs) cpu_di = ppi_do;
		if(in4_cs) cpu_di = {in4, serve_n[pc[0]]};
	end
	else begin
		if(rom_cs)  cpu_di = rom_q;
		if(ram_cs)  cpu_di = ram_q;
		if(vram_cs) cpu_di = vram_q;
	end
end

//////////////////////////// tone: 248 Hz * pitch, half period = 40 MHz / (2 * 248 * pitch)

wire [3:0] pitch = pb[3:0];
reg  [3:0] pitch_d;
reg [16:0] tcnt;
reg        tone;
always @(posedge clk) begin
	pitch_d <= pitch;
	if(pitch_d != pitch) begin
		tcnt <= 0;
		tone <= 1;
	end
	else if(~pause) begin
		if(tcnt + pitch >= 17'd80645) begin
			tcnt <= tcnt + pitch - 17'd80645;
			tone <= ~tone;
		end
		else tcnt <= tcnt + pitch;
	end
end
assign audio = (pitch_d == 0 || pause) ? 16'sd0 : tone ? 16'sd8192 : -16'sd8192;

//////////////////////////// picture

reg [2:0] pdiv;
reg [8:0] h, v;                   // v 0-255 = line of the picture RAM
always @(posedge clk) begin
	pdiv   <= pdiv + 1'd1;
	ce_pix <= pdiv == 7;
	frame  <= 0;
	if(pdiv == 7) begin
		h <= h + 1'd1;
		if(h == 319) begin
			h <= 0;
			v <= (v == 261) ? 9'd0 : v + 1'd1;
			frame <= v == 231;
		end
	end
end

wire vbl = v < 24 || v >= 232;

// Blanking flag: low on PC6 and high on PC4 (the paddle strobe), polarity as in MAME.
// The real position is not known. MAME ends it at the first line of its cropped picture, but both programs
// draw all moving objects right after it ends and need up to 22 lines, which would be in view there.
// It has to be long as well: Space Micon Kit sometimes starts looking for it late, and with a pulse of
// only the 6 lines after the picture RAM it misses one and loses a picture.
// Lines 240-261 meet both: the drawing is over before the first line in view (24), and the games run
// picture for picture as in MAME.
wire flag4_i = v >= 240;
wire flag6_i = ~flag4_i;
`ifdef SIM
assign {flag6, flag4} = ext_en ? ext_flag : {flag6_i, flag4_i};
assign dbg_flag = {flag6, flag4};
assign dbg_a   = a;
assign dbg_st  = st;
assign dbg_rd  = rd_end;
assign dbg_wr  = wr_stb;
assign dbg_di  = cpu_di;
assign dbg_do  = cpu_do;
`else
assign {flag6, flag4} = {flag6_i, flag4_i};
`endif

wire  [7:0] vx = flip ? 8'd239 - h[7:0] : h[7:0];
wire  [7:0] vy = flip ? ~v[7:0] : v[7:0];
wire [11:0] vid_a = {vy[7:1], vx[7:3]};

// colour sheets, as MAME's artwork: stripes along the picture, or one orange sheet
reg [23:0] sheet;
wire [4:0] col = vx[7:3];
always @(*) begin
	sheet = 24'hFFFF33;
	if(col == 6 || col == 23) sheet = 24'hFF3333;
	if(col == 8 || col == 21) sheet = 24'h33FF33;
	if(col == 9 || col == 20) sheet = 24'hFF9933;
	if(col >= 10 && col <= 19) sheet = 24'hFFFFFF;
	if(space) sheet = 24'hFF9933;
	if(~overlay) sheet = 24'hFFFFFF;
end

always @(posedge clk) if(pdiv == 7) begin
	hblank <= h >= 240;
	vblank <= vbl;
	hsync  <= h >= 260 && h < 284;
	vsync  <= v >= 251 && v < 254;
	rgb    <= (h < 240 && ~vbl && vid_q[vx[2:0]]) ? sheet : 24'd0;
end

endmodule
