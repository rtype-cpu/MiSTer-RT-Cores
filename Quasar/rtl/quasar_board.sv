//============================================================================
//  Quasar (Zaccaria / Zelco, 1980), from the circuit diagrams in the manual
//
//  Signetics 2650A, three 2636 for the objects, 32 x 32 characters, an effect
//  layer of coloured 8 x 8 blocks in three brightnesses, one shell per line,
//  and a sound board with an 8035.
//
//  clk is 57.27 MHz, 4 times the crystal. Processor clk / 32, dots clk / 12.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// A shell is one dot and lies behind the characters, from the schematics in the manual; this
// differs from MAME, which paints 2 x 2 dots over them.
//
// Any dot of a character counts for a collision, from the schematics in the manual; this
// differs from MAME, which counts one colour only.
//
// The blanking lasts 65 lines, from the schematics in the manual; this differs from MAME,
// which has 55.
module quasar_board #(parameter MAME = 0,   // 1, simulation only: whole screens and interrupts at MAME's times
                      parameter SOUND = 1)  // 0, simulation only: without the sound board, to save time
(
	input             clk,
	input             reset,
	input             pause,

	input             osd_flip,     // added: turn the picture
	input             fast,         // added: 284 instead of 312 lines
	input             short_line,   // added: shorter picture
	input             short_blank,  // added: the processor's blanking lasts 55 lines, about as in MAME, not 65

	input             rom_wr,
	input      [15:0] rom_addr,     // 0000-5FFF program, 6000 characters, 7800 PROM, 8000 sound
	input       [7:0] rom_data,

	input       [7:0] in0,
	input       [7:0] in1,
	input       [7:0] dsw0,
	input       [7:0] dsw1,
	input       [3:0] snd_sw,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	input             sim_cpu,      // only with MAME = 1
	input             sim_raster,
	input             mame_rules,   // simulation only: MAME's shells and collisions, not the board's

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output     [15:0] audio
);

reg rst = 1;
always @(posedge clk) rst <= reset;

// ---------------------------------------------------------------- raster
//
// The sync chip (2621) counts 227 periods of 16 clk per line. 44 of them are
// the horizontal reset, so 244 dots are left. The characters come 8 dots after
// the end of that reset; here that is x = 0, and 236 dots remain.
//
// Lines count from the end of the vertical reset. The board's own blanking
// (VRST#, also the processor's SENSE and interrupt) ends with line 8 and
// starts with line 255; the picture is 247 lines high.
//
//   clk in the line   0-2831 picture, 2880-3151 sync, back to 0 at 3632
//   lines             8-254 picture, 270-311 vertical reset, 282-285 sync

localparam  [3:0] DOT     = (MAME != 0) ? 4'd4 : 4'd12;   // clk per dot
localparam [11:0] H_TOTAL = (MAME != 0) ? 12'd1220 : 12'd3632, HS_START = 12'd2880, HS_LEN = 12'd272;
localparam [11:0] H_PIC   = (MAME != 0) ? 12'd928 : 12'd2832;
localparam  [7:0] X_LAST  = (MAME != 0) ? 8'd231 : 8'd235;
localparam  [8:0] V_FIRST = (MAME != 0) ? 9'd16 : 9'd8;
localparam  [8:0] V_LAST  = (MAME != 0) ? 9'd255 : 9'd254;
localparam  [8:0] V_RESET = 9'd270;

