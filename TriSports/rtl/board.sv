//============================================================================
//  Tri-Sports (Bally Midway, 1989)
//
//  clk is 40 MHz: 68000 8 MHz, 6840 800 kHz, pixels 10 MHz, sound board 2 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter SOUND = 1)
(
	input             clk,
	input             reset,
	input             pause,        // taken over at the start of a frame

	// loading: 000000 program, 040000 sprites, 0C0000 sound (outside), 0E8000 tiles
	input             ld_wr,
	input      [20:0] ld_a,
	input       [7:0] ld_d,

	output reg        rom_req,      // program, one clock
	output     [16:0] rom_addr,
	input      [15:0] rom_q,
	input             rom_ok,       // from two clocks before the data on

	output            snd_req,      // sound, one clock
	output     [17:0] snd_addr,
	input       [7:0] snd_q,

	output            spr_req,      // sprites, stays until spr_ack
	output     [14:0] spr_addr,
	input             spr_ack,
	input             spr_we,
	input       [2:0] spr_n,
	input      [15:0] spr_q,

	input      [15:0] in0,          // active low
	input       [7:0] dsw,
	input             ball_x, ball_y,     // one step
	input             ball_l, ball_d,     // direction: left, down

	// battery backed memory, second port
	input      [13:0] nv_a,
	input       [7:0] nv_d,
	input             nv_we,
	output      [7:0] nv_q,
	output reg        nv_dirty,     // one clock: the game wrote

	input             progressive, flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,

	output            ce_pix,
	output      [7:0] r, g, b,
	output            hblank, vblank, hsync, vsync, field,
	output            dot,          // for shorter.sv
	output      [9:0] dot_h,
	output      [8:0] dot_v,
	output      [1:0] short_on,
	output            frame, line,
	output            running,

	output signed [15:0] audio
`ifdef SIMLOG
	, output reg dbg_as, dbg_rw, output reg [23:0] dbg_a, output reg [15:0] dbg_d, output reg [7:0] dbg_w, output reg dbg_snd, output reg [15:0] dbg_ctl
`endif
);

// ------------------------------------------------------------------ clocks
reg [2:0] div5;
reg       run;
wire      phi1 = run && div5 == 0, phi2 = run && div5 == 2;
always @(posedge clk) begin
	if (run) div5 <= div5 == 4 ? 3'd0 : div5 + 1'd1;
	if (frame) run <= ~pause;
	if (reset) begin div5 <= 0; run <= 1; end
end

assign running = run;

// ------------------------------------------------------------------ 68000
wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2, e, vman;
wire [23:1] eab;
wire [15:0] cpu_do;
reg  [15:0] cpu_di;
wire        dtackn;
reg   [2:0] ipl;
reg   [9:0] rst_cnt = 0;
wire        cpu_rst = ~&rst_cnt;
wire        wd_reset;
always @(posedge clk) if (reset | wd_reset) rst_cnt <= 0; else if (phi1 & cpu_rst) rst_cnt <= rst_cnt + 1'd1;

wire [23:0] a    = {eab, 1'b0};
wire        iack = fc0 & fc1 & fc2 & ~asn;
wire        as   = ~asn & ~(fc0 & fc1 & fc2);
wire        cs_rom = a[20:18] == 0;
wire        cs_in1 = a[20:16] == 5'h08;
wire        cs_dsw = a[20:16] == 5'h0A;
wire        cs_ram = a[20:14] == 7'b1000000;
wire        cs_pal = a[20:7]  == 14'h2400;
wire        cs_spr = a[20:11] == 10'h280;
wire        cs_bg  = a[20:11] == 10'h2C0 | a[20:11] == 10'h2C1;
wire        cs_ptm = a[20:4]  == 17'h18000;
wire        cs_ctl = a[20:16] == 5'h1A;
wire        cs_wd  = a[20:16] == 5'h1C;
wire        cs_in0 = a[20:16] == 5'h1E;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(reset), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(e), .VMAn(vman), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(dtackn), .VPAn(~(iack | (as & cs_ptm))), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(1'b1), .iEdb(cpu_di), .oEdb(cpu_do), .eab(eab)
);

wire ds = as & ~(udsn & ldsn);
reg  as_old, wr_done, go;
always @(posedge clk) as_old <= as;
wire spr_busy, bg_busy;
wire held = (cs_spr & spr_busy) | (cs_bg & bg_busy);        // the picture has the memory
always @(posedge clk) if (~ds) go <= 0; else if (~held) go <= 1;
wire acc = ds & go;
wire wr  = acc & ~rwn & ~wr_done;                           // one clock in each access
always @(posedge clk) if (~ds) wr_done <= 0; else if (wr) wr_done <= 1;
wire [1:0] be = {~udsn, ~ldsn};

reg rom_wait;
always @(posedge clk) rom_req <= as & ~as_old & cs_rom & rwn;
assign rom_addr = eab[17:1];
always @(posedge clk) if (~as) rom_wait <= 0; else if (rom_req) rom_wait <= 1;
assign dtackn = ~as | cs_ptm ? 1'b1 : (cs_rom & rwn) ? ~(rom_wait & rom_ok) : (cs_spr | cs_bg) ? ~go : 1'b0;

// ------------------------------------------------------------------ memory
wire [15:0] ram_q;
wire  [7:0] nv_qh, nv_ql;
nvmem ram_hi (.clk(clk), .a_addr(eab[13:1]), .a_din(cpu_do[15:8]), .a_we(wr & cs_ram & be[1]), .a_dout(ram_q[15:8]), .b_addr(nv_a[13:1]), .b_din(nv_d), .b_we(nv_we & ~nv_a[0]), .b_dout(nv_qh));
nvmem ram_lo (.clk(clk), .a_addr(eab[13:1]), .a_din(cpu_do[7:0]),  .a_we(wr & cs_ram & be[0]), .a_dout(ram_q[7:0]),  .b_addr(nv_a[13:1]), .b_din(nv_d), .b_we(nv_we & nv_a[0]),  .b_dout(nv_ql));
assign nv_q = nv_a[0] ? nv_ql : nv_qh;
always @(posedge clk) nv_dirty <= wr & cs_ram;

