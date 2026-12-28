//============================================================================
//  EFG Sanremo 8080 board with the colour daughterboard (1981): Black Hole
//
//  D8080A-1 at 20 MHz / 10, 1 KB picture RAM (8 x 2102) with 32 x 32 tile
//  codes, 1 KB work RAM (2 x 2114), three 2716 for 8 x 8 tiles of 8 colours.
//
//  No schematic of the board is known. Memory map, ports, interrupt and
//  colours are from MAME's efg8080.cpp. The clock divider agrees with a photo
//  of the board, the picture timing is a guess (see README.md).
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module blackhole
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,

	// controls, active low as on the board
	input       [6:0] in0,          // coin 2, fire 1, fire 2, left, right, down, up
	input             coin1_n,      // goes to a flip-flop
	input       [1:0] in1,          // start 1, start 2
	input       [7:0] dsw,

	// picture
	input             flip,         // not on the board
	input       [3:0] h_adj,        // not on the board: -8..7, 2 dots a step
	input       [1:0] shorter,      // not on the board: 0 off, 1 6 %, 2 12 %
	input       [3:0] v_adj,        // not on the board: -8..7 lines down
	output reg        ce_pix,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg  [2:0] rgb,          // red, green, blue

	input             dl_wr,
	input      [14:0] dl_addr,      // 0000-2FFF program, 3000-47FF tiles
	input       [7:0] dl_data

`ifdef SIM
	, input           ext_en       // MAME's timing: interrupt from outside, coin 1 straight to the port
	, input           ext_irq
	, output   [15:0] dbg_a
	, output    [7:0] dbg_st
	, output          dbg_rd
	, output          dbg_wr
	, output    [7:0] dbg_do
	, output          dbg_irq
	, output          dbg_vbl
	, output          dbg_pause
`endif
);

//////////////////////////// CPU clock: 40 MHz / 20 = 2 MHz

