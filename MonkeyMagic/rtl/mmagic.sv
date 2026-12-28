//============================================================================
//  Nintendo Monkey Magic (1979), boards TZF-MP (main) and TZF-SOU (sound)
//
//  8085A at 3.072 MHz, 512 bytes of RAM, 32 x 16 characters of 8 x 12 dots in
//  one of 8 colours and one white ball of 4 x 4 dots, all from one 6.144 MHz
//  crystal. Successor of Nintendo's Block Fever board.
//
//  No schematic is known. Memory map and ports are those of MAME's mmagic.cpp,
//  checked against the program. Picture timing: 384 dots a line, 264 lines (22
//  character rows of 12) = 16.000 kHz, 60.6 Hz; measured on the board: 15.998
//  kHz, 60.599 Hz.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module mmagic
(
	input             clk,          // 49.152 MHz
	input             reset,
	input             pause,

	// controls, active low as on the board
	input       [1:0] serve_n,      // player 2, player 1
	input       [7:0] adc1,
	input       [7:0] adc2,
	input             coin_n,
	input       [1:0] start_n,      // 2 players, 1 player
	input       [7:0] dsw,

	// picture
	input             flip,         // not on the board: turn everything round
	input             p2_upright,   // not on the board: do not turn the picture for player 2
	input             slow_line,    // not on the board: 392 dots a line, 15.67 kHz
	output reg        ce_pix,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg [23:0] rgb,
	output reg        frame,        // one clock at the start of vertical blanking

	output     [15:0] audio,        // signed
	output      [7:0] snd_cmd,      // sound port as written

	input             dl_wr,
	input      [12:0] dl_addr,
	input       [7:0] dl_data

`ifdef SIM
	, output   [15:0] dbg_a
	, output          dbg_rd
	, output          dbg_wr
	, output          dbg_io
	, output          dbg_m1
	, output    [7:0] dbg_do
	, output    [7:0] dbg_di
	, output          dbg_ce
	, output   [31:0] dbg_ports
	, output          dbg_vbl
`endif
);

//////////////////////////// clocks: dots = clk / 8, processor = clk / 16