wire        run_raster = (MAME == 0) || sim_raster;
reg  [11:0] hc = 0;
reg   [8:0] v = 0;
reg   [3:0] sub = 0;                // clk in the dot
reg   [7:0] x = 0;
wire        tick = run_raster && (sub == DOT - 4'd1);
wire        h_end = (hc == H_TOTAL - 1'd1);
wire  [8:0] v_total = fast ? 9'd284 : 9'd312;
wire  [8:0] v_next = (v >= v_total - 1'd1) ? 9'd0 : v + 1'd1;
wire        hb = (hc >= H_PIC);
wire        vb = (v < V_FIRST) || (v > V_LAST);

always @(posedge clk) if (run_raster) begin
	hc  <= h_end ? 12'd0 : hc + 1'd1;
	sub <= (h_end || sub == DOT - 4'd1) ? 4'd0 : sub + 1'd1;
	if (h_end) begin v <= v_next; x <= 0; end
	else if (tick) x <= x + 1'd1;
end

wire vrst = (v >= V_RESET);
wire [8:0] blank_at = !short_blank ? 9'd255 : fast ? 9'd261 : 9'd265;
wire blank = (v >= blank_at) || (v < 9'd8);              // VRST#
reg  blank_old;
always @(posedge clk) blank_old <= blank;

// Pause starts and ends with line 255, after a complete picture. Nothing the
// program could notice happens in between, so it goes on as if there had been
// no pause.
reg  paused = 0;
always @(posedge clk) if (rst) paused <= 0; else if (run_raster && h_end && v == 9'd254) paused <= pause;

reg  sim_sense = 0;                                      // simulation only

// position in the picture before turning
reg  flip;
always @(posedge clk) if (vb) flip <= osd_flip;
wire       next_vb = (v_next < V_FIRST) || (v_next > V_LAST);
wire [7:0] sx = flip ? X_LAST - x : x;
wire [8:0] sy = (flip & ~vb)      ? V_FIRST + V_LAST - v : v;
wire [8:0] ny = (flip & ~next_vb) ? V_FIRST + V_LAST - v_next : v_next;

wire line_prep = run_raster && (hc == H_PIC + 12'd8);

// ---------------------------------------------------------------- processor
//
// The 2636 holds the processor back when it is read: its answer goes through
// three stages of a shift register that runs with the processor's clock.
//
// In the added 55.5 Hz mode the blanking is 28 lines shorter. The processor
// runs faster there, so that it gets as much done as on the board: the
// program's speed depends on that.

localparam [1:0] PVI_WAIT = 2'd3;

reg  [4:0] cdiv;
reg  [1:0] waited;
wire [2:0] pvi_sel;
wire [4:0] cdiv_last = (fast & blank) ? 5'd17 : 5'd31;
wire       cpu_reading, cpu_mem, inta;
wire       hold = (MAME == 0) && cpu_reading && cpu_mem && !inta && (pvi_sel != 0) && (waited != PVI_WAIT);
wire       cpu_rd, cpu_wr;
reg        ce_cpu;
always @(posedge clk) begin
	if (MAME == 0) begin
		ce_cpu <= 0;
		if (!paused) begin
			if (cdiv >= cdiv_last) begin
				cdiv <= 0;
				if (hold) waited <= waited + 1'd1; else ce_cpu <= 1;
			end
			else cdiv <= cdiv + 1'd1;
		end
		if (cpu_rd | rst) waited <= 0;
	end
	else begin
		cdiv <= sim_cpu ? ((cdiv == 5'd3) ? 5'd0 : cdiv + 1'd1) : cdiv;
		ce_cpu <= sim_cpu && cdiv == 5'd3;
	end
end

wire [14:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        cpu_ext, cpu_dc, opcode;
reg         irq;
s2650 #(.RETC_LONG(MAME)) cpu
(
	.clk(clk), .reset(rst), .ce(ce_cpu),
	.addr(a), .dout(cpu_do), .din(cpu_di), .rd(cpu_rd), .wr(cpu_wr), .reading(cpu_reading),
	.mem(cpu_mem), .ext(cpu_ext), .dc(cpu_dc), .opcode(opcode),
	.int_req(irq), .inta(inta), .sense((MAME != 0) ? sim_sense : blank), .flag()   // FLAG only feeds the watchdog
);

always @(posedge clk) begin
	if (rst || (inta && cpu_rd)) irq <= 0;
	if (blank && !blank_old && !rst && !paused && MAME == 0) irq <= 1;
end

// ---------------------------------------------------------------- memory
//
//   0000-13FF program, 4000-53FF its second half
//   1400      shells, one per line        in every 8K
//   1500      2636 no. 1, 1600 no. 2, 1700 no. 3
//   1800      characters, colours, effects or the effect switch, see page
//   1C00      work RAM
//   2000-33FF program

wire mem_wr  = cpu_wr & cpu_mem & ~inta;
wire mem_rd  = cpu_rd & cpu_mem & ~inta;
wire upper   = (a[12:10] >= 3'd5);
wire s14     = upper & (a[11:8] == 4'h4);
assign pvi_sel[0] = upper & (a[11:8] == 4'h5);
assign pvi_sel[1] = upper & (a[11:8] == 4'h6);
assign pvi_sel[2] = upper & (a[11:8] == 4'h7);
wire scr_sel = upper & (a[11:10] == 2'b10);
wire ram_sel = upper & (a[11:10] == 2'b11);

reg [1:0] page;                     // what is at 1800
reg [1:0] io_page;                  // which switches are read

wire [7:0] rom_q, ram_q, shl_q, chr_q, eff_q, v_shl, v_chr, v_eff;
wire [2:0] col_q, v_col;
wire [7:0] pvi_q[0:2];

dpram #(15) rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[15]), .a_dout(),
	.b_addr({a[14] & ~a[13], a[13:0]}), .b_dout(rom_q)
);
dpram #(10) ram
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & ram_sel), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);
dpram #(8) shells
(
	.clk(clk), .a_addr(a[7:0]), .a_din(cpu_do), .a_we(mem_wr & s14), .a_dout(shl_q),
	.b_addr(sy[7:0]), .b_dout(v_shl)
);
wire [9:0] v_cell = {sy[7:3], sx[7:3]};
dpram #(10) characters
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & scr_sel & page == 2'd0), .a_dout(chr_q),
	.b_addr(v_cell), .b_dout(v_chr)
);
dpram #(10, 3) colours
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do[2:0]), .a_we(mem_wr & scr_sel & page == 2'd1), .a_dout(col_q),
	.b_addr(v_cell), .b_dout(v_col)
);
dpram #(10) effects
(
	.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & scr_sel & page == 2'd2), .a_dout(eff_q),
	.b_addr(v_cell), .b_dout(v_eff)
);

reg [3:0] coll;
always @(posedge clk) begin
	if (inta)            cpu_di <= 8'h0A;
	else if (!cpu_mem) begin
		if (cpu_ext) case (io_page)
			2'd0: cpu_di <= in0;
			2'd1: cpu_di <= in1;
			2'd2: cpu_di <= dsw0;
			2'd3: cpu_di <= dsw1;
		endcase
		else if (cpu_dc) cpu_di <= mame_rules ? 8'h00 : 8'h88;    // two counters for a trackball, not connected
		else             cpu_di <= {mame_rules ? 4'h0 : 4'hF, coll};
	end
	else if (s14)        cpu_di <= (MAME != 0) ? ~shl_q : 8'hFF;       // the board can't read them
	else if (pvi_sel[0]) cpu_di <= pvi_q[0];
	else if (pvi_sel[1]) cpu_di <= pvi_q[1];
	else if (pvi_sel[2]) cpu_di <= pvi_q[2];
	else if (scr_sel)    cpu_di <= (MAME != 0) ? {5'd0, col_q} : (page == 2'd0) ? chr_q : (page == 2'd1) ? {5'h1F, col_q} : (page == 2'd2) ? eff_q : 8'hFF;
	else if (ram_sel)    cpu_di <= ram_q;
	else                 cpu_di <= rom_q;
end

reg [7:0] effect;                   // 5-4: brightness of the effects, 3 = off
reg [7:0] snd;                      // 4 enemy shot, 3-0 to the sound processor
always @(posedge clk) begin
	if (cpu_wr && !cpu_mem) begin
		if (cpu_ext) begin if (a[3]) io_page <= a[1:0]; else page <= a[1:0]; end
		else if (cpu_dc) snd <= cpu_do;
	end
	if (mem_wr && scr_sel && page == 2'd3) effect <= cpu_do;
	if (rst) begin page <= 0; io_page <= 0; effect <= (MAME != 0) ? 8'h00 : 8'h30; snd <= 0; end
end

// ---------------------------------------------------------------- objects

wire       in_picture = tick & ~hb & ~vb;
wire       in_lines   = (MAME != 0) ? ~vb : (v < V_RESET);
wire [2:0] drawn, tone;
wire [2:0] pcol[0:2];
wire       line_off = (v_next < 9'd3) || (v_next >= ((MAME != 0) ? 9'd256 : V_RESET));
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : pvi
	s2636 #(.VRLE(MAME == 0), .LATE((MAME != 0) ? 13 : 0)) chip
	(
		.clk(clk), .reset(rst), .pause(paused),
		.addr(a[7:0]), .din(cpu_do), .dout(pvi_q[g]), .wr(mem_wr & pvi_sel[g]), .rd(mem_rd & pvi_sel[g]),
		.vrst(vrst), .line_prep(line_prep), .first(v_next == 9'd3), .line_off(line_off),
		.flip(flip), .line(ny),
		.px({1'b0, sx} + 9'd26), .ce(tick & ~hb & in_lines), .drawn(drawn[g]), .color(pcol[g]), .tone(tone[g])
	);
end endgenerate

// ---------------------------------------------------------------- characters
//
// sx changes on a tick; the character is there one clk later, its dots after
// two, all in time for the next tick.

wire [7:0] gfx_q[0:2];
generate for (g = 0; g < 3; g = g + 1) begin : gfx
	dpram #(11) rom
	(
		.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:11] == 5'b01100 + g), .a_dout(),
		.b_addr({v_chr, sy[2:0]}), .b_dout(gfx_q[g])
	);
end endgenerate

wire [2:0] bitn = ~sx[2:0];
wire       in_map = ~sy[8];
wire [2:0] dot  = {gfx_q[0][bitn], gfx_q[1][bitn], gfx_q[2][bitn]};

// The colour PROM: 0-2 the dot, 3-5 the colour, 6-8 the objects. Where an
// object is, it gives 0. Bit 3 lets effects and shells through.
reg [3:0] prom[0:63];
always @(posedge clk) if (rom_wr && rom_addr[15:6] == 10'b0111100000) prom[rom_addr[5:0]] <= rom_data[3:0];
wire [3:0] pal = prom[{v_col, dot}];

// ---------------------------------------------------------------- shells: one dot, 8 dots left of the number

wire [7:0] shell_x = v_shl - 8'd8;
wire       shell_1 = in_map && (v_shl[7:2] != 6'h3F) && (v_shl >= 8'd8) && (sx == shell_x);
wire       shell;
wire       coll_dot;
generate if (MAME == 0) begin : board_rules
	assign shell    = shell_1;
	assign coll_dot = (dot != 0);
end
else begin : sim_rules
	// MAME paints 2 x 2 dots, and only characters of colour 0 collide. It keeps
	// the last character a cell had while its colour was 0; the test bench
	// fills old_chr.
	reg [7:0] old_chr[0:1023];
	reg [7:0] below_shl;
	wire [7:0] here = shells.mem[sy[7:0]], below = shells.mem[sy[7:0] + 8'd1];
	function hit(input [7:0] s, input [8:0] line);
		hit = (s != 8'hFF) && (line >= 9'd8) && (line < 9'd256) && (({1'b0, sx} + 9'd8 == {1'b0, s}) || ({1'b0, sx} + 9'd9 == {1'b0, s}));
	endfunction
	assign shell = mame_rules ? (hit(here, sy) || hit(below, sy + 9'd1)) : shell_1;
	wire [10:0] oa = {old_chr[v_cell], sy[2:0]};
	assign coll_dot = mame_rules ? (gfx[0].rom.mem[oa][bitn] | gfx[1].rom.mem[oa][bitn] | gfx[2].rom.mem[oa][bitn]) : (dot != 0);
end endgenerate

// ---------------------------------------------------------------- picture

wire       any  = |drawn;
wire [2:0] ocol = ({3{drawn[0]}} & pcol[0]) | ({3{drawn[1]}} & pcol[1]) | ({3{drawn[2]}} & pcol[2]);

// Effects: 3 bits red, 3 bits green, 2 bits blue, times 0, 1, 2 or 3 fifths
wire [7:0] eff = v_eff;
wire [2:0] e_r = {eff[5], eff[6], eff[7]};
wire [2:0] e_g = {eff[2], eff[3], eff[4]};
wire [1:0] e_b = {eff[0], eff[1]};
wire [1:0] level = ~effect[5:4];
function [7:0] fifth(input [7:0] c, input [1:0] l);     // rounded down
	reg [17:0] t;
	begin t = {10'd0, c} * ((l == 2'd0) ? 18'd0 : (l == 2'd1) ? 18'd205 : (l == 2'd2) ? 18'd410 : 18'd615); fifth = t[17:10]; end
endfunction
reg [23:0] eff_rgb;
always @(posedge clk) eff_rgb <= {fifth({e_r, e_r, e_r[2:1]}, level), fifth({e_g, e_g, e_g[2:1]}, level), fifth({4{e_b}}, level)};

function [23:0] rgb8(input [2:0] c); rgb8 = {{8{c[0]}}, {8{c[1]}}, {8{c[2]}}}; endfunction

reg  [23:0] rgb_i;
wire open = (MAME != 0 && mame_rules) ? (dot == 0) : pal[3];                                      // nothing but effects and shells here
always @(posedge clk) if (tick) begin
	if (hb | vb)                            rgb_i <= 24'd0;
	else if (any)                           rgb_i <= rgb8(ocol);
	else if (shell & (open | (MAME != 0 && mame_rules))) rgb_i <= 24'hFFFFFF;
	else if (!open)                         rgb_i <= rgb8(pal[2:0]);
	else                                    rgb_i <= eff_rgb;
end

// Collisions stay until the program reads the data port.
wire [3:0] coll_now = {drawn[2] & shell, drawn[0] & shell, drawn[2] & coll_dot, drawn[0] & coll_dot};
always @(posedge clk) begin
	if (rst || (cpu_rd && !cpu_mem && !cpu_ext && cpu_dc)) coll <= in_picture ? coll_now : 4'd0;
	else if (in_picture && !paused) coll <= coll | coll_now;
end

// ---------------------------------------------------------------- blanking and sync

wire [11:0] hs_at = HS_START - {{5{h_adj[3]}}, h_adj, 3'd0};
wire  [8:0] vs_at = (fast ? 9'd268 : 9'd282) - {{5{v_adj[3]}}, v_adj};
reg   [8:0] hs_cnt;
reg   [1:0] vs_cnt;
reg         hs, vs;
always @(posedge clk) if (run_raster) begin
	if (hc == hs_at) begin
		hs <= 1; hs_cnt <= HS_LEN[8:0] - 1'd1;
		if (v == vs_at) begin vs <= 1; vs_cnt <= 2'd3; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vs <= 0;
	end
	else if (hs_cnt != 0) hs_cnt <= hs_cnt - 1'd1;
	else hs <= 0;
end
reg hblank_i, vblank_i, hsync_i, vsync_i;
always @(posedge clk) if (tick) begin
	hblank_i <= hb;
	vblank_i <= vb;
	hsync_i  <= hs;
	vsync_i  <= vs;
end

shorter shorter
(
	.clk(clk), .enable(short_line),
	.ce_in(tick), .rgb_in(rgb_i), .hblank_in(hblank_i), .vblank_in(vblank_i), .hsync_in(hsync_i), .vsync_in(vsync_i),
	.ce_out(ce_pix), .rgb_out(rgb), .hblank_out(hblank), .vblank_out(vblank), .hsync_out(hsync), .vsync_out(vsync)
);

// ---------------------------------------------------------------- sound: only the first object chip's tone is connected

generate if (SOUND != 0) begin : with_sound
	sound sound
	(
		.clk(clk), .reset(rst), .pause(paused),
		.rom_wr(rom_wr && rom_addr[15:11] == 5'b10000), .rom_addr(rom_addr[10:0]), .rom_data(rom_data),
		.cmd(snd[4:0]), .sw(snd_sw), .tone(tone[0]), .audio(audio)
	);
end
else assign audio = 0;
endgenerate

endmodule
