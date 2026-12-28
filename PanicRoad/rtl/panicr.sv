//============================================================================
//  Panic Road (Seibu Kaihatsu, 1986)
//
//  ROM image: 00000 background tiles with walls (2a, 2b, 2c, 2d side by side),
//  80000 sprites (2j, 2k side by side), these go to the SDRAM; C0000 program,
//  D0000 sound program, D8000 map, DC000 map attributes, E0000 text (13f, 15f
//  side by side), E4000 T5182, E6000 PROMs: b.14c red, a.15c green, c.13c blue,
//  12d text, 8a tiles, 10j sprites, d.9b, 10l (100 each).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module panicr
(
	input             clk,         // 48 MHz
	input             reset,
	input             pause,       // asks for a pause
	output reg        halt = 0,    // the game stands still

	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_p1, in_p2, in_sys, dsw1, dsw2,     // d400, d402, d404, d406, d407
	input       [7:0] in_coin,                              // port 30 of the sound processor

	input             flip,        // added
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            rd,
	output     [18:0] rd_addr,
	input             rd_ack,
	input      [31:0] rd_q,
	input             rd_ok,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

`ifdef SIM24
localparam [15:0] CLK_KHZ = 16'd24000;    // long simulations run with half the clocks
`else
localparam [15:0] CLK_KHZ = 16'd48000;
`endif
reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (CLK_KHZ == 16'd48000) ? &div : &div[1:0];

wire [8:0] h;
wire [7:0] v;
wire       line_end, hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .line_end(line_end), .pre_end(),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// The game stops and goes on only at one point of the picture, the start of the blanking. So
// both chips keep their place against the picture, and no interrupt gets lost or comes twice.
always @(posedge clk) begin
	if (line_end && v == 8'd239) halt <= pause;
	if (reset) halt <= 0;
end

////////////////////   PROCESSOR   ////////////////////

// V30 at 8 MHz. The processor here is an 8086 that runs with 24 MHz; v30_pace holds it back
// so that every instruction takes the time of the V30.
reg  [2:0] cdiv = 0;
always @(posedge clk) if (~halt) cdiv <= (cdiv == 3'd5) ? 3'd0 : cdiv + 1'd1;
wire tick = (CLK_KHZ == 16'd48000 ? cdiv == 3'd5 : cdiv == 3'd5 || cdiv == 3'd2) & ~halt;      // 8 MHz
wire go, idle, p_start, p_int, p_pop, p_mrm, p_flush, p_ereq, p_odd;
wire [7:0] p_byte, p_cl;
wire cce = (CLK_KHZ == 16'd48000 ? cdiv[0] : 1'b1) & ~halt & (go | ~idle | reset);

v30_pace pace
(
	.clk(clk), .ce(cce), .tick(tick), .reset(reset), .start(p_start), .start_int(p_int), .op(p_byte), .pop(p_pop), .mrm_v(p_mrm), .mrm(p_byte),
	.flush(p_flush), .ereq(p_ereq), .ereq_odd(p_odd), .cl(p_cl), .go(go)
);

wire [19:0] a;
wire [15:0] dout;
wire  [1:0] be;
wire        mrd, mwr, io, inta;
reg  [15:0] din;
reg         irq = 0;
reg   [7:0] vec = 0;

cpu8086 cpu
(
	.clk(clk), .ce(cce), .reset_n(~reset), .addr(a), .din(din), .dout(dout), .be(be), .rd(mrd), .wr(mwr), .io(io), .inta(inta),
	.t1(), .t3(), .intr(irq), .nmi(1'b0),
	.go(go), .idle(idle), .p_start(p_start), .p_int(p_int), .p_pop(p_pop), .p_mrm(p_mrm), .p_flush(p_flush), .p_ereq(p_ereq), .p_odd(p_odd), .p_byte(p_byte), .p_cl(p_cl)
);

// Two interrupts per picture, from the PROM 10L: at the start of the blanking the game does all its
// work, in the picture it only resets the watchdog.
`ifdef MAME_RULES
localparam [7:0] SECOND = 8'd255;
`else
localparam [7:0] SECOND = 8'd27;
`endif
reg [1:0] ack = 0;
always @(posedge clk) begin
	if (cce) begin
		ack <= {ack[0], inta};
		if (ack == 2'b10) irq <= 0;
	end
	if (line_end & ~halt) begin
		if (v == 8'd239)  begin irq <= 1; vec <= 8'h31; end
		if (v == SECOND)  begin irq <= 1; vec <= 8'h32; end
	end
	if (reset) begin irq <= 0; ack <= 0; end
end

wire low    = (a[19:16] == 0) & ~io;
wire cs_ram = low & (a[15:14] == 2'b00);
wire cs_col = low & (a[15:14] == 2'b10);
wire cs_txt = low & (a[15:12] == 4'hC);
wire cs_cmd = low & (a[15:8] == 8'hD0);
wire cs_shr = low & (a[15:8] == 8'hD2);
wire cs_in  = low & (a[15:8] == 8'hD4);
wire cs_reg = low & (a[15:8] == 8'hD8);
wire cs_rom = (a[19:16] == 4'hF) & ~io;
wire [1:0] we = {2{mwr}} & be;
wire       w1 = we[0] & cce;       // one clock, even address

////////////////////   REGISTERS   ////////////////////

// Scroll chip: four registers whose addresses move with bits 7 and 4 of the first one
reg  [7:0] sc_ctrl = 8'h80, sc_hi = 0, sc_lo = 0;
wire [1:0] sc_n = a[2:1] - {sc_ctrl[7], sc_ctrl[4]};
reg  [7:0] ctrl = 0;               // d80a: 0 sprites, 1 background, 2 turned picture, 3 text, 4 reading the walls, 6-7 coin counters
reg  [7:0] bank = 0;
always @(posedge clk) begin
	if (w1 & cs_reg) begin
		if (a[7:3] == 0) case (sc_n)
			2'd0: sc_ctrl <= dout[7:0];
			2'd1: sc_hi   <= dout[7:0];
			2'd2: sc_lo   <= dout[7:0];
			default: ;
		endcase
		if (a[7:0] == 8'h0A) ctrl <= dout[7:0];
		if (a[7:0] == 8'h0C) bank <= dout[7:0];
	end
	if (reset) begin sc_ctrl <= 8'h80; sc_hi <= 0; sc_lo <= 0; ctrl <= 0; bank <= 0; end
end
wire [13:0] scroll = {sc_hi[1:0], sc_hi[7:4], sc_lo[6:0], sc_lo[7]};

////////////////////   WALLS   ////////////////////

// 8000-bfff: 64 bytes for each line, 2 bits per pixel (0 flipper, 1 wall), leftmost pixel in the lowest
// bits. The column counts from the start of a page of the map, the page is the one in the picture. The
// data come 4 pixels late; with the picture turned the program expects them in another place.
wire  [5:0] wq   = ctrl[2] ? {a[5:1], ~a[0]} + 6'd2 : a[5:0] - 6'd1;
wire  [5:0] ws   = wq - scroll[7:2];
wire [11:0] wx   = scroll[13:2] + ws;          // in steps of 4 pixels
wire  [7:0] wy   = a[13:6];
wire  [7:0] wmap, watt, wrom;
wire [16:0] wa   = {watt[2:0], wmap[7:6], wy[3:0], wmap[5:0], wx[0], wx[1]};
sdpram #(17) walls (.clk(clk), .we(rom_wr && !rom_addr[19] && rom_addr[1:0] == 3), .waddr(rom_addr[18:2]), .d(rom_data), .raddr(wa), .q(wrom));
wire  [7:0] wall = {wrom[4], wrom[0], wrom[5], wrom[1], wrom[6], wrom[2], wrom[7], wrom[3]};

////////////////////   MEMORY   ////////////////////

wire [15:0] prg_q, ram_q, txt_q, obj_b;
wire  [7:0] shr_q;
wire [12:0] obj_a;
wire        snd_busy;
wire        prg_wr = rom_wr && rom_addr[19:16] == 4'hC;
sdpram #(15) prg0 (.clk(clk), .we(prg_wr & ~rom_addr[0]), .waddr(rom_addr[15:1]), .d(rom_data), .raddr(a[15:1]), .q(prg_q[7:0]));
sdpram #(15) prg1 (.clk(clk), .we(prg_wr &  rom_addr[0]), .waddr(rom_addr[15:1]), .d(rom_data), .raddr(a[15:1]), .q(prg_q[15:8]));
dpram  #(13) ram0 (.clk(clk), .we_a(we[0] & cs_ram), .addr_a(a[13:1]), .d_a(dout[7:0]),  .q_a(ram_q[7:0]),  .addr_b(obj_a), .q_b(obj_b[7:0]));
dpram  #(13) ram1 (.clk(clk), .we_a(we[1] & cs_ram), .addr_a(a[13:1]), .d_a(dout[15:8]), .q_a(ram_q[15:8]), .addr_b(obj_a), .q_b(obj_b[15:8]));

always @* begin
	din = 16'h0000;
	if (inta)        din = {8'h00, vec};
	else if (cs_rom) din = prg_q;
	else if (cs_ram) din = ram_q;
	else if (cs_txt) din = txt_q;
	else if (cs_col) din = {wall, wall};
	else if (cs_shr) din = {8'h00, shr_q};
	else if (cs_cmd && a[7:1] == 7'd2) din = {15'd0, snd_busy};
	else if (cs_in) case (a[7:1])
		7'd0: din = {8'h00, in_p1};
		7'd1: din = {8'h00, in_p2};
		7'd2: din = {8'h00, in_sys};
		7'd3: din = {dsw2, dsw1};
		default: ;
	endcase
end

////////////////////   PICTURE AND SOUND   ////////////////////

wire [11:0] col;
video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .line_end(line_end), .flip(flip),
	.a(a[11:0]), .din(dout), .txt_we(we & {2{cs_txt}}), .txt_q(txt_q), .scroll_now(scroll), .ctrl_now(ctrl[3:0]), .bank_now(bank[2:0]),
	.obj_a(obj_a), .obj_q(obj_b), .wx(wx[11:2]), .wy(wy[7:4]), .wmap(wmap), .watt(watt),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.rd(rd), .rd_addr(rd_addr), .rd_ack(rd_ack), .rd_q(rd_q), .rd_ok(rd_ok), .rgb(col)
);
assign rgb = {{2{col[11:8]}}, {2{col[7:4]}}, {2{col[3:0]}}};
always @(posedge clk) if (ce_pix) {hblank, vblank, hsync, vsync} <= {hb, vb, hs, vs};

sound sound
(
	.clk(clk), .reset(reset), .pause(halt),
	.main_a(a[7:1]), .main_din(dout[7:0]), .main_we(we[0] & cs_shr), .main_q(shr_q),
	.main_irq(w1 && cs_cmd && a[7:1] == 0), .main_take(w1 && cs_cmd && a[7:1] == 1), .main_free(w1 && cs_cmd && a[7:1] == 3), .busy(snd_busy),
	.in_coin(in_coin), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .audio(audio)
);

endmodule
