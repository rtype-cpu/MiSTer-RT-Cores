//============================================================================
//  Space Stranger / Space Stranger 2 (Yachiyo YD-7000 / YD-7700) and
//  Rotary Fighter (Kasco KIV-101).
//
//  Space Stranger follows the schematics in the Super Space Stranger service
//  manual. No schematic is known for Rotary Fighter: its memory map comes from
//  MAME's driver, the rest from the game program.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

// Space Stranger's processor waits for its turn at the RAM, from the schematics in the service
// manual; MAME does not model this.
//
// Port 44 bit 0 of Space Stranger is a bit of the line counter, from the schematics in the
// service manual; this differs from MAME, which gives the vertical blanking.
//
// The colour strips were measured in two photos of an original machine, with edges at dots 62,
// 92, 121, 147, 177 and 203 (within about 2 dots).
module board
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	output            paused,       // the pause is in force

	input       [1:0] game,         // 0 Space Stranger, 1 Space Stranger 2, 2 Rotary Fighter
	input             coin, service, test, fast_shot,
	input       [1:0] start,        // {2P, 1P}
	input       [1:0] fire, left, right,   // {2P, 1P}
	input       [7:0] dsw,          // Space Stranger: bit 7 = cocktail

	input             flip,         // added: turns the whole picture
	input             overlay,      // coloured foil of the black and white cabinets
	input             foil_mame,    // Rotary Fighter: foil as in MAME, not as in photos of the machine
	input             red_flash,    // Space Stranger 2: red picture while the base explodes

	input       [3:0] h_adj, v_adj, // added: moves the picture. 0 to 4, then -8 to -1; H in steps of 2 dots
	input       [1:0] short_mode,   // added: see shorter.sv

	output            ce_pix,
	output            hblank, vblank,
	output reg        hsync, vsync,
	output     [23:0] rgb,

	output     [15:0] audio,
	output reg        coin_counter,
	output reg        award,

`ifdef SIM
	input             sim,          // the test bench clocks the CPU as MAME does: one clk per T state
	input             sim_ce, sim_int, sim_int2, sim_vbl,
	output            dbg_rd, dbg_wr, dbg_io, dbg_bad,
	output     [15:0] dbg_a,
	output      [7:0] dbg_do,
	output            dbg_ib,       // between two instructions
	output     [31:0] dbg_ports,
`endif

	input             dl_wr,        // 0000 program, 2000 ROM at 6000, 2400 colour PROM
	input      [13:0] dl_addr,
	input       [7:0] dl_data
);

`ifndef SIM
wire sim = 0, sim_ce = 0, sim_int = 0, sim_int2 = 0, sim_vbl = 0;
`endif

wire rot = game[1];
wire col = game == 1;

//////////////////////////// clocks: 5 MHz dot, 18.432 MHz / 9 or 2 MHz processor

wire      hold = sim & sim_ce;        // the test bench draws a picture only with the processor stopped
reg [2:0] pdiv = 0;
reg       ce_dot;
reg       held = 0;                 // paused, see below
always @(posedge clk) if(~hold) begin
	pdiv   <= pdiv + 1'd1;
	ce_dot <= pdiv == 7;
end

