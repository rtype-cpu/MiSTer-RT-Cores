//============================================================================
//  Merit CRT-200 / CRT-205: Trivia ? Whiz, vertical sets
//
//  10 MHz crystal: dots 10 MHz, Z80 2.5 MHz, 6845 and AY-3-8912 1.25 MHz
//
//  0000-3FFF ROM             4C00, 5400, 5800 question board
//  6000-67FF RAM             A000-BFFF 8255: players, coins, service
//  C000-DFFF 8255: switches, lamps, picture and lockout
//  E000-E7FF 6845            E800 colours, F000 characters, F800 palette
//  I/O 8000 AY address, 8100 AY data
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module trivia_board
(
	input             clk,         // 40 MHz
`ifdef VERILATOR
	input             cpu_clk, ay_clk,      // have an edge only where the chip does something
	output            cpu_step, ay_step,
`endif
	input             reset,
	input             pause,       // from the next picture on
	input             as_mame,     // simulation: never turned or blanked, as MAME shows it
	input       [3:0] key,         // question board

	input             rom_wr,      // questions 0-4FFFF, program 50000-53FFF, characters 54000-5BFFF
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0, in1, in2, dsw,
	input             osd_flip,
	input             longer,      // slower line rate
	input       [3:0] h_adj, v_adj,
	output reg        still = 0,   // the machine stands
	output            poll,        // the program has read in0; it reads in1 just after
	output            lockout,     // the lockout coil of the coin slots

	input             nv_wr,       // battery RAM from and to the SD card
	input      [10:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output     [15:0] audio
);

////////////////////   CLOCKS   ////////////////////

`ifdef VERILATOR
localparam STEP = 5'd2;            // the simulation runs with 20 MHz
`else
localparam STEP = 5'd1;
wire   cpu_clk = clk, ay_clk = clk;
`endif

reg  [4:0] cnt = 0;
wire [4:0] cnt_n = cnt + STEP;
always @(posedge clk) cnt <= cnt_n;
assign ce_pix = cnt_n[1:0] == 0;
// A pause begins and ends at the same place of a picture, so the program does not notice it
wire   mark;
always @(posedge clk) if (reset) still <= 0; else if (mark) still <= pause;
wire   cen_p  = (cnt_n[3:0] == 0) & ~still;
wire   cen_n  = (cnt_n[3:0] == 8) & ~still;
wire   cen_ay = (cnt_n == 0)      & ~still;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        mreq_n, iorq_n, rd_n, wr_n, m1_n, irq;

`ifdef VERILATOR
reg  [7:0] di;                     // much faster to simulate: the inputs also change only with cpu_clk
reg        int_n;
always @(posedge cpu_clk) {di, int_n} <= {cpu_di, ~irq};
`else
wire [7:0] di    = cpu_di;
wire       int_n = ~irq;
`endif

T80pa cpu
(
	.RESET_n(~reset), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1), .OUT0(1'b0),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o(),
	.A(a), .DI(di), .DO(cpu_do)
);

reg  rd0 = 0;
wire rd0_now = ~rd_n & ~mreq_n & (a[15:13] == 3'b101) & (a[1:0] == 0);
always @(posedge clk) rd0 <= rd0_now;
assign poll = rd0 & ~rd0_now;

// one clk long, a few clk after address and data
reg  [2:0] wr_d = 0;
wire       wr_now = ~wr_n & (~mreq_n | (~iorq_n & m1_n));
always @(posedge clk) wr_d <= {wr_d[1:0], wr_now};
wire       wr_go  = wr_d[1] & ~wr_d[2];
wire       mwr    = wr_go & ~mreq_n;
wire       iow    = wr_go & ~iorq_n;
wire       ay_wr  = iow && a[15:8] == 8'h81;

wire cs_rom  = a[15:14] == 2'b00;
wire cs_q    = a[15:13] == 3'b010;
wire cs_ram  = a[15:13] == 3'b011;
wire cs_ppi0 = a[15:13] == 3'b101;
wire cs_ppi1 = a[15:13] == 3'b110;
wire cs_crtc = a[15:11] == 5'b11100;
wire cs_attr = a[15:11] == 5'b11101;
wire cs_vram = a[15:11] == 5'b11110;
wire cs_pal  = a[15:11] == 5'b11111;

wire [7:0] rom_q, ram_q, q_q, attr_q, vram_q;
wire [3:0] pal_q;
reg  [7:0] ppi0_q, ppi1_q;

always_comb begin
	if      (cs_rom)  cpu_di = rom_q;
	else if (cs_q)    cpu_di = q_q;
	else if (cs_ram)  cpu_di = ram_q;
	else if (cs_ppi0) cpu_di = ppi0_q;
	else if (cs_ppi1) cpu_di = ppi1_q;
	else if (cs_attr) cpu_di = attr_q;
	else if (cs_vram) cpu_di = vram_q;
	else if (cs_pal)  cpu_di = {4'd0, pal_q};
	else              cpu_di = 8'hFF;
end

////////////////////   MEMORY   ////////////////////

wire wr_prog = rom_wr && rom_addr[18:14] == 5'b10100;                          // 50000
wire wr_char = rom_wr && rom_addr[18:16] == 3'b101 && rom_addr[15:14] != 0;    // 54000
wire [14:0] char_addr = rom_addr[14:0] - 15'h4000;

dpram #(14, 8) rom(.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(wr_prog), .a_dout(), .b_addr(a[13:0]), .b_dout(rom_q));

// The RAM keeps bookkeeping and high scores: the program looks for its own name in it before it clears it.
wire ram_we = mwr & cs_ram;
dpram2 #(11, 8) ram
(
	.clk(clk),
	.a_addr(a[10:0]), .a_din(cpu_do), .a_we(ram_we), .a_dout(ram_q),
	.b_addr(nv_addr), .b_din(nv_din), .b_we(nv_wr),  .b_dout(nv_dout)
);

questions questions
(
	.clk(clk), .key(key),
	.rom_wr(rom_wr && rom_addr < 19'h50000), .rom_addr(rom_addr), .rom_data(rom_data),
	.a(a[7:0]),
	.wr_socket(mwr && cs_q && !a[12]), .wr_low(mwr && cs_q && !a[11]), .wr_high(mwr && cs_q && !a[10]),
	.q(q_q)
);

////////////////////   8255   ////////////////////

// The first only reads. The second reads the switches at A and drives lamps at B and C.
reg [7:0] pb = 8'hFF, pc = 8'hFF;
always @(posedge clk) begin
	if (mwr && cs_ppi1) case (a[1:0])
		1: pb <= cpu_do;
		2: pc <= cpu_do;
		3: if (cpu_do[7]) {pb, pc} <= 16'd0; else pc[cpu_do[3:1]] <= cpu_do[0];
		default: ;
	endcase
	if (reset) {pb, pc} <= 16'hFFFF;
end

always_comb begin
	case (a[1:0])
		0: ppi0_q = in0;
		1: ppi0_q = in1;
		2: ppi0_q = in2;
		3: ppi0_q = 8'hFF;
	endcase
	case (a[1:0])
		0: ppi1_q = dsw;
		1: ppi1_q = pb;
		2: ppi1_q = pc;
		3: ppi1_q = 8'hFF;
	endcase
end

// Port C: 3 picture on, 4 picture not turned, 6 coins refused; the others are lamps
wire turned = ~pc[4] & ~as_mame;
wire blank  = ~pc[3] & ~as_mame;
assign lockout = pc[6];

////////////////////   PICTURE   ////////////////////

trivia_video video
(
	.clk(clk), .ce_pix(ce_pix), .init(reset),
	.rom_wr(wr_char), .rom_addr(char_addr), .rom_data(rom_data),
	.cpu_a(a[10:0]), .cpu_do(cpu_do),
	.crtc_wr(mwr & cs_crtc), .attr_wr(mwr & cs_attr), .vram_wr(mwr & cs_vram), .pal_wr(mwr & cs_pal),
	.attr_q(attr_q), .vram_q(vram_q), .pal_q(pal_q),
	.turned(turned), .osd_flip(osd_flip), .mark(mark), .blank(blank), .irq(irq), .longer(longer),
	.rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .h_adj(h_adj), .v_adj(v_adj)
);

////////////////////   SOUND   ////////////////////

reg  [3:0] ay_a = 0;
always @(posedge clk) if (reset) ay_a <= 0; else if (iow && a[15:8] == 8'h80) ay_a <= cpu_do[3:0];
wire [9:0] snd;

// COMP 7: the 16 levels and 16 envelope steps of the AY-3-8912 with 1 kOhm, as MAME has them; the load on this board is not known
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay
(
	.rst_n(~reset), .clk(ay_clk), .clk_en(cen_ay),
	.addr(ay_a), .cs_n(1'b0), .wr_n(~ay_wr), .din(cpu_do), .sel(1'b1), .dout(),
	.sound(snd), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

assign audio = still ? 16'd0 : {1'b0, snd, 5'd0};

`ifdef VERILATOR
assign cpu_step = cen_p | cen_n | reset;
reg cen_ay_d = 0;
always @(posedge clk) cen_ay_d <= cen_ay;      // jt49 looks up the volume between two steps
assign ay_step  = cen_ay | cen_ay_d | ay_wr | reset;
`endif

endmodule