`ifdef SIM_FAST                         // simulation only: 4 clocks a CPU clock
localparam CLAST = 5'd3,  F2 = 5'd1;
`else
localparam CLAST = 5'd19, F2 = 5'd8;
`endif
reg [4:0] cph = 0;
reg       f1, f2;
reg       pause_p = 0;                  // a pause lasts whole pictures: the game goes on as if there had been none
always @(posedge clk) begin
	if(~pause_p) cph <= (cph == CLAST) ? 5'd0 : cph + 1'd1;
	f1 <= ~pause_p & (cph == CLAST);
	f2 <= ~pause_p & (cph == F2);
end

//////////////////////////// CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        sync, wr_n;
reg         dbin;
reg         irq;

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
	.irq(irq),
	.inte()
);

// status byte, taken while SYNC is high
reg [7:0] st;
always @(posedge clk) if(f1 & sync) st <= cpu_do;
always @(posedge clk) if(f2) dbin <= sync & st[1];       // from the second phase of T2 to that of T3, when the processor reads
wire st_inta = st[0];
wire st_out  = st[4];
wire st_inp  = st[6];
wire st_mem  = ~st_out & ~st_inp & ~st_inta;

reg dbin_d, wr_d;
always @(posedge clk) begin
	dbin_d <= dbin;
	wr_d   <= wr_n;
end
wire rd_end = dbin_d & ~dbin;
wire wr_stb = wr_d & ~wr_n;

//////////////////////////// interrupt: RST 7 once a picture, at the first line after it

wire irq_set;
always @(posedge clk) begin
	if(rd_end & st_inta) irq <= 0;
	if(irq_set)          irq <= 1;
	if(reset)            irq <= 0;
end

//////////////////////////// memory

wire rom_cs  = ~a[15] & ~&a[13:12];         // 0000-2FFF, again at 4000 where the program runs
wire vram_cs = a[15:10] == 6'b111000;        // E000-E3FF
wire ram_cs  = &a[15:10];                    // FC00-FFFF

wire dl_prog = dl_wr & ~dl_addr[14] & ~&dl_addr[13:12];
reg [7:0] rom[12288];
reg [7:0] rom_q;
always @(posedge clk) begin
	if(dl_prog) rom[dl_addr[13:0]] <= dl_data;
	rom_q <= rom[a[13:0]];
end

reg [7:0] ram[1024] /*verilator public_flat_rw @(posedge clk)*/;
reg [7:0] ram_q;
initial for(int i=0; i<1024; i++) ram[i] = 0;
always @(posedge clk) begin
	if(wr_stb & st_mem & ram_cs) ram[a[9:0]] <= cpu_do;
	ram_q <= ram[a[9:0]];
end

reg [7:0] vram[1024] /*verilator public_flat_rd*/ /* synthesis ramstyle = "no_rw_check" */;
reg [7:0] vram_q, code;
wire [9:0] vid_a;
initial for(int i=0; i<1024; i++) vram[i] = 0;
always @(posedge clk) begin
	if(wr_stb & st_mem & vram_cs) vram[a[9:0]] <= cpu_do;
	vram_q <= vram[a[9:0]];
end
always @(posedge clk) code <= vram[vid_a];

//////////////////////////// ports

// Outputs. Port 1 bit 7 clears the coin flip-flop. All others start sounds, which nobody has described,
// so they end here: port 1 bits 5, 6 and port 2 bits 0-5, 7.
wire out1 = wr_stb & st_out & a[7:0] == 8'h01;

// Coin 1: the program adds a coin every time it sees the input low and then writes FF to port 1, so the board
// must keep one press in a flip-flop until then.
reg coin_ff = 0, coin_d = 1;
always @(posedge clk) begin
	coin_d <= coin1_n;
	if(out1 & cpu_do[7]) coin_ff <= 0;
	if(coin_d & ~coin1_n) coin_ff <= 1;
end

wire [7:0] port1;
always @(*) begin
	cpu_di = 8'h00;                          // nothing there: as MAME
	if(st_inta) cpu_di = 8'hFF;
	else if(st_inp) begin
		if(a[7:0] == 8'h01) cpu_di = port1;
		if(a[7:0] == 8'h02) cpu_di = {6'h3F, in1};
		if(a[7:0] == 8'h04) cpu_di = dsw;
	end
	else begin
		if(rom_cs)  cpu_di = rom_q;
		if(vram_cs) cpu_di = vram_q;
		if(ram_cs)  cpu_di = ram_q;
	end
end

//////////////////////////// picture: 5 MHz dots, 320 a line, 262 lines = 15.625 kHz, 59.64 Hz

reg [2:0] pdiv = 0;
reg [8:0] h = 0, v = 0;
reg       flip_l = 0;
reg [1:0] mode = 0;
reg [8:0] hs_on = 9'd270, vs_on = 9'd236;
always @(posedge clk) begin
	pdiv   <= pdiv + 1'd1;
	if(pdiv == 7) begin
		h <= h + 1'd1;
		if(h == 319) begin
			h <= 0;
			v <= (v == 261) ? 9'd0 : v + 1'd1;
		end
		// Menu settings change once a picture: in a line without picture, after the place of the last dot and before any sync
		if(h == 255 && v == 261) begin
			flip_l <= flip;
			mode   <= (shorter == 3) ? 2'd2 : shorter;
			hs_on  <= 9'd270 - {{4{h_adj[3]}}, h_adj, 1'b0};        // 2 dots a step: 256 to 286
			vs_on  <= 9'd236 - {{5{v_adj[3]}}, v_adj};
		end
	end
end

// The dots have a counter of their own, x. Normally it runs along with h. Shorter Picture (not on the board) sends them in 15/16
// or 7/8 of the time, in the middle of their old place: 8 and 7 clocks in turn, or 7, instead of 8. Line, syncs and game don't change.
reg        shown = 1;
reg  [7:0] x = 0;
reg  [2:0] n = 0;
wire       d_last  = n == 3'd7 - {2'd0, mode[1] | (mode[0] & x[0])};
wire       d_start = pdiv == 7 && h == (mode[1] ? 9'd15 : mode[0] ? 9'd7 : 9'd319);
wire       dot     = shown ? d_last : pdiv == 7;                         // in the blanking 8 clocks again
always @(posedge clk) begin
	ce_pix <= dot;
	if(shown) begin
		n <= n + 1'd1;
		if(d_last) begin
			n <= 0;
			x <= x + 1'd1;
			if(&x) shown <= 0;
		end
	end
	if(d_start) begin shown <= 1; x <= 0; n <= 0; end
end

wire pause_t = pdiv == 7 && h == 0 && v == 223;           // the one place where a pause begins and ends
wire irq_own = pdiv == 7 && h == 319 && v == 223 && ~pause_p;

always @(posedge clk) begin
	if(pause_t) pause_p <= pause;
	if(reset) pause_p <= 0;
end

// Coin 2 has no flip-flop. A press that begins or ends in a pause is kept for 2 pictures after it, else it would be lost.
reg       c2_d = 1, c2_low = 0, c2_edge = 0;
reg [1:0] c2_n = 0;
always @(posedge clk) begin
	c2_d <= in0[6];
	if(pause_t & ~pause_p) begin
		c2_edge <= 0;
		c2_low  <= 0;
		if(c2_n != 0) c2_n <= c2_n - 1'd1;
		if(pause) begin c2_edge <= c2_edge; c2_n <= c2_n; end
	end
	if(c2_d != in0[6])      c2_edge <= 1;
	if(pause_p & ~in0[6])   c2_low  <= 1;
	if(pause_t & pause_p & ~pause) begin
		if(c2_low & c2_edge) c2_n <= 2'd2;
		c2_low  <= 0;
		c2_edge <= 0;
	end
	if(reset) begin c2_n <= 0; c2_low <= 0; c2_edge <= 0; end
end
wire      coin2_n = in0[6] & (c2_n == 0);

`ifdef SIM
reg ext_d = 0;
always @(posedge clk) ext_d <= ext_irq;
assign irq_set = ext_en ? ext_irq & ~ext_d : irq_own;
assign port1   = {ext_en ? coin1_n : ~coin_ff, coin2_n, in0[5:0]};
assign dbg_a   = a;
assign dbg_st  = st;
assign dbg_rd  = rd_end;
assign dbg_wr  = wr_stb;
assign dbg_do  = cpu_do;
assign dbg_irq = irq;
assign dbg_vbl = v >= 224;
assign dbg_pause = pause_p;
`else
assign irq_set = irq_own;
assign port1   = {~coin_ff, coin2_n, in0[5:0]};
`endif

