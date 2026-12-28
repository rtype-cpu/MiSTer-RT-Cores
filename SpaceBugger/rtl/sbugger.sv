//============================================================================
//  Space Bugger (Game-A-Tron, 1981): CPU board, picture board, sound board
//
//  8085A at 3 MHz, 8156, two SN76489, 64 x 16 characters of 8 x 16 dots.
//  There is no link between the picture and the program: no interrupt, no
//  blanking input. Marked "guess": not known from the board.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module sbugger
(
	input             clk,        // 49.76 MHz
	input             reset,
	input             pause,

	input       [7:0] in_a,       // 8156 ports, active low
	input       [7:0] in_b,
	input       [5:0] in_c,

	input             flip,
	input             fast_line,  // 768 instead of 792 dots a line
	input             tclk_200k,  // sound interrupt from 200 instead of 187.5 kHz
	input             bgr,        // colour bits 0-2 = blue green red instead of red green blue
	input             blink_on,   // attribute bit 7 blinks
	input       [3:0] hpos,       // signed, steps of 8 dots
	input       [2:0] vpos,       // signed, lines

	output            ce_pix,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,
	output reg [23:0] rgb,

	output     [15:0] audio,

	input             dl_wr,
	input      [14:0] dl_addr,    // 0000-37FF program, 3800-47FF characters
	input       [7:0] dl_data

`ifdef SIM
	, output          dbg_rd, dbg_wr, dbg_io, dbg_end
	, output   [15:0] dbg_a
	, output    [7:0] dbg_do, dbg_di
	, output          dbg_snce, dbg_irq
	, output   [14:0] dbg_sn0, dbg_sn1
`endif
);

//////////////////////////// clocks

