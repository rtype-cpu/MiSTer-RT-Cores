//============================================================================
//  Ten Spot (Thomas Automatics, 1982)
//
//  A Galaxian type game board with ten sets of ROMs, and a menu board with its own Z80
//  that picks the set, takes the coins and passes them and the start buttons on.
//
//  ROM image: 00000 ten programs (4000 each), 28000 ten sets of pictures (2000 each),
//  3C000 ten colour PROMs (20 each), 3C200 bank PROM (100), 3C800 menu program (800).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The processor waits for the picture memory during the picture, from the Galaxian schematics;
// MAME does not model this.
//
// The noise is sampled on every fourth line, from the Galaxian schematics; this differs from
// MAME, which samples every second one.
module tenspot_board
(
	input             clk,         // 36.864 MHz
	input             reset,
	input             pause,
	input             waits,       // 1: the processor waits for the picture memory as on the drawing
	input             turn,        // added: upside down
	input             names,       // added: game number and name on the screen after a change

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	input      [59:0] dsw,         // 6 switches for each game: IN1 bits 7 and 6, IN2 bits 3 to 0
	input       [7:0] in0,         // without the coins
	input       [7:0] in1,         // without the starts and switches
	input       [1:0] coin,        // menu board, 1 pressed
	input       [1:0] start,
	input             next,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	// simulation: one game alone with its three ports from outside, timing details as in MAME
	input             solo,
	input       [3:0] solo_game,
	input      [23:0] solo_in,
	input             cmp,
	input      [16:0] star_at,

	output reg        ce_out,      // toggles for each new value of the outputs below
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output     [15:0] audio,
	output            frame,
	output reg        halt,
	output      [3:0] game,
	output            coin_count
);

////////////////////   CLOCKS   ////////////////////