// ------------------------------------------------------------------ timer, at the 6800 cycle of the processor
reg        e_old, ptm_cs;          // the strobes end together with E
wire       cen_t = e_old & ~e;
wire [7:0] ptm_q;
wire       ptm_irq, vblnk_n, hblnk_n;
always @(posedge clk) begin e_old <= e; ptm_cs <= cs_ptm & ~vman & ~udsn; end
ptm6840 ptm (.clk(clk), .cen(cen_t), .rst(cpu_rst), .c1(vblnk_n), .c3(hblnk_n), .cs(ptm_cs), .we(~rwn), .rs(eab[3:1]), .din(cpu_do[15:8]), .dout(ptm_q), .irq(ptm_irq));
reg  [7:0] ptm_r;
always @(posedge clk) if (e) ptm_r <= ptm_q;            // stands until the processor has taken it

// ------------------------------------------------------------------ trackball: two counters of four bits
reg  [3:0] bx, by;
always @(posedge clk) begin
	if (ball_x) bx <= ball_l ? bx - 1'd1 : bx + 1'd1;
	if (ball_y) by <= ball_d ? by - 1'd1 : by + 1'd1;
	if (reset) begin bx <= 0; by <= 0; end
end

// ------------------------------------------------------------------ control latch, watchdog
reg [15:0] ctl;
reg [25:0] wd;
assign wd_reset = wd == 26'd64000000;                  // 1.6 s
always @(posedge clk) begin
	if (wr & cs_ctl) begin
		if (be[1]) ctl[15:8] <= cpu_do[15:8];
		if (be[0]) ctl[7:0]  <= cpu_do[7:0];
	end
	if (cpu_rst) ctl <= 0;
	if (cpu_rst | (wr & cs_wd)) wd <= 0; else if (run) wd <= wd + 1'd1;
end

// ------------------------------------------------------------------ picture
wire [7:0] spr_d, bg_d;
wire       mint;
wire       ld_bg = ld_wr && ld_a >= 21'h0E8000;
wire [20:0] ld_b = ld_a - 21'h0E8000;
video video
(
	.clk(clk), .rst(reset), .progressive(progressive), .flip(flip ^ ctl[14]), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .dot(dot), .dot_h(dot_h), .dot_v(dot_v), .short_on(short_on),
	.din(cpu_do), .a(eab[11:1]), .we_spr(wr & cs_spr & be[0]), .we_bg(wr & cs_bg & be[0]), .we_pal(wr & cs_pal & be[0]),
	.spr_q(spr_d), .bg_q(bg_d), .spr_busy(spr_busy), .bg_busy(bg_busy),
	.ld_we(ld_bg), .ld_a(ld_b[16:0]), .ld_d(ld_d),
	.rom_req(spr_req), .rom_a(spr_addr), .rom_ack(spr_ack), .rom_we(spr_we), .rom_n(spr_n), .rom_q(spr_q),
	.irq(mint), .vblnk_n(vblnk_n), .hblnk_n(hblnk_n), .frame(frame),
	.ce_pix(ce_pix), .r(r), .g(g), .b(b), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .field(field)
);
reg hb_old;
always @(posedge clk) hb_old <= hblnk_n;
assign line = hb_old & ~hblnk_n;

always @(posedge clk) begin
	ipl <= ptm_irq ? 3'd2 : mint ? 3'd1 : 3'd0;
	if (as) cpu_di <=
		cs_rom ? rom_q :
		cs_ram ? ram_q :
		cs_spr ? {8'hFF, spr_d} :
		cs_bg  ? {8'hFF, bg_d} :
		cs_ptm ? {ptm_r, 8'hFF} :
		cs_in0 ? in0 :
		cs_in1 ? {by, bx, 8'hFF} :
		cs_dsw ? {8'hFF, dsw} : 16'hFFFF;
end

// ------------------------------------------------------------------ sound
generate if (SOUND) begin : on
sound_board snd
(
	.clk(clk), .rst(cpu_rst | ~ctl[10]), .run(run), .data(ctl[7:0]), .strobe(ctl[8]), .cb2(ctl[9]),
	.rom_req(snd_req), .rom_a(snd_addr), .rom_d(snd_q), .audio(audio)
);
end else begin : off assign snd_req = 0; assign snd_addr = 0; assign audio = 0; end endgenerate

`ifdef SIMLOG
reg as_o;
reg [7:0] w;
reg s_o;
always @(posedge clk) begin
	as_o <= ~asn; dbg_as <= as_o & asn;
	if (~asn) begin dbg_a <= {iack, a[22:0]}; dbg_rw <= rwn; dbg_d <= rwn ? cpu_di : cpu_do; end
	if (phi1) w <= asn ? 8'd0 : w + 1'd1;
	if (~asn) dbg_w <= w;
	s_o <= wr & cs_ctl; dbg_snd <= s_o; dbg_ctl <= ctl;
end
`endif

endmodule

// Two ports that both read and write
module nvmem
(
	input             clk,
	input      [12:0] a_addr, input [7:0] a_din, input a_we, output reg [7:0] a_dout,
	input      [12:0] b_addr, input [7:0] b_din, input b_we, output reg [7:0] b_dout
);
reg [7:0] mem[0:8191];
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end else a_dout <= mem[a_addr];
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_dout <= b_din; end else b_dout <= mem[b_addr];
endmodule