reg [1:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
`ifdef SIM_PIX                    // simulation with one clock per dot
localparam CPU_ADD = 11'd300;
assign ce_pix = 1;
`else
localparam CPU_ADD = 11'd75;
assign ce_pix = div == 3;         // 12.44 MHz crystal of the picture board
`endif

`ifdef SIM_FAST
wire ce_cpu = ~pause;
`else
reg [10:0] acc = 0;               // 49.76 MHz * 75 / 1244 = 3 MHz
wire       acc_c = acc >= 11'd1244 - CPU_ADD;
always @(posedge clk) acc <= acc_c ? acc + CPU_ADD - 11'd1244 : acc + CPU_ADD;
wire ce_cpu = acc_c & ~pause;
`endif

//////////////////////////// processor

wire [15:0] a;
wire  [7:0] cdo;
reg   [7:0] cdi;
wire        rd, wr, io, m1, irq;

i8085 cpu
(
	.clk(clk), .ce(ce_cpu), .reset(reset), .rst75(irq),
	.a(a), .dout(cdo), .din(cdi), .rd(rd), .wr(wr), .io(io), .m1(m1)
);

wire cs_rom  = ~io & a[15:14] == 0;
wire cs_attr = ~io & a[15:10] == 6'b110010;      // C800
wire cs_tile = ~io & a[15:10] == 6'b110011;      // CC00
wire cs_56   = ~io & a[15:8] == 8'hE0;
wire cs_ram  = ~io & a[15:12] == 4'hF;           // eight 2114 on the CPU board: 4 KB
wire cs_io56 = io & a[7:3] == 5'b11100;          // E0-E7
wire cs_sn0  = io & a[7:0] == 8'hE8;
wire cs_sn1  = io & a[7:0] == 8'hE9;

wire [7:0] rom_q, ram_q, r56_q, io56_q, attr_q, tile_q;

always @(*) begin
	cdi = 0;
	if(cs_rom)  cdi = a[13:0] < 14'h3800 ? rom_q : 8'h00;
	if(cs_attr) cdi = attr_q;
	if(cs_tile) cdi = tile_q;
	if(cs_56)   cdi = r56_q;
	if(cs_ram)  cdi = ram_q;
	if(cs_io56) cdi = io56_q;
end

wire       dl_prg = dl_wr & dl_addr < 15'h3800;
wire       dl_chr = dl_wr & dl_addr >= 15'h3800 & dl_addr < 15'h4800;
wire [7:0] nc0, nc1;

dpram #(14, 8) rom (.clk(clk), .a_addr(dl_addr[13:0]), .a_din(dl_data), .a_we(dl_prg), .a_dout(nc0), .b_addr(a[13:0]), .b_dout(rom_q));
dpram #(12, 8) ram (.clk(clk), .a_addr(a[11:0]), .a_din(cdo), .a_we(wr & cs_ram), .a_dout(ram_q), .b_addr(12'd0), .b_dout(nc1));

//////////////////////////// 8156 and its timer

// The timer's input clock is a guess: 3 MHz / 16 fits the parts next to the
// processor; MAME takes 200 kHz (3 MHz / 15).
reg  [3:0] tdiv = 0;
wire       tstart;
wire       tce = ce_cpu & tdiv == 0;
always @(posedge clk) begin
	if(ce_cpu) tdiv <= tdiv == 0 ? (tclk_200k ? 4'd14 : 4'd15) : tdiv - 1'd1;
`ifdef SIM_FAST
	if(tstart) tdiv <= tclk_200k ? 4'd13 : 4'd14;      // as MAME: counts from the start command, a tie goes to the interrupt
`endif
end

i8156 i8156
(
	.clk(clk), .reset(reset),
	.a(a[7:0]), .din(cdo),
	.mem_wr(wr & cs_56), .io_wr(wr & cs_io56), .io_rd(rd & cs_io56),
	.ram_q(r56_q), .io_q(io56_q),
	.pa(in_a), .pb(in_b), .pc(in_c),
	.tce(tce), .tstart(tstart), .to(irq)
);

//////////////////////////// sound: 3 MHz is a guess, as in MAME

reg [3:0] sdiv = 0;
always @(posedge clk) if(ce_cpu) sdiv <= sdiv + 1'd1;
wire        sn_ce = ce_cpu & sdiv == 15;
wire [14:0] sn0, sn1;

sn76489 sna(.clk(clk), .ce(sn_ce), .reset(reset), .wr(wr & cs_sn0), .din(cdo), .out(sn0));
sn76489 snb(.clk(clk), .ce(sn_ce), .reset(reset), .wr(wr & cs_sn1), .din(cdo), .out(sn1));

assign audio = pause ? 16'd0 : {1'b0, sn0} + {1'b0, sn1};

//////////////////////////// picture

// 792 dots x 270 lines = 15.707 kHz, 58.17 Hz. The board's own numbers are not
// known; 768 x 270 (16.198 kHz, 59.99 Hz) is the likely original.
reg [9:0] h = 0;
reg [8:0] v = 0;
reg       fast = 0, flp = 0;
reg signed [3:0] hp = 0;
reg signed [2:0] vp = 0;
reg [4:0] blink = 0;

wire       h_end = h == (fast ? 10'd767 : 10'd791);
wire       v_end = v == 9'd269;
wire [9:0] hs0   = (fast ? 10'd578 : 10'd594) + {{3{hp[3]}}, hp, 3'd0};
wire [8:0] vs0   = 9'd261 + {{6{vp[2]}}, vp};

wire [5:0] col  = h[8:3] ^ {6{flp}};
wire [7:0] line = v[7:0] ^ {8{flp}};

wire [7:0] v_attr, v_tile, chr_q, nc2;
dpram #(10, 8) attr (.clk(clk), .a_addr(a[9:0]), .a_din(cdo), .a_we(wr & cs_attr), .a_dout(attr_q), .b_addr({line[7:4], col}), .b_dout(v_attr));
dpram #(10, 8) tile (.clk(clk), .a_addr(a[9:0]), .a_din(cdo), .a_we(wr & cs_tile), .a_dout(tile_q), .b_addr({line[7:4], col}), .b_dout(v_tile));

wire [14:0] dl_c = dl_addr - 15'h3800;
reg  [7:0] t_l, a_l, a_o, sh;
dpram #(12, 8) chr (.clk(clk), .a_addr(dl_c[11:0]), .a_din(dl_data), .a_we(dl_chr), .a_dout(nc2), .b_addr({t_l, line[3:0]}), .b_dout(chr_q));

reg        vis_l, hb, vb, vs;       // the picture comes out 8 dots after its fetch
reg  [7:0] hsd, vsd;
wire       dot = flp ? sh[0] : sh[7];
wire       hid = blink_on & a_o[7] & blink[4];
wire [2:0] c   = dot & ~hid ? a_o[2:0] : a_o[5:3];   // guess: bits 0-2 dots, bits 3-5 background
wire [2:0] c2  = bgr ? {c[0], c[1], c[2]} : c;       // 0 red, 1 green, 2 blue

always @(posedge clk) if(ce_pix) begin
	h <= h_end ? 10'd0 : h + 1'd1;
	if(h_end) begin
		v <= v_end ? 9'd0 : v + 1'd1;
		if(v_end) begin           // menu settings change only between two pictures
			fast  <= fast_line;
			flp   <= flip;
			hp    <= hpos;
			vp    <= vpos;
			blink <= blink + 1'd1;
		end
	end

	if(h[2:0] == 3) begin t_l <= v_tile; a_l <= v_attr; vis_l <= h < 512 && v < 256; end
	if(h[2:0] == 7) begin sh <= chr_q; a_o <= a_l; hb <= ~vis_l; end
	else sh <= flp ? sh >> 1 : sh << 1;
	vb <= v >= 256;
	if(h == hs0) vs <= v >= vs0 && v < vs0 + 9'd3;    // vertical sync starts with a horizontal one

	hsd <= {hsd[6:0], h >= hs0 && h < hs0 + 10'd58};
	vsd <= {vsd[6:0], vs};

	hblank <= hb;
	vblank <= vb;
	hsync  <= hsd[7];
	vsync  <= vsd[7];
	rgb    <= hb | vb ? 24'd0 : {{8{c2[0]}}, {8{c2[1]}}, {8{c2[2]}}};
end

`ifdef SIM
assign dbg_rd   = rd;
assign dbg_wr   = wr;
assign dbg_io   = io;
assign dbg_a    = a;
assign dbg_do   = cdo;
assign dbg_di   = cdi;
assign dbg_end  = ce_cpu & ~cpu.intr & cpu.t == cpu.tlast & cpu.m == cpu.last & (cpu.m != 0 | cpu.t >= 4);
assign dbg_snce = sn_ce;
assign dbg_irq  = irq;
assign dbg_sn0  = sn0;
assign dbg_sn1  = sn1;
`endif

endmodule
