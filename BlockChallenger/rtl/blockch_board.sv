//============================================================================
//  Sun Electronics / Gifu Tokki 8080 board (1978): G.T. Block Challenger, and
//  the copy TV Game 8080
//
//  8080A at 18 MHz / 9, 4 KB program, 256 bytes work RAM, 8192 x 1 picture
//  RAM (one bit is 4 x 4 dots), a ball and one or two paddles made in
//  hardware, two 8255.
//
//  No schematic is known. Memory map and ports are from MAME's blockch.cpp;
//  the second player's upside-down picture, the replay scores, the ball speeds
//  and the coin lockout were worked out from the program (see README.md).
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module blockch_board
(
	input             clk,          // 36 MHz
	input             reset,
	input             pause,

	// controls, active low as on the board
	input             serve_n, start1_n, start2_n, coin_n,
	input       [7:0] pot1,         // first line of the paddle, 0 to 240
	input       [7:0] pot2,         // the same for the player on the other side of the table
	input       [7:0] sw_a,         // port 10
	input       [3:0] sw_b,         // port 11, bits 7-4
	input             sw_upright,   // port 16, bit 7
	input             sw_paddle1,   // port 1C, bit 0
	input             sw_speed2,    // port 1C, bit 7
	input             lockout_en,
	input       [1:0] int2_sel,     // place of the second interrupt: line 64, 32, 96, 128

	// outputs
	output      [2:0] snd,          // number of a sound, a short pulse
	output            lockout,      // coin lockout (guess)
	output            counter,      // counter for replays
	output      [1:0] lamp,         // start lamps

	// picture
	input             flip,         // not on the board
	input       [3:0] h_adj,        // not on the board: -8..7 steps of 2 dots to the right
	input       [2:0] v_adj,        // not on the board: -4..3 lines down
	output reg        ce_pix,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg        dot,
	output            frame,

	input             dl_wr,
	input      [11:0] dl_addr,
	input       [7:0] dl_data

`ifdef SIM
	, input           ext_en       // MAME's timing and MAME's port reads
	, input           ext_irq
	, input     [7:0] ext_in
	, input           mame_x       // ball 2 dots lower, as MAME
	, output   [15:0] dbg_a
	, output    [7:0] dbg_st
	, output          dbg_rd
	, output          dbg_wr
	, output    [7:0] dbg_do
	, output    [7:0] dbg_di
	, output          dbg_irq
	, output          dbg_halt
	, output    [8:0] dbg_v
	, output    [8:0] dbg_ballx
	, output    [7:0] dbg_bally
	, output    [3:0] dbg_ctl
	, output    [7:0] dbg_out
`endif
);

//////////////////////////// CPU clock: 36 MHz / 18 = 2 MHz

`ifdef SIM_FAST                         // simulation only: 2 clocks a CPU clock
localparam CLAST = 5'd1,  F2 = 5'd0;
`elsif SIM_MID                          // simulation only: 18 MHz, everything in the right proportion
localparam CLAST = 5'd8,  F2 = 5'd3;
`else
localparam CLAST = 5'd17, F2 = 5'd7;
`endif
// The program swaps its two halves at every interrupt, so none may get lost: a pause begins and ends exactly at the first
// interrupt of a picture, and the game does not notice it.
wire      int1_now, int2_now, int1_go;
reg       halt = 0;
always @(posedge clk) begin
	if(int1_now) halt <= pause;
	if(reset)    halt <= 0;
end

reg [4:0] cph = 0;
reg       f1, f2;
always @(posedge clk) begin
	if(~halt) cph <= (cph == CLAST) ? 5'd0 : cph + 1'd1;
	f1 <= ~halt & (cph == CLAST);
	f2 <= ~halt & (cph == F2);
end

//////////////////////////// CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        sync, wr_n;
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
wire st_inta = st[0];
wire st_out  = st[4];
wire st_inp  = st[6];
wire st_mem  = ~st_out & ~st_inp & ~st_inta;

// the read strobe of the 8080, from phase 2 of T2 to phase 2 of T3; status bit 1 is 0 when writing
reg dbin = 0;
always @(posedge clk) if(f2) dbin <= sync & st[1];

reg dbin_d, wr_d;
always @(posedge clk) begin
	dbin_d <= dbin;
	wr_d   <= wr_n;
end
wire rd_end = dbin_d & ~dbin;
wire wr_stb = wr_d & ~wr_n;

//////////////////////////// interrupts: RST 7 twice a picture

// The program draws the bricks after the first one (port 16 bit 6 = 1) and plays the game after the second (bit 6 = 0).
wire irq_set;
always @(posedge clk) begin
	if(rd_end & st_inta) irq <= 0;
	if(irq_set)          irq <= 1;
	if(reset)            irq <= 0;