// / 6 = 6.144 MHz pixels, / 12 = 3.072 MHz for both processors, / 24 = 1.536 MHz tone
reg   [2:0] div = 0;
reg   [1:0] half = 0;
wire        ce_pix = (div == 3'd5);
wire        ce_p   = ce_pix &  half[0] & ~halt;
wire        ce_n   = ce_pix & ~half[0] & ~halt;
wire        ce_tone = ce_pix & (half == 2'd3);
always @(posedge clk) begin
	div <= ce_pix ? 3'd0 : div + 1'd1;
	if (ce_pix) half <= half + 1'd1;
end

wire  [8:0] x, y;
wire        hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(x), .v(y), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// The pause starts and ends just before the end of the picture. It lasts whole pictures and
// the interrupt that follows is not lost.
initial halt = 0;
always @(posedge clk) begin
	if (ce_pix && x == 9'd280 && y == 9'd239) halt <= pause;
	if (reset) halt <= 0;
end
assign frame = ce_pix && x == 9'd383 && y == 9'd239;

// The vertical counter steps at 296, that starts the vertical blanking of the board.
// The T80 looks at its pins some clocks before the end of an instruction; for the comparison
// with MAME (interrupt at the start of line 240) that is made up for.
wire vbl = ce_pix && y == 9'd239 && x == (cmp ? 9'd377 : 9'd295) && !halt;

////////////////////   MENU BOARD   ////////////////////

reg         m_nmi = 0;
wire [15:0] ma;
wire  [7:0] mdo, mrom_q, mram_q, mram2_q;
wire        mm1_n, mmreq_n, miorq_n, mrd_n, mwr_n;
wire        mwr = ~mmreq_n & ~mwr_n;
reg   [7:0] sel = 0, out8 = 0;
reg         playing;

// 4000, 0 = pressed: 2 next game, 3 start 2, 4 start 1, 5 and 6 coins; 7: the game is being played
wire  [7:0] m4000 = {playing, ~coin[1], ~coin[0], ~start[0], ~start[1], ~next, 2'b11};
// C000: what the bank PROM gets for the slot, 3 = empty. All ten slots are used.
wire  [1:0] slot = (sel[3:0] == 4'd1) ? 2'd0 : (sel[3:0] == 4'd5) ? 2'd2 : (sel[3:0] > 4'd9) ? 2'd3 : 2'd1;

reg   [7:0] mdi;
always @* case (ma[15:13])
	3'd0:    mdi = mrom_q;
	3'd1:    mdi = mram_q;
	3'd2:    mdi = m4000;
	3'd5:    mdi = mram2_q;
	3'd6:    mdi = {6'h3F, slot};
	default: mdi = 8'hFF;
endcase

T80pa menucpu
(
	.RESET_n(~reset & ~solo), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(~m_nmi), .BUSRQ_n(1'b1),
	.M1_n(mm1_n), .MREQ_n(mmreq_n), .IORQ_n(miorq_n), .RD_n(mrd_n), .WR_n(mwr_n),
	.A(ma), .DI(mdi), .DO(mdo)
);
rom #(11) mrom  (.clk(clk), .we(rom_wr && rom_addr[17:11] == 7'h79), .waddr(rom_addr[10:0]), .din(rom_data), .addr(ma[10:0]), .dout(mrom_q));
rom #(10) mram  (.clk(clk), .we(mwr && ma[15:13] == 3'd1), .waddr(ma[9:0]), .din(mdo), .addr(ma[9:0]), .dout(mram_q));
rom #(6)  mram2 (.clk(clk), .we(mwr && ma[15:13] == 3'd5), .waddr(ma[5:0]), .din(mdo), .addr(ma[5:0]), .dout(mram2_q));

always @(posedge clk) begin
	if (vbl) m_nmi <= 1;
	if (mwr) case (ma[15:13])
		3'd3: sel  <= mdo;     // 0-3 game, 4 coin for the game, 6 resets the game board, 7 not used, see README
		3'd4: out8 <= mdo;     // 0 start 1, 1 start 2, 6 coin counter
		3'd7: m_nmi <= 0;
		default: ;
	endcase
	if (reset) begin m_nmi <= 0; sel <= 0; out8 <= 0; end
end
assign coin_count = out8[6];

assign game = solo ? solo_game : sel[3:0];
wire        g_reset = reset | (~solo & sel[6]);

////////////////////   GAME BOARD   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
wire        mem_wr = ~mreq_n & ~wr_n;
wire        mem_rd = ~mreq_n & ~rd_n;
reg         nmi_en = 0, nmi = 0, stars_on = 0, flip_x = 0, flip_y = 0;
reg   [2:0] bank = 0;
reg   [3:0] lfo = 0;
reg   [7:0] ctl = 0, pitch = 8'hFF;
reg   [2:0] dog = 0;                // counts pictures, resets the processor at 8

wire  [7:0] prg_q, ram_q, vram_q, obj_q;
wire [13:0] ia = a[13:0];
wire        lo = (a[15:14] == 2'd1);
wire        cs_ram  = lo && a[13:11] == 3'd0;
wire        cs_vram = lo && a[13:11] == 3'd2;
wire        cs_obj  = lo && a[13:11] == 3'd3;

wire  [5:0] sw = dsw[game * 6 +: 6];
wire  [7:0] p0 = solo ? solo_in[7:0]   : in0 | {7'd0, sel[4]};
wire  [7:0] p1 = solo ? solo_in[15:8]  : {sw[5:4], in1[5:2], out8[1:0]};
wire  [7:0] p2 = solo ? solo_in[23:16] : {4'd0, sw[3:0]};

reg   [7:0] din;
always @* begin
	din = 8'hFF;
	if (a[15:14] == 2'd0) din = prg_q;
	else if (lo) case (a[13:11])
		3'd0: din = ram_q;
		3'd2: din = vram_q;
		3'd3: din = obj_q;
		3'd4: din = p0;
		3'd5: din = p1;
		3'd6: din = p2;
		default: ;
	endcase
end

// The picture memory belongs to the video circuit outside the blankings: the processor waits
wire        busy   = waits && !vb_board && !(x >= 9'd248 && x < 9'd370);
wire        vb_board = (y >= 9'd240) || (y < 9'd16);
wire        wait_n = ~(cs_vram & ~mreq_n & busy);

T80pa cpu
(
	.RESET_n(~g_reset & ~dog_bite), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n),
	.WAIT_n(wait_n), .INT_n(1'b1), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.A(a), .DI(din), .DO(dout)
);

prgrom prg (.clk(clk), .we(rom_wr && rom_addr < 18'h28000), .waddr(rom_addr), .din(rom_data), .addr({game, ia}), .dout(prg_q));
rom #(10) ram (.clk(clk), .we(mem_wr & cs_ram), .waddr(a[9:0]), .din(dout), .addr(a[9:0]), .dout(ram_q));

reg         dog_bite = 0;
reg         missed = 0;
reg         halted_d = 0;
always @(posedge clk) begin
	if (vbl) begin
		if (nmi_en) nmi <= 1;
		missed <= ~nmi_en;
		dog <= dog + 1'd1;
		if (dog == 3'd7) dog_bite <= 1;
	end
	if (mem_rd && lo && a[13:11] == 3'd7) dog <= 0;
	if (mem_wr && lo) case (a[13:11])
		3'd4: case (a[2:0])
			3'd0: bank[0] <= dout[0];
			3'd1: bank[1] <= dout[0];
			3'd2: bank[2] <= dout[0];
			3'd4: lfo[0]  <= dout[0];
			3'd5: lfo[1]  <= dout[0];
			3'd6: lfo[2]  <= dout[0];
			3'd7: lfo[3]  <= dout[0];
			default: ;           // 3: coin counter of the game, the menu board has its own
		endcase
		3'd5: ctl[a[2:0]] <= dout[0];
		3'd6: case (a[2:0])
			3'd1: nmi_en   <= dout[0];
			3'd4: stars_on <= dout[0];
			3'd6: flip_x   <= dout[0];
			3'd7: flip_y   <= dout[0];
			default: ;
		endcase
		3'd7: pitch <= dout;
		default: ;
	endcase
	// comparison with MAME: the interrupt is a little early, so a program that turns it on in that time still gets it
	if (cmp && missed && nmi_en) begin missed <= 0; nmi <= 1; end
	if (ce_pix && x == 9'd383) missed <= 0;
	if (~nmi_en) nmi <= 0;
	if (dog_bite && ce_pix && x == 9'd370) dog_bite <= 0;
	if (g_reset | dog_bite) begin
		nmi <= 0; nmi_en <= 0; stars_on <= 0; flip_x <= 0; flip_y <= 0; bank <= 0; lfo <= 0; ctl <= 0; dog <= 0;
	end
	if (g_reset) begin dog_bite <= 0; pitch <= 8'hFF; end
end

// What tells the menu board that a game is being played is not known. All ten games are silent
// while they wait for coins, so the sound latches do it here: seen at least once in 4 seconds
// is enough for the menu program.
always @(posedge clk) begin
	if (vbl) playing <= 0;
	if (ctl[3] | ctl[5] | (ctl[2:0] != 0) | (pitch != 8'hFF && nc_on)) playing <= 1;
	if (g_reset) playing <= 0;
end
wire nc_on = 1'b1;

////////////////////   PICTURE   ////////////////////

wire [23:0] pic;
video video
(
	.clk(clk), .reset(g_reset | dog_bite), .div(div), .x(x), .y(y), .halt(halt), .turn(turn),
	.flip_x(flip_x), .flip_y(flip_y), .stars_on(stars_on), .cmp(cmp), .star_at(star_at), .game(game), .bank(bank),
	.a(a[9:0]), .din(dout), .vram_we(mem_wr & cs_vram), .obj_we(mem_wr & cs_obj), .vram_q(vram_q), .obj_q(obj_q),
	.rom_wr(rom_wr && rom_addr >= 18'h28000), .rom_addr(rom_addr - 18'h28000), .rom_data(rom_data),
	.rgb(pic)
);

names names_i
(
	.clk(clk), .div(div), .x(x[7:0] ^ {8{turn}}), .y(y[7:0] ^ {8{turn}}), .game(game), .again(g_reset), .frame(frame),
	.on(names & ~solo), .pic(pic), .rgb(rgb)
);

// The colours come one pixel and one third late
reg hb_q, vb_q, hs_q, vs_q;
always @(posedge clk) begin
	if (ce_pix) {hb_q, vb_q, hs_q, vs_q} <= {hb, vb, hs, vs};
	if (div == 3'd1) {hblank, vblank, hsync, vsync} <= {hb_q, vb_q, hs_q, vs_q};
	if (div[0]) ce_out <= ~ce_out;
end
initial ce_out = 0;

////////////////////   SOUND   ////////////////////

// The noise is the bit that goes into the star generator, taken on every fourth line.
// It runs here all the time, also when the program turns the stars off.
reg  [16:0] nr = 0;
reg         noise = 0;
wire        nbit = nr[12] ^ ~nr[0];
always @(posedge clk) if (~halt) begin
	if (!x[8] && !y[8] && (div == 3'd0 || div == 3'd3)) nr <= {nbit, nr[16:1]};
	if (ce_pix && x == 9'd295 && (cmp ? ~y[0] : y[1:0] == 2'd1)) noise <= nbit;
end

`ifdef NOSOUND
assign audio = 16'd0;   // faster simulation of the pictures
`else
sound sound
(
	.clk(clk), .reset(reset), .halt(halt), .ce_tone(ce_tone), .noise(noise),
	.pitch(pitch), .lfo(lfo), .ctl(ctl), .audio(audio)
);
`endif

endmodule

// 163840 bytes, one write and one registered read port
module prgrom
(
	input             clk,
	input             we,
	input      [17:0] waddr,
	input       [7:0] din,
	input      [17:0] addr,
	output reg  [7:0] dout
);
reg [7:0] mem[0:163839];
always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[addr];
end
endmodule