reg  [9:0] acc = 0;
reg  [3:0] ph = 0;                  // ninths of a T state
reg  [4:0] div20 = 0;
reg        ce18_r = 0, ce_t = 0;
wire       ce18 = ce18_r & ~held;  // a tick due when the pause starts is kept for its end
always @(posedge clk) if(~held) begin
	ce18_r <= 0;
	ce_t   <= 0;
	if(~sim) begin
		if(acc >= 10'd337) begin acc <= acc - 10'd337; ce18_r <= 1; end   // 288/625
		else acc <= acc + 10'd288;
		if(rot) begin
			div20 <= div20 == 19 ? 5'd0 : div20 + 1'd1;
			ce_t  <= div20 == 19;
		end
		else if(ce18) begin
			ph   <= ph == 8 ? 4'd0 : ph + 1'd1;
			ce_t <= ph == 8;
		end
	end
end
wire ce = sim ? sim_ce : ce_t & ~held;

//////////////////////////// raster: 320 x 262

// h counts dots of the displayed line, v lines from the top visible one
reg [8:0] h = 0, v = 0;
always @(posedge clk) if(ce_dot) begin
	h <= h + 1'd1;
	if(h == 319) begin
		h <= 0;
		v <= v == 261 ? 9'd0 : v + 1'd1;
	end
end

// Pause stops and starts everything but the raster at one place of the picture,
// away from the interrupts, so that whole pictures are left out and the
// program can't tell.
always @(posedge clk) begin
	if(ce_dot && h == 100 && v == 244) held <= pause;
	if(reset) held <= 0;
end

wire [8:0] lines = rot ? 9'd240 : 9'd224;
wire [8:0] v_syn = rot ? 9'd247 : 9'd242;
assign paused = held;
wire       hb = h[8], vb = v >= lines;

// the board's line counter steps 8 dots before the end of the displayed line
reg  [8:0] vc;
always @(posedge clk) if(ce_dot && h == 248) vc <= v == 261 ? 9'd0 : v + 1'd1;
wire       vblk = vc >= lines;
wire [7:0] line = vc[7:0] + 8'd32;                      // Space Stranger: C5-C12 in the picture

//////////////////////////// processor

wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din /*verilator public_flat_rd*/;
wire        rd, wr, io, inta, inte, m1, busy, write, tw, took55;
wire  [2:0] t;
wire        ready;
reg         irq, rst55, rst75;

i808x cpu
(
	.clk(clk), .ce(ce), .reset(reset), .is8080(~rot), .ready(ready), .fast_int(sim),
	.intr(irq), .rst55(rst55), .rst65(1'b0), .rst75(rst75), .inte(inte), .inta(inta),
	.tstate(t), .tw(tw), .busy(busy), .write(write), .took55(took55),
	.a(a), .dout(dout), .din(din), .rd(rd), .wr(wr), .io(io), .m1(m1)
);

//////////////////////////// address decoding

// Space Stranger: ports and memory share the decoder, 4000-5FFF are the ports
wire s_rom  = ~a[14] & ~a[13];
wire s_ram  = ~a[14] &  a[13];
wire s_io   =  a[14] & ~a[13];
wire s_rom2 =  a[14] &  a[13] & a[12:10] == 0 & col;

wire r_rom  = ~io & ~a[15] & a[13:12] == 0 | ~io & ~a[15] & a[13:11] == 3'b010;
wire r_wrk  = ~io & a[15:12] == 7;                      // 1K
wire r_vid  = ~io & a[15] & ~a[13];
wire r_ext  = ~io & a[15:9] == 7'h50;                   // A000-A1FF, as in MAME

reg  [7:0] rom[10240];
reg  [7:0] rom_q;
wire [13:0] rom_a = s_rom2 & ~rot ? {4'b1000, a[9:0]} : {1'b0, a[12:0]};
always @(posedge clk) begin
	if(dl_wr && dl_addr < 10240) rom[dl_addr] <= dl_data;
	rom_q <= rom[rom_a < 10240 ? rom_a : 14'd0];
end

reg  [7:0] prom[1024];
reg  [7:0] prom_q;
reg  [9:0] prom_a;
always @(posedge clk) begin
	if(dl_wr && dl_addr[13:10] == 4'b1001) prom[dl_addr[9:0]] <= dl_data;
	prom_q <= prom[prom_a];
end

reg  [7:0] vram[8192] /*verilator public_flat_rd*/;
reg  [7:0] vram_q, vid_q;
reg [12:0] vid_a;
wire       vram_we = wr & (rot ? r_vid : s_ram);
always @(posedge clk) begin
	if(vram_we) vram[a[12:0]] <= dout;
	vram_q <= vram[a[12:0]];
end
always @(posedge clk) vid_q <= vram[vid_a];

reg  [7:0] wram[2048] /*verilator public_flat_rd*/;
reg  [7:0] wram_q;
wire [10:0] wram_a = {r_ext, a[9:0]};
always @(posedge clk) begin
	if(wr & rot & (r_wrk | r_ext)) wram[wram_a] <= dout;
	wram_q <= wram[wram_a];
end

//////////////////////////// ports

reg  [5:0] o42, o44;                // Space Stranger sound and picture latches
reg  [7:0] pa, pc;                  // Rotary Fighter 8255
reg        p2turn;
reg        coin_ff;

// The schematic names D7 left and D6 right for player 2, but the program moves the other way.
wire [7:0] s_dsw = {right[1], left[1], fire[1], dsw[4:0]};
wire [7:0] s_in  = {right[0], left[0], fire[0], ~dsw[7], test, start[0], start[1], coin | service};
wire       c11   = sim ? sim_vbl : vblk | line[6];
wire [7:0] s_ext = {6'h3F, fast_shot, c11};

// With the upright switch setting player 2 uses player 1's controls.
wire       cab   = sim ? test : ~dsw[1];      // cocktail; MAME has a separate switch for it (test bench: on test)
wire       own2  = p2turn & cab;
wire [1:0] rf = own2 ? fire  : {2{fire[0]  | (fire[1]  & ~cab)}};
wire [1:0] rl = own2 ? left  : {2{left[0]  | (left[1]  & ~cab)}};
wire [1:0] rr = own2 ? right : {2{right[0] | (right[1] & ~cab)}};
wire [7:0] r_in = ~{start[1], start[0], rl[1], rr[1], rl[0], rr[0], rf[1], rf[0]};

always @(*) begin
	din = 8'h00;
	if(~rot) begin
		if(s_rom | s_rom2) din = rom_q;
		if(s_ram)          din = vram_q;
		if(s_io) din = (a[0] ? s_dsw : 8'hFF) & (a[1] ? s_in : 8'hFF) & (a[2] ? s_ext : 8'hFF);
		if(inta) din = 8'hFF;       // the bus floats high: RST 7
	end
	else begin
		if(r_rom) din = rom_q;
		if(r_vid) din = vram_q;
		if(r_wrk | r_ext) din = wram_q;
		if(io) case(a[7:0])
			8'h21: din = {2'b00, coin | (coin_ff & ~sim), 5'd0};
			8'h26: din = dsw;
			8'h28: din = pa;
			8'h29: din = r_in;
			8'h2A: din = pc;
			default: ;
		endcase
	end
end

wire bad = (rd | wr) & ~inta & (~rot ?
	~(io ? s_io & (rd ? a[2:0] == 1 | a[2:0] == 2 | a[2:0] == 4 : 1'b1) : (rd & (s_rom | s_rom2)) | s_ram) :
	~(io ? (rd ? a[7:0] == 8'h21 | a[7:0] == 8'h26 | a[7:0] == 8'h29 : 1'b1) : (rd & r_rom) | r_wrk | r_vid | r_ext));

reg old_int, old_coin;
always @(posedge clk) begin
	if(~held) begin
		old_int  <= sim ? sim_int : vblk | line[7:6] == 2;
		old_coin <= coin | service;
	end
	coin_counter <= rot ? pc[1] : coin;
	award    <= rot & pc[0];

	if(reset) begin
		o42 <= 0; o44 <= 0;
		pa <= 0; pc <= 0; p2turn <= 0; coin_ff <= 0;
		irq <= 0; rst55 <= 0; rst75 <= 0;
	end
	else if(~rot) begin
		if(wr & s_io) begin
			if(a[1]) o42 <= dout[5:0];
			if(a[2]) o44 <= dout[5:0];
		end
		// An interrupt that comes while they are switched off is lost.
		if((sim ? sim_int : vblk | line[7:6] == 2) & ~old_int & ~held) irq <= inte | sim;
		if(inta & t == 2) irq <= 0;
	end
	else begin
		if(wr & io) case(a[7:0])
			8'h28: pa <= dout;
			8'h2A: pc <= dout;
			8'h2B: if(dout[7]) begin pa <= 0; pc <= 0; end
			8'h30: p2turn <= dout[0];
			8'h02: if(dout[1]) coin_ff <= 0;
			default: ;
		endcase
		if(~held) rst75 <= sim ? sim_int : ~vblk & vc[5:0] == 0 & vc < 9'd256;
		// The routine at RST 5.5 does nothing but look for a coin, so the coin
		// switch must be what calls it. MAME calls it at every picture.
		if(coin & ~old_coin & ~held) coin_ff <= 1;
		rst55 <= sim ? sim_int2 | (rst55 & ~took55) : coin_ff;
	end
end

//////////////////////////// Space Stranger: the processor waits for its turn at the RAM

// Of each 8 dots the RAM gives 4 to the processor and 4 to the picture. A RAM
// access waits (READY low) until its slot has passed.
reg       cpt, slot, rdy;
wire      ram_req = s_ram & busy & ~io & ~cpt & (write ? tw | t == 3 : tw | (t == 2 & ph >= 2) );
always @(posedge clk) begin
	if(ce_dot & ~held) begin
		if(h[2:0] == 0) slot <= ram_req;              // count becomes 1
		if(h[2:0] == 2 & slot) cpt <= 1;              // count becomes 3
		if(h[2:0] == 3) slot <= 0;
	end
	if(t == 1 | (t == 2 & ~tw & ph == 0)) cpt <= 0;    // STSTB
	if(ce18 & ph == 2) rdy <= ~(s_ram & ~cpt);        // RDYIN of the 8224
	if(reset) begin cpt <= 0; slot <= 0; rdy <= 1; end
end
assign ready = sim | rot | rdy;

//////////////////////////// picture

wire       turned = rot & own2;
wire [7:0] px = (rot ? h[7:0] : h[7:0]) ^ {8{flip}};
wire [7:0] py = rot ? (flip ? ROT_LAST - v[7:0] : ROT_FIRST + v[7:0]) : (flip ? 8'd255 - v[7:0] : 8'd32 + v[7:0]);
localparam [7:0] ROT_FIRST = 8'd8, ROT_LAST = 8'd247;

wire [7:0] dx = turned ? 8'd247 - px : px;
wire [7:0] dy = turned ? 8'd255 - py : py;

reg  [2:0] bitn;
reg  [7:0] fx, fy;
reg        hb1, vb1, hb2, vb2;
reg [23:0] dots;

// A new position or length is taken over in the middle of the picture and
// behind the line sync, so that no sync pulse is cut.
reg  [3:0] ha = 0, va = 0;
reg  [1:0] mode = 0;
always @(posedge clk) if(ce_dot && h == 319 && v == 99) begin
	ha <= h_adj; va <= v_adj;
	mode <= &short_mode ? 2'd2 : short_mode;
end

// An earlier sync moves the picture later: down or to the right
wire [8:0] hs = ha > 4 ? 9'd292 - {4'd0, ha, 1'b0} : 9'd266 - {4'd0, ha, 1'b0};
wire [8:0] vs = (va > 4 ? v_syn + 9'd13 - va : v_syn - va) + 9'(mode != 0);

// foil: x across, y down the upright picture
wire [7:0] ox = fy - 8'd32, oy = 8'd255 - fx;
// Seven strips lie on the tube of Rotary Fighter: yellow, pink, blue, yellow, blue, pink, yellow.
// The edges are measured in two photos of one machine in play (within about 2 dots), where all
// three yellow strips look green. MAME has them up to 7 dots away and the outer two yellower.
wire [7:0] e1 = foil_mame ? 8'd56  : 8'd62;
wire [7:0] e2 = foil_mame ? 8'd88  : 8'd92;
wire [7:0] e3 = foil_mame ? 8'd120 : 8'd121;
wire [7:0] e4 = foil_mame ? 8'd152 : 8'd147;
wire [7:0] e5 = foil_mame ? 8'd184 : 8'd177;
wire [7:0] e6 = foil_mame ? 8'd208 : 8'd203;
localparam [23:0] R_VIOLET = 24'h997FE5, R_BLUE = 24'h007FFF, R_GREEN = 24'h00FF00, R_YELLOW = 24'h7FFF00;

reg [23:0] foil;
localparam [23:0] F_BLUE = 24'h1DABFA, F_GREEN = 24'h0AEB9F, F_RED = 24'hD43360, F_YEL = 24'hFFFF52, F_ORA = 24'hFFA500;
always @(*) begin
	if(rot) begin
		if(oy < e1 || oy >= e6)      foil = foil_mame ? R_YELLOW : R_GREEN;
		else if(oy < e2 || oy >= e5) foil = R_VIOLET;
		else if(oy < e3 || oy >= e4) foil = R_BLUE;
		else                         foil = R_GREEN;
	end
	else if(dsw[7]) foil = (oy < 64 || oy >= 192) ? F_BLUE : F_YEL;
	else if(oy < 32)  foil = (ox >= 67 && ox < 148) ? F_GREEN : F_BLUE;
	else if(oy < 64)  foil = F_RED;
	else if(oy < 186) foil = F_YEL;
	else if(oy < 215) foil = F_ORA;
	else if(oy < 231) foil = F_YEL;
	else              foil = F_BLUE;
end

wire       dot = vid_q[bitn ^ {3{~rot & o44[5]}}];
wire [2:0] pen = red_flash & o42[2] ? 3'd1 : prom_q[2:0];     // green, blue, red
always @(posedge clk) if(ce_dot) begin
	vid_a  <= {dy, dx[7:3]};
	prom_a <= {~o44[5], dy[7:4], dx[7:3]};
	bitn   <= dx[2:0];
	fx     <= px; fy <= py;
	hb1    <= hb; vb1 <= vb;
	hb2    <= hb1; vb2 <= vb1;
	hsync  <= h >= hs && h < hs + 9'd16;
	if(h == hs) vsync <= v >= vs && v < vs + 9'd4;
	dots   <= hb1 | vb1 | ~dot ? 24'd0 :
	          col ? {{8{pen[0]}}, {8{pen[2]}}, {8{pen[1]}}} :
	          overlay ? foil : 24'hFFFFFF;
end

shorter shorter
(
	.clk(clk), .ce(ce_dot), .mode(mode), .h(h), .v(v), .lines(lines),
	.rgb_in(dots), .hb_in(hb2), .vb_in(vb2),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank)
);

//////////////////////////// sound

sound sound
(
	.clk(clk), .reset(reset), .pause(held | sim), .rot(rot),
	.ufo     (rot ? pa[1:0] == 0 : o42[0]),
	.shot    (rot ? pa[7] : o42[1]),
	.base    (rot ? pa[5] : o42[2]),
	.hit     (rot ? pa[6] : o42[3]),
	.bonus   (rot ? pa[2] : o42[4]),
	.enable  (rot | o42[5]),
	.step    (rot ? {pa[4] & ~pa[3], 2'b00, pa[4] & pa[3]} : o44[3:0]),
	.ufo_hit (rot ? pa[0] : o44[4]),
	.c9n     (~line[4]),
	.audio(audio)
);

`ifdef SIM
assign dbg_rd = rd; assign dbg_wr = wr; assign dbg_io = io; assign dbg_a = a; assign dbg_do = dout; assign dbg_bad = bad; assign dbg_ib = m1 & t == 1;
assign dbg_ports = rot ? {15'd0, p2turn, pc, pa} : {18'd0, o44, 2'd0, o42};
`endif

endmodule