end

//////////////////////////// memory

wire rom_cs = a[15:13] == 3'b000;            // 0000-0FFF and again at 1000, where the program runs
wire ram_cs = a[15:8]  == 8'h20;             // 2000-20FF
wire vr_cs  = a[15:13] == 3'b100;            // 8000-9FFF, write only

reg [7:0] rom[4096];
reg [7:0] rom_q;
always @(posedge clk) begin
	if(dl_wr) rom[dl_addr] <= dl_data;
	rom_q <= rom[a[11:0]];
end

reg [7:0] ram[256] /*verilator public_flat_rw @(posedge clk)*/;
reg [7:0] ram_q;
`ifdef SIM
initial for(int i=0; i<256; i++) ram[i] = 0;
`endif
always @(posedge clk) begin
	if(wr_stb & st_mem & ram_cs) ram[a[7:0]] <= cpu_do;
	ram_q <= ram[a[7:0]];
end

reg vram[8192] /*verilator public_flat_rd*/ /* synthesis ramstyle = "no_rw_check" */;
reg cell_q;
wire [12:0] vid_a;
`ifdef SIM
initial for(int i=0; i<8192; i++) vram[i] = 0;
`endif
always @(posedge clk) if(wr_stb & st_mem & vr_cs) vram[a[12:0]] <= cpu_do[0];
always @(posedge clk) cell_q <= vram[vid_a];

//////////////////////////// ports

// 8255 at 10-13: A and B switches and buttons, C outputs.  8255 at 14-17: A and B ball, C bits 3-0 out, 7-4 in.
reg [7:0] p0c = 0, p1a = 0, p1b = 0;
reg [3:0] p1c = 0;
always @(posedge clk) begin
	if(wr_stb & st_out) case(a[7:0])
		8'h12: p0c <= cpu_do;
		8'h13: if(cpu_do[7]) p0c <= 0; else p0c[cpu_do[3:1]] <= cpu_do[0];
		8'h14: p1a <= cpu_do;
		8'h15: p1b <= cpu_do;
		8'h16: p1c <= cpu_do[3:0];
		8'h17: if(cpu_do[7]) begin p1a <= 0; p1b <= 0; p1c <= 0; end
		       else if(~cpu_do[3]) p1c[cpu_do[2:1]] <= cpu_do[0];
		default: ;
	endcase
	if(reset) begin p0c <= 0; p1a <= 0; p1b <= 0; p1c <= 0; end
end

assign snd     = p0c[2:0];
assign lockout = p0c[3];
assign counter = p0c[4];
assign lamp    = p0c[6:5];

// With the lockout coil on, a new coin falls through. One already in the switch still counts.
// The program looks at the switch about once a picture. So a press lasts at least until the third first interrupt after it, however
// short it was; that count stands still in a pause, and a coin put in or let go during a pause counts, too.
reg       coin_l = 1, coin_d = 1;
reg [1:0] coin_c = 0;
always @(posedge clk) begin
	coin_d <= coin_n;
	if(int1_go && coin_c != 0)                          coin_c <= coin_c - 1'd1;
	if(coin_n & coin_c == 0)                            coin_l <= 1;
	if(~coin_n & coin_d & ~(lockout & lockout_en))      begin coin_l <= 0; coin_c <= 2'd3; end
	if(reset)                                           begin coin_l <= 1; coin_c <= 0; end
end

wire       cock = p1c[1];                    // the player on the other side: everything upside down
wire [7:0] pot  = cock ? pot2 : pot1;
wire [7:0] pot_rd = cock ? 8'd252 - pot : pot;   // the line counter, which then runs backwards
reg        bit6, bit4;

always @(*) begin
	cpu_di = 8'h00;                          // nothing there: as MAME
	if(st_inta) cpu_di = 8'hFF;
	else if(st_inp) begin
`ifdef SIM
		if(ext_en) cpu_di = ext_in;
		else
`endif
		case(a[7:0])
			8'h10: cpu_di = sw_a;
			8'h11: cpu_di = {sw_b, coin_l, start2_n, start1_n, serve_n};
			8'h12: cpu_di = p0c;
			8'h14: cpu_di = p1a;
			8'h15: cpu_di = p1b;
			8'h16: cpu_di = {sw_upright, bit6, 1'b0, bit4, p1c};
			8'h18: cpu_di = pot_rd;
			8'h1C: cpu_di = {sw_speed2, 6'h3F, sw_paddle1};
			default: ;
		endcase
	end
	else begin
		if(rom_cs) cpu_di = rom_q;
		if(ram_cs) cpu_di = ram_q;
	end
end

//////////////////////////// picture: 9 MHz dots, 576 a line, 262 lines = 15.625 kHz, 59.64 Hz