wire [7:0] vx = flip_l ? ~x : x;
wire [7:0] vy = flip_l ? 8'd223 - v[7:0] : v[7:0];
assign vid_a = {vy[7:3], vx[7:3]};

wire [14:0] dl_t = dl_addr - 15'h3000;
wire        dl_tile = dl_wr & (dl_addr >= 15'h3000) & (dl_addr < 15'h4800);
reg [7:0] gr[2048], gg[2048], gb[2048];       // ROM 9 red, 10 green, 11 blue
reg [7:0] qb, qg, qr;
wire [10:0] ta = {code, vy[2:0]};
always @(posedge clk) begin
	if(dl_tile & dl_t[12:11] == 0) gr[dl_t[10:0]] <= dl_data;
	qr <= gr[ta];
end
always @(posedge clk) begin
	if(dl_tile & dl_t[12:11] == 1) gg[dl_t[10:0]] <= dl_data;
	qg <= gg[ta];
end
always @(posedge clk) begin
	if(dl_tile & dl_t[12:11] == 2) gb[dl_t[10:0]] <= dl_data;
	qb <= gb[ta];
end

always @(posedge clk) begin
	if(dot) begin
		hblank <= ~shown;
		vblank <= v >= 224;
		rgb    <= (shown && v < 224) ? {qr[~vx[2:0]], qg[~vx[2:0]], qb[~vx[2:0]]} : 3'd0;
	end
	if(pdiv == 7) begin
		if(h == hs_on)          begin hsync <= 1; vsync <= v >= vs_on && v < vs_on + 9'd3; end
		if(h == hs_on + 9'd24)  hsync <= 0;
	end
end
initial {hsync, vsync, hblank, vblank} = 4'b0011;

endmodule
