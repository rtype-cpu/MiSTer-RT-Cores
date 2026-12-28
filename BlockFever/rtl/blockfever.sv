//============================================================================
//  Nintendo Block Fever (1978), board TBF-CPU
//
//  8085A at 3.072 MHz, 512 bytes of RAM, 32 x 16 characters of 8 x 12 dots
//  and one ball of 4 x 4 dots, all from one 6.144 MHz crystal.
//
//  No schematic is known. Memory map and ports are those of MAME's
//  blockfvr.cpp, checked against the program. Picture timing: 384 dots a
//  line, 264 lines (22 character rows of 12) = 16.000 kHz, 60.6 Hz. The three
//  tones measured on the board, 1332, 666 and 333 Hz, are the line rate
//  divided by 12, 24 and 48, which confirms it; they are made that way here.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module blockfever
(
	input             clk,          // 49.152 MHz
	input             reset,
	input             pause,

	// controls, active low as on the board
	input       [1:0] serve_n,      // player 2, player 1
	input       [7:0] adc1,
	input       [7:0] adc2,
	input       [6:4] game_n,       // game select knob: 6 = A, 5 = B, 3 = C
	input             coin_n,
	input       [1:0] start_n,      // 2 players, 1 player
	input       [7:0] dsw,

	// picture
	input             flip,         // not on the board: turn everything round
	input             p2_upright,   // not on the board: do not turn the picture for player 2
	input             overlay,      // colour sheet of the cabinet
	input             slow_line,    // not on the board: 392 dots a line, 15.67 kHz
	output reg        ce_pix,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg [23:0] rgb,
	output reg        frame,        // one clock at the start of vertical blanking

	output     [15:0] audio,        // signed
	output      [2:0] lamp,         // start 2, start 1, replay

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
wire rom_cs  = mem & a[15:12] == 4'h0;
wire ram_cs  = mem & a[15:9]  == 7'b0001_000;
wire vram_cs = mem & a[15:9]  == 7'b0010_000;
wire port_cs = mem & a[15:3]  == 13'b1000_0000_0000_0;

reg [7:0] rom[4096];
reg [7:0] rom_q;
always @(posedge clk) begin
	if(dl_wr & ~dl_addr[12]) rom[dl_addr[11:0]] <= dl_data;
	rom_q <= rom[a[11:0]];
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

reg [3:0] snd;                     // flip, tones
reg [2:0] lmp;
reg [7:0] ball_x, ball_y;
always @(posedge clk) begin
	if(wr & port_cs & ~a[2]) case(a[1:0])
		0: snd    <= cpu_do[3:0];
		1: lmp    <= cpu_do[2:0];
		2: ball_x <= cpu_do;
		3: ball_y <= cpu_do;
	endcase
	if(reset) begin
		snd    <= 0;
		lmp    <= 0;
		ball_x <= '1;
		ball_y <= '1;
	end
end
assign lamp = {lmp[2:1], lmp[0]};

wire p1 = snd[3];                  // set while player 1 is at the controls
wire vbl;

always @(*) begin
	cpu_di = 8'hFF;
	if(rom_cs)  cpu_di = rom_q;
	if(ram_cs)  cpu_di = ram_q;
	if(vram_cs) cpu_di = vram_q;
	if(port_cs) case(a[2:0])
		4: cpu_di = {7'h7F, vbl};
		5: cpu_di = p1 ? adc1 : adc2;
		6: cpu_di = {1'b1, game_n, coin_n, start_n, p1 ? serve_n[0] : serve_n[1]};
		7: cpu_di = dsw;
		default: ;
	endcase
end

//////////////////////////// tones, from the line rate

reg [8:0] ld;
reg [5:0] ln;                      // 48 lines
always @(posedge clk) if(pix) begin
	ld <= ld + 1'd1;
	if(ld == 383) begin
		ld <= 0;
		ln <= ln == 47 ? 6'd0 : ln + 1'd1;
	end
end
wire [5:0] ln24 = ln >= 24 ? ln - 6'd24 : ln;
wire [5:0] ln12 = ln24 >= 12 ? ln24 - 6'd12 : ln24;
wire signed [15:0] t0 = snd[0] ? (ln12 < 6  ? 16'sd6000 : -16'sd6000) : 16'sd0;
wire signed [15:0] t1 = snd[1] ? (ln24 < 12 ? 16'sd6000 : -16'sd6000) : 16'sd0;
wire signed [15:0] t2 = snd[2] ? (ln < 24   ? 16'sd6000 : -16'sd6000) : 16'sd0;
reg signed [15:0] mix;
always @(posedge clk) mix <= pause ? 16'sd0 : t0 + t1 + t2;
assign audio = mix;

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

reg [7:0] tile[1024];
reg [7:0] dots;
always @(posedge clk) begin
	if(dl_wr & dl_addr[12:10] == 3'b100) tile[dl_addr[9:0]] <= dl_data;
	dots <= tile[{code[5:0], line}];
end
wire chr = ~(dots[~cx[2:0]] | code[6]);        // the third character PROM is not fitted: dark

// ball: starts at the place the program gives and grows along the scan
wire [7:0] by = {1'b0, ball_y[7:4], 3'b000} + {2'b00, ball_y[7:4], 2'b00} + ball_y[3:0];
reg  signed [9:0] dx, dy;
always @(posedge clk) begin
	dx <= $signed({2'b00, sx}) - $signed({2'b00, p1 ? ~ball_x : ball_x});
	dy <= $signed({2'b00, sy}) - (p1 ? 10'sd191 - $signed({2'b00, by}) : $signed({2'b00, by}));
end
wire ball = dx[9:2] == 0 & dy[9:2] == 0;

// colour sheet, as MAME's artwork: two halves along the picture
wire [23:0] sheet = ~overlay ? 24'hFFFFFF : gx[7] ? 24'h1A80FF : 24'h80FFFF;

always @(posedge clk) if(pix) begin
	hblank <= h >= 256;
	vblank <= vbl;
	hsync  <= h >= 288 && h < 317;
	vsync  <= v >= 222 && v < 225;
	rgb    <= (h < 256 && ~vbl && (chr | ball)) ? sheet : 24'd0;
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
assign dbg_ports = {ball_y, ball_x, 5'd0, lmp, 4'd0, snd};
assign dbg_vbl = vbl;
`endif

endmodule