`ifdef SIM_MID
localparam PLAST = 2'd1;
`else
localparam PLAST = 2'd3;
`endif
reg [1:0] pdiv = 0;
reg [9:0] h = 0;
reg [8:0] v = 0;
reg       flip_l = 0;
reg [9:0] hs_on = 10'd436;
reg [8:0] vs_on = 9'd251;
always @(posedge clk) begin
	pdiv   <= (pdiv == PLAST) ? 2'd0 : pdiv + 1'd1;
	ce_pix <= pdiv == PLAST;
	if(pdiv == PLAST) begin
		h <= h + 1'd1;
		if(h == 575) begin
			h <= 0;
			v <= (v == 261) ? 9'd0 : v + 1'd1;
			if(v == 261) begin                // menu settings change between pictures only
				flip_l <= flip;
				hs_on  <= 10'd436 - {{5{h_adj[3]}}, h_adj, 1'b0};
				vs_on  <= 9'd251 - {{6{v_adj[2]}}, v_adj};
			end
		end
	end
end

wire line_end = pdiv == PLAST && h == 575;
reg [8:0] int2;
always @(*) case(int2_sel)
	0: int2 = 9'd63;
	1: int2 = 9'd31;
	2: int2 = 9'd95;
	3: int2 = 9'd127;
endcase
assign int1_now = line_end && v == 247;
assign int2_now = line_end && v == int2;
assign int1_go  = int1_now & ~pause;
wire   int2_go  = int2_now & ~halt;
always @(posedge clk) begin
	if(int1_go) bit6 <= 1;
	if(int2_go) bit6 <= 0;
end
initial bit6 = 0;
// The program looks at bit 4 only once, before its first EI: it waits for a 1. An interrupt is already waiting then, and if bit 6
// were 1 at that moment, the program would take it for the wrong one and crash. So bit 4 must tell that the moment is right.
always @(posedge clk) bit4 <= ~bit6 & (v < 9'd240);
assign frame = int1_go;

`ifdef SIM
reg ext_d = 0;
always @(posedge clk) ext_d <= ext_irq;
assign irq_set = ext_en ? ext_irq & ~ext_d : int1_go | int2_go;
wire [8:0] b_off = mame_x ? 9'h1FF : 9'd1;
assign dbg_a   = a;
assign dbg_st  = st;
assign dbg_rd  = rd_end;
assign dbg_wr  = wr_stb;
assign dbg_do  = cpu_do;
assign dbg_di  = cpu_di;
assign dbg_irq = irq;
assign dbg_halt = halt;
assign dbg_v   = v;
assign dbg_ballx = ~{p1c[0], p1b};
assign dbg_bally = ~p1a;
assign dbg_ctl   = p1c;
assign dbg_out   = p0c;
`else
assign irq_set = int1_go | int2_go;
wire [8:0] b_off = 9'd1;
`endif

// Visible: dots 4 to 371 and lines 4 to 247. Turned round, that window stays in place.
wire [8:0] mx = flip_l ? 9'd375 - h[8:0] : h[8:0];      // the board's own picture
wire [8:0] my = flip_l ? 9'd251 - v      : v;
wire [8:0] lx = cock ? 9'd375 - mx : mx;                // what the program sees
wire [8:0] ly = cock ? 9'd251 - my : my;
assign vid_a = {lx[8:2], ly[7:2]};

// The program adds or takes away one step so that the ball is in the right place both ways round.
wire [8:0] ballx = ~{p1c[0], p1b} + (cock ? 9'h1FF : b_off);
wire [7:0] bally = ~p1a           + (cock ? 8'hFF  : 8'd1);
wire [8:0] bdx   = lx - ballx;
wire [7:0] bdy   = ly[7:0] - bally;
wire       ball  = ~|bdx[8:2] & ~|bdy[7:2];

wire [5:0] plen  = p1c[3] ? 6'd8 : p1c[2] ? 6'd16 : 6'd32;
wire [8:0] pdy   = my - {1'b0, pot};
wire       pline = p0c[7] | (~pdy[8] & pdy[7:0] < plen);
wire       pcol  = lx[8:2] == 7'd11 || (lx[8:2] == 7'd46 & ~sw_paddle1);

always @(posedge clk) if(pdiv == PLAST) begin
	hblank <= h < 4 || h >= 372;
	vblank <= v < 4 || v >= 248;
	if(h == hs_on)           begin hsync <= 1; vsync <= v >= vs_on && v < vs_on + 9'd3; end
	if(h == hs_on + 10'd42)  hsync <= 0;
	dot <= (h >= 4 && h < 372 && v >= 4 && v < 248) & (cell_q | ball | (pline & pcol));
end
initial {hsync, vsync, hblank, vblank} = 4'b0011;

endmodule
