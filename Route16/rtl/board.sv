//============================================================================
//  Sun Electronics TVX board: Route 16, Speak & Rescue / Stratovox
//
//  Two Z80 at 2.5 MHz share 1 KB of RAM. Each one draws its own bitmap, which
//  it can only write. Written from the Stratovox schematics (complete), the
//  Route 16 schematics (sheets 1-4 of 8), MAME's route16.cpp and the programs.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// A processor waits 2 or 3 clocks at every write to video RAM, from the Stratovox schematics
// (sheets LS-CPU 1 to 3); MAME does not model this.
//
// The interrupt is low from line 256 to 259, from the Stratovox schematics (AV14); this
// differs from MAME, which raises it at line 248 and holds it.
module board #(parameter DIV = 8)     // clocks for a dot, the simulation also runs with 4
(
	input             clk,            // 40 MHz
`ifdef CPU_CLOCK
	input             cpu_clk,        // simulation: only has the edges of clk that the processors use, faster
	output            cpu_step,
	input             b_hold,         // CPU B starts later
`endif
	input             reset,
	input             pause,
	input             as_mame,        // simulation: start, interrupt and wait states as in MAME

	input             rom_wr,         // 0000 CPU A, 4000 CPU B, 6000 colour PROMs
	input      [14:0] rom_addr,
	input       [7:0] rom_data,
	input       [2:0] game,           // 0 Route 16, 1 Route X, 2 Stratovox, 3 Speak & Rescue, 4 Space Echo

	input       [7:0] dsw, in1, in2,  // active high
	input       [3:0] h_adj, v_adj,

	input       [1:0] shorter,        // 0 off, 1 15/16, 2 7/8 of the length

	output            ce_pix,
	output      [2:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

wire route16 = game < 3'd2;
wire echo    = game == 3'd4;
wire pots    = game == 3'd3 || echo;

////////////////////   CLOCKS   ////////////////////

// 10 MHz crystal: dots 5 MHz, processors 2.5 MHz, K2 and AY-3-8910 1.25 MHz.
// The processor clock falls when a new pair of dots starts, K2 with a new byte.
reg  [2:0] sub = 0;
localparam [2:0] LAST = 3'(DIV - 1);
wire [8:0] h, v;
wire       ce_dot;
always @(posedge clk) sub <= (start | ce_dot) ? 3'd0 : sub + 1'd1;
assign ce_dot = sub == LAST;

// A pause starts and ends at the same place of the picture: the game does not notice it
reg run = 0;
always @(posedge clk) if (reset | as_mame | (ce_dot && h == 9'd319 && v == 9'd99)) run <= ~pause;
wire cen_n   = ce_dot & h[0]  & run;
wire cen_p   = ce_dot & ~h[0] & run;
wire k2_fall = ce_dot & (h[1:0] == 2'd3) & run;

reg start_old = 0;
always @(posedge clk) start_old <= reset;
wire start = as_mame & start_old;
wire rst_n = ~reset;

////////////////////   PROCESSORS   ////////////////////

`ifdef CPU_CLOCK
assign cpu_step = cen_p | cen_n | reset;
`else
wire cpu_clk = clk, b_hold = 0;
`endif

wire [15:0] aa, ba;
wire  [7:0] ado, bdo;
reg   [7:0] adi, bdi;
wire a_m1_n, a_iorq_n, a_rd_n, a_wr_n, b_m1_n, b_iorq_n, b_rd_n, b_wr_n;
reg  a_int = 0, b_int = 0;

// A write to video RAM waits for the free half of a K2 period (2A, 6A, 7A, 11B)
reg  a_free = 1, b_free = 1;
wire a_wait_n = as_mame | ~(a_rd_n & aa[15] & a_free);
wire b_wait_n = as_mame | ~(b_rd_n & ba[15] & b_free);
always @(posedge clk) begin
	if (k2_fall) begin
		a_free <= ~(a_free & aa[15] & ~a_wr_n);
		b_free <= ~(b_free & ba[15] & ~b_wr_n);
	end
	if (reset) {a_free, b_free} <= 2'b11;
end

T80pa cpu_a
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(a_wait_n), .INT_n(~a_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(a_m1_n), .MREQ_n(), .IORQ_n(a_iorq_n), .RD_n(a_rd_n), .WR_n(a_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(aa), .DI(adi), .DO(ado),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa cpu_b
(
	.RESET_n(rst_n & ~b_hold), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(b_wait_n), .INT_n(~b_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(b_m1_n), .MREQ_n(), .IORQ_n(b_iorq_n), .RD_n(b_rd_n), .WR_n(b_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ba), .DI(bdi), .DO(bdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
reg  a_wr_old = 0, b_wr_old = 0, a_rd_old = 0, b_rd_old = 0;
always @(posedge clk) {a_wr_old, b_wr_old, a_rd_old, b_rd_old} <= {~a_wr_n, ~b_wr_n, ~a_rd_n, ~b_rd_n};
wire a_wr     = ~a_wr_n & ~a_wr_old & rst_n;
wire b_wr     = ~b_wr_n & ~b_wr_old & rst_n;
wire a_rd_end = a_rd_n & a_rd_old;
wire b_rd_end = b_rd_n & b_rd_old;            // for the simulation

// Interrupt of CPU A: AV14, lines 256-259. MAME: start of line 248, until it is taken.
// CPU B has none on the Sun board. Space Echo needs one, 2880 Hz is MAME's guess.
localparam [13:0] B_LAST = 14'(13889 * DIV / 8 - 1);
reg [13:0] b_div = 0;
`ifdef CPU_CLOCK
// simulation: exactly 1/2880 s on average as in MAME, some periods are one clock longer
reg [3:0] b_frac = 0;
localparam [3:0] B_REM = 4'((125000 * DIV / 8) % 9);
localparam [13:0] B_MIN = 14'((125000 * DIV / 8) / 9 - 1);
wire b_long = b_frac + B_REM >= 9;
wire b_end = b_div == (as_mame ? B_MIN + 14'(b_long) : B_LAST);
always @(posedge clk) if (reset) b_frac <= 0; else if (run && b_end) b_frac <= b_frac + B_REM - (b_long ? 4'd9 : 4'd0);
`else
wire b_end = b_div == B_LAST;
`endif
always @(posedge clk) begin
	if (as_mame) begin
		if (ce_dot && v == 9'd247 && h == 9'd319) a_int <= 1;
		if (~a_m1_n & ~a_iorq_n) a_int <= 0;
	end
	else a_int <= v[8];
	if (run) begin
		b_div <= b_end ? 14'd0 : b_div + 1'd1;
		if (echo && b_end) b_int <= 1;
	end
	if (~b_m1_n & ~b_iorq_n) b_int <= 0;
	if (reset) begin a_int <= 0; b_int <= 0; b_div <= 0; end
end

////////////////////   MEMORY   ////////////////////

// Only the address, /RD and /WR go to the selectors, so OUT does the same as a write to memory.
wire a_ram = aa[15:11] == 5'b01000;       // 4000
wire a_o0  = aa[15:11] == 5'b01001;       // 4800
wire a_o1  = aa[15:11] == 5'b01010;       // 5000
wire a_o2  = aa[15:11] == 5'b01011;       // 5800
wire a_i3  = aa[15:11] == 5'b01100;       // 6000
wire a_ay  = aa[15:11] == 5'b01101;       // 6800
wire a_mcu = aa[15:11] == 5'b00110 && game == 0;   // 3000, the socket of ROM A6
wire b_ram = ~ba[15] & ba[14] & ~ba[11];
wire b_dac = ba[15:11] == 5'b00101;       // 2800

wire [7:0] a_rom_q, b_rom_q, a_ram_q, b_ram_q, v0_q, v1_q;
wire [13:0] vaddr;
wire [7:0] pa0, pa1;
wire [2:0] pq0, pq1;

sdpram #(14) rom_a(.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[14]), .b_addr(aa[13:0]), .b_dout(a_rom_q));
sdpram #(13) rom_b(.clk(clk), .a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[14:13] == 2'd2), .b_addr(ba[12:0]), .b_dout(b_rom_q));
sdpram #(8, 3) prom0(.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[2:0]), .a_we(rom_wr & rom_addr[14:8] == 7'h60), .b_addr(pa0), .b_dout(pq0));
sdpram #(8, 3) prom1(.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[2:0]), .a_we(rom_wr & rom_addr[14:8] == 7'h61), .b_addr(pa1), .b_dout(pq1));

dpram #(10) ram(.clk(clk), .a_addr(aa[9:0]), .a_din(ado), .a_we(a_wr & a_ram), .a_dout(a_ram_q),
                           .b_addr(ba[9:0]), .b_din(bdo), .b_we(b_wr & b_ram), .b_dout(b_ram_q));

sdpram #(14) vram0(.clk(clk), .a_addr(aa[13:0]), .a_din(ado), .a_we(a_wr & aa[15] & ~aa[14]), .b_addr(vaddr), .b_dout(v0_q));
sdpram #(14) vram1(.clk(clk), .a_addr(ba[13:0]), .a_din(bdo), .a_we(b_wr & ba[15] & ~ba[14]), .b_addr(vaddr), .b_dout(v1_q));

reg [5:0] out0 = 0, out1 = 0;
always @(posedge clk) begin
	if (a_wr & a_o0) out0 <= ado[5:0];
	if (a_wr & a_o1) out1 <= ado[5:0];
	if (reset) {out0, out1} <= 0;
end

// Speak & Rescue tests its three volume knobs with a timer: MAME's guess, which passes the test
reg [14:0] pot_t = 0;
always @(posedge clk) begin
	if (cen_p && pot_t != 15'h7FFF) pot_t <= pot_t + 1'd1;
	if ((a_wr & a_o2) | reset) pot_t <= 0;
end
wire pot_a = pot_t > 15'd30720, pot_b = pot_t > 15'd20480;

wire [7:0] mcu_q, ay_q;
mcu_answers mcu(.clk(clk), .reset(reset), .read_end(a_rd_end & a_mcu), .a0(aa[0]), .dout(mcu_q));

always_comb begin
	adi = 8'hFF;                          // nothing drives the bus, also for video RAM
	if (a_mcu)                                                 adi = mcu_q;
	else if (aa[15:14] == 0)                                   adi = a_rom_q;    // 3800 has no socket, FF in the image
	else if (a_ram)                                            adi = a_ram_q;
	else if (a_o0)                                             adi = dsw;
	else if (a_o1)                                             adi = in1;
	else if (a_o2)                                             adi = in2;
	else if (a_i3 && pots)                                     adi = {5'h1F, ~pot_a, ~pot_b, ~pot_a};
	else if (a_i3 && game == 3'd1)                             adi = 8'hFB;   // copy protection of Route X
	else if (a_ay && aa[8])                                    adi = ay_q;

	bdi = 8'hFF;
	if (ba[15:13] == 0) bdi = b_rom_q;
	else if (b_ram)     bdi = b_ram_q;
end

////////////////////   PICTURE   ////////////////////

wire [1:0] short_now;
wire [2:0] dot;
wire       dot_hb, dot_vb;
video video
(
	.clk(clk), .ce_pix(ce_dot), .start(start), .route16(route16), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .shorter_now(short_now),
	.pal0(out0[4:0]), .pal1(out1[4:0]), .video_i_ii(out1[5]), .h(h), .v(v),
	.vaddr(vaddr), .vdata0(v0_q), .vdata1(v1_q), .paddr0(pa0), .paddr1(pa1), .pdata0(pq0), .pdata1(pq1),
	.rgb(dot), .hblank(dot_hb), .vblank(dot_vb), .hsync(hsync), .vsync(vsync)
);

shorter short_picture
(
	.clk(clk), .ce(ce_dot), .mode(short_now), .h(h), .v(v), .rgb_in(dot), .hb_in(dot_hb), .vb_in(dot_vb),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank)
);

////////////////////   SOUND   ////////////////////

wire [7:0] ioa;
wire [3:0] la, lb, lc;
ay8910 ay
(
	.clk(clk), .ce(k2_fall), .reset(reset),
	.wr_addr(a_wr & a_ay & aa[8]), .wr_data(a_wr & a_ay & ~aa[8]), .din(ado), .dout(ay_q),
	.port_a(8'hFF), .port_b(8'hFF), .ioa(ioa), .lev_a(la), .lev_b(lb), .lev_c(lc)
);

reg [7:0] dac = 0;
always @(posedge clk) if (reset) dac <= 0; else if (b_wr & b_dac & ~route16) dac <= bdo;

sound #(DIV) sound
(
	.clk(clk), .reset(reset), .pause(~run), .la(la), .lb(lb), .lc(lc),
	.sn_ctl(route16 ? 7'h7F : ioa[6:0]), .dac(dac), .audio(audio)
);

endmodule

// The MB8841 on the small board of Route 16. Its program was never read out.
// This is not that program, only answers that the game accepts: every bit it
// waits for goes on and off, and the last byte is 8D. The game adds the
// complement of it, 72, to a jump address (0750 in set route16), and only 72
// leads to a sensible place, in all the sets that have the chip.
module mcu_answers
(
	input        clk, reset, read_end, a0,
	output [7:0] dout
);
reg [2:0] n0 = 0;
reg [1:0] n1 = 0;
always @(posedge clk) begin
	if (read_end) begin if (a0) n1 <= n1 + 1'd1; else n0 <= n0 + 1'd1; end
	if (reset) begin n0 <= 0; n1 <= 0; end
end
assign dout = a0 ? {8{n1[1]}} : (n0[2:1] == 1) ? 8'h40 : (n0[2:1] == 3) ? 8'h8D : 8'h00;
endmodule