reg [3:0] div;
always @(posedge clk) div <= div + 1'd1;
`ifdef SIM_FAST                    // simulation only: 4 clocks a dot
wire pix    = div[1:0] == 3;
wire cpu_ce = div[2:0] == 7 & ~pause;
`else
wire pix    = div[2:0] == 7;
wire cpu_ce = div == 15 & ~pause;
`endif

//////////////////////////// processor

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        rd, wr, io, m1;

i8085 cpu
(
	.clk(clk), .ce(cpu_ce), .reset(reset),
	.a(a), .dout(cpu_do), .din(cpu_di), .rd(rd), .wr(wr), .io(io), .m1(m1)
);

//////////////////////////// memory

wire mem     = ~io;
wire rom_cs  = mem & a[15:13] == 3'b000 & a[12:10] < 3'd5;      // the sixth socket is empty
wire ram_cs  = mem & a[15:9]  == 7'b0010_000;
wire vram_cs = mem & a[15:9]  == 7'b0011_000;
wire port_cs = mem & a[15:3]  == 13'b1000_0000_0000_0;          // 8002, 8003, 8004
wire io_cs   = io  & a[7:3]   == 5'b1000_0;                     // 80, 81, 85-87

// download: 0000-13FF program, 1400-19FF characters, 1A00-1BFF colours
wire dl_rom  = dl_wr & dl_addr < 13'h1400;
wire dl_tile = dl_wr & dl_addr >= 13'h1400 & dl_addr < 13'h1A00;
wire dl_col  = dl_wr & dl_addr >= 13'h1A00 & dl_addr < 13'h1C00;

reg [7:0] rom[5120];
reg [7:0] rom_q;
always @(posedge clk) begin
	if(dl_rom) rom[dl_addr] <= dl_data;
	rom_q <= rom[a[12:0]];
end

reg [7:0] ram[512] /*verilator public_flat_rw*/;
reg [7:0] ram_q;
initial for(int i=0; i<512; i++) ram[i] = 0;
always @(posedge clk) begin
	if(wr & ram_cs) ram[a[8:0]] <= cpu_do;
	ram_q <= ram[a[8:0]];
end

reg [7:0] vram[512] /*verilator public_flat_rd*/ /* synthesis ramstyle = "no_rw_check" */;
reg [7:0] vram_q, code;
wire [8:0] vid_a;
initial for(int i=0; i<512; i++) vram[i] = 0;
always @(posedge clk) begin
	if(wr & vram_cs) vram[a[8:0]] <= cpu_do;
	vram_q <= vram[a[8:0]];
end
always @(posedge clk) code <= vram[vid_a];

//////////////////////////// ports

reg       p1;                      // set while player 1 is at the controls: his controls, picture turned
reg       colsel;                  // colour PROM half
reg [7:0] snd;
reg [7:0] ball_x, ball_y;
always @(posedge clk) begin
	if(wr & port_cs & a[2:0] == 2) ball_x <= cpu_do;
	if(wr & port_cs & a[2:0] == 3) ball_y <= cpu_do;
	if(wr & io_cs   & a[2:0] == 0) {colsel, p1} <= {cpu_do[6], cpu_do[3]};
	if(wr & io_cs   & a[2:0] == 1) snd <= cpu_do;
	if(reset) begin
		{colsel, p1} <= 0;
		snd    <= '1;
		ball_x <= '1;
		ball_y <= '1;
	end
end
assign snd_cmd = snd;

// Coin switch (not on the board): each press is kept until the program has read it pressed and then let go, so a press
// that is short, comes while the program does not look, or comes during a pause still counts once. The program looks in
// three places: 0422 and 0428 (title), 0D58 (play). A press the program sees at once reaches it unchanged.
reg       coin_look;               // the instruction running now is one of them
reg       coin_old, coin_b, coin_seen, coin_gap;
reg [3:0] coin_q;                  // presses not yet shown to the program
wire      coin_press = ~coin_n & coin_old;
wire      coin_take  = ~|{~coin_b, coin_gap} & |coin_q;
wire      coin_poll  = rd & io & coin_look;
always @(posedge clk) begin
	coin_old <= coin_n;
	if(rd & m1) coin_look <= a == 16'h0422 | a == 16'h0428 | a == 16'h0D58;
	if(coin_press & ~coin_take & ~&coin_q) coin_q <= coin_q + 1'd1;
	if(coin_take & ~coin_press)            coin_q <= coin_q - 1'd1;
	if(coin_take) {coin_b, coin_seen} <= 0;
	if(~coin_b) begin
		if(coin_poll) coin_seen <= 1;
		if(coin_seen & (coin_n | |coin_q)) {coin_b, coin_gap} <= 2'b11;
	end
	if(coin_b & coin_gap & coin_poll) coin_gap <= 0;
	if(reset) begin
		{coin_old, coin_b} <= 2'b11;
		{coin_seen, coin_gap, coin_look} <= 0;
		coin_q <= 0;
	end
end

wire vbl;

always @(*) begin
	cpu_di = 8'hFF;
	if(rom_cs)  cpu_di = rom_q;
	if(ram_cs)  cpu_di = ram_q;
	if(vram_cs) cpu_di = vram_q;
	if(port_cs & a[2:0] == 4) cpu_di = {7'h7F, vbl};
	if(io_cs) case(a[2:0])
		5: cpu_di = p1 ? adc1 : adc2;
		6: cpu_di = {4'hF, coin_b, start_n, p1 ? serve_n[0] : serve_n[1]};
		7: cpu_di = dsw;
		default: ;
	endcase
end

//////////////////////////// sound board

sound sound
(
	.clk(clk), .reset(reset), .pause(pause),
	.pix(pix), .cmd(snd), .audio(audio)
);

//////////////////////////// picture

reg [8:0] h, v;
wire [8:0] hlast = slow_line ? 9'd391 : 9'd383;
always @(posedge clk) begin
	ce_pix <= pix;
	frame  <= 0;
	if(pix) begin
		h <= h + 1'd1;
		if(h >= hlast) begin
			h <= 0;
			v <= v == 263 ? 9'd0 : v + 1'd1;
			frame <= v == 191;
		end
	end
end
assign vbl = v >= 192;

// place on the glass, then in the picture the board makes
wire [7:0] gx = flip ? ~h[7:0] : h[7:0];
wire [7:0] gy = flip ? 8'd191 - v[7:0] : v[7:0];
wire       up = p2_upright & ~p1;
wire [7:0] sx = up ? ~gx : gx;
wire [7:0] sy = up ? 8'd191 - gy : gy;

// the board turns the picture round for player 1
wire [7:0] cx = p1 ? ~sx : sx;
wire [7:0] cy = p1 ? 8'd191 - sy : sy;

reg [3:0] row, line;
always @(posedge clk) begin
	row  <= cy / 8'd12;
	line <= cy % 8'd12;
end
assign vid_a = {row, cx[7:3]};

reg [7:0] tile[1536];
reg [7:0] dots;
always @(posedge clk) begin
	if(dl_tile) tile[dl_addr - 13'h1400] <= dl_data;
	dots <= tile[{code[6:0], line}];
end

reg [7:0] cprom[512];
reg [7:0] colour;
always @(posedge clk) begin
	if(dl_col) cprom[dl_addr[8:0]] <= dl_data;
	colour <= cprom[{1'b0, colsel, code[6:0]}];
end

// the PROMs hold each half of a line backwards; the fourth socket is empty: dark
wire chr = ~(dots[{~cx[2], cx[1:0]}] | (code[6:5] == 3));

// ball: starts at the place the program gives and grows along the scan
wire [7:0] by = {1'b0, ball_y[7:4], 3'b000} + {2'b00, ball_y[7:4], 2'b00} + ball_y[3:0];
reg  signed [9:0] dx, dy;
always @(posedge clk) begin
	dx <= $signed({2'b00, sx}) - $signed({2'b00, p1 ? ~ball_x : ball_x});
	dy <= $signed({2'b00, sy}) - (p1 ? 10'sd191 - $signed({2'b00, by}) : $signed({2'b00, by}));
end
wire ball = dx[9:2] == 0 & dy[9:2] == 0 & ball_x != 8'hFF;

wire [2:0] bgr = ball ? 3'b111 : chr ? ~colour[2:0] : 3'b000;

always @(posedge clk) if(pix) begin
	hblank <= h >= 256;
	vblank <= vbl;
	hsync  <= h >= 288 && h < 317;
	vsync  <= v >= 222 && v < 225;
	rgb    <= (h < 256 && ~vbl) ? {{8{bgr[0]}}, {8{bgr[1]}}, {8{bgr[2]}}} : 24'd0;
end

`ifdef SIM
assign dbg_a  = a;
assign dbg_rd = rd;
assign dbg_wr = wr;
assign dbg_io = io;
assign dbg_m1 = m1;
assign dbg_do = cpu_do;
assign dbg_di = cpu_di;
assign dbg_ce = cpu_ce;
assign dbg_ports = {ball_y, ball_x, snd, 1'b0, colsel, 2'b00, p1, 3'b000};
assign dbg_vbl = vbl;
`endif

endmodule
