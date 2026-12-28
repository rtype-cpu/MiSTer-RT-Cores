//
// Galaxy Gunners (Electronic Devices, 1989): 8088 at 8 MHz, sprite hardware, V20 at 7.9955 MHz
// with a YM2151 at 3 MHz for the sound.
//
module galaxygn (
	input             clk,          // 48 MHz
	input             reset,
	input             pause,

	input       [7:0] p1, p2,       // active low: button 2, button 1, right, left, down, up, start, coin
	input       [7:0] dsw1, dsw2,

	input             long_frame, flip,
	input       [3:0] h_adj, v_adj,

	// sound program
	input             snd_we,
	input      [15:0] snd_wa,
	input       [7:0] snd_wd,

	// SDRAM
	output            rom_req,
	output     [16:0] rom_addr,
	input      [15:0] rom_q,
	input             rom_ok,
	output            gfx_req,
	output     [17:0] gfx_addr,
	input             gfx_ack,
	input      [95:0] gfx_q,
	input             gfx_ok,

	output            ce_pix,
	output     [14:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio
);

// A pause begins and ends with a picture. The game then loses whole pictures only, and goes on as if nothing had been:
// all clocks repeat within one picture.
wire vbl_start;
reg  stop = 0;
always @(posedge clk) if (reset) stop <= 0; else if (vbl_start) stop <= pause;

//-------------------------------------------------------------------------------- Clocks
reg  [2:0] div6 = 0;
reg  [4:0] div16 = 0;
reg  [4:0] frac = 0;
reg        ce8 = 0, ces = 0, cey = 0, cey2 = 0;
always @(posedge clk) begin
	div6  <= div6 == 3'd5 ? 3'd0 : div6 + 1'd1;
	ce8   <= div6 == 3'd5;
	div16 <= div16 + 1'd1;
	cey   <= div16[3:0] == 4'd15 & ~stop;
	cey2  <= div16 == 5'd31 & ~stop;
	// 10 MHz. The board has a V20 at 7.9955 MHz, which needs fewer clocks than this 8088: with 10 MHz the
	// interrupt of the YM2151 is served in the same time, and with it the tempo of the music.
	frac  <= frac >= 5'd19 ? frac - 5'd19 : frac + 5'd5;
	ces   <= frac >= 5'd19 & ~stop;
end
assign ce_pix = ce8;

//-------------------------------------------------------------------------------- Main processor
wire [19:0] a;
wire  [7:0] dout;
wire        rd, wr, t1, t3;
reg         ce_d;
reg   [1:0] nmi_cnt = 0;
reg         nmi_en = 0;             // bit 3 of 53000

wire s_ram  = a[19:15] == 5'd0;
wire s_rom  = a[19:16] == 4'h1 | a[19:16] == 4'h2 | a[19:16] == 4'h7 | a[19:16] == 4'hF;
wire s_pal  = a[19:9] == 11'b0101_0010_000;
wire s_reg  = a[19:2] == 18'h14C00;
wire s_spr  = a[19:14] == 6'b0101_01 & a[13:0] < 14'h2800;
wire s_spr2 = a[19:16] == 4'h6;

// for the comparison with MAME only: 16 MHz
reg [1:0] d3 = 0; always @(posedge clk) d3 <= d3 == 2 ? 2'd0 : d3 + 1'd1;
wire cef = d3 == 2;
wire ce_main = cef & ~stop & ~(t3 & s_rom & ~rom_ok);
wire late_rom /* verilator public_flat_rd */ = cef & t3 & s_rom & ~rom_ok;
wire we = wr & ce_main;

assign rom_req  = ce_d & t1 & s_rom;
assign rom_addr = {a[17] & a[16] | a[19], a[17] & ~a[16], a[15:1]};   // 10000, 20000, 70000

wire [7:0] q_ram, q_pal, q_spr, q_spr2;
dpram #(15) ram (.clk, .we_a(we & s_ram), .addr_a(a[14:0]), .d_a(dout), .q_a(q_ram), .addr_b(15'd0), .q_b());

wire [7:0] din = s_rom  ? (a[0] ? rom_q[15:8] : rom_q[7:0]) :
                 s_ram  ? q_ram :
                 s_spr2 ? q_spr2 :
                 s_spr  ? q_spr :
                 s_pal  ? q_pal :
                 s_reg  ? (a[1] ? (a[0] ? dsw2 : dsw1) : (a[0] ? p2 : p1)) : 8'h00;

reg [7:0] latch;
reg [1:0] snmi_cnt = 0;
always @(posedge clk) begin
	ce_d <= ce_main;
	if (ce_main & nmi_cnt != 0) nmi_cnt <= nmi_cnt - 1'd1;
	if (vbl_start & nmi_en) nmi_cnt <= 2'd3;
	if (ces & snmi_cnt != 0) snmi_cnt <= snmi_cnt - 1'd1;
	if (we & s_reg & a[1:0] == 2'd0) nmi_en <= dout[3];
	if (we & s_reg & a[1:0] == 2'd2) begin latch <= dout; snmi_cnt <= 2'd3; end
	if (reset) begin nmi_en <= 0; nmi_cnt <= 0; snmi_cnt <= 0; latch <= 0; end
end

wire mce = reset ? cef : ce_main;
`ifdef VERILATOR
// the same with a stopped clock, for a faster simulation
reg  g1, g2, g3;
always @(negedge clk) begin g1 <= mce; g2 <= ces; g3 <= cey | reset; end
wire mclk = clk & g1, sclk = clk & g2, yclk = clk & g3;
`else
wire mclk = clk, sclk = clk, yclk = clk;
`endif
cpu8088 cpu (.clk(mclk), .ce(mce), .reset_n(~reset), .addr(a), .din, .dout, .rd, .wr, .io(), .inta(), .t1, .t3, .intr(1'b0), .nmi(nmi_cnt != 0));

//-------------------------------------------------------------------------------- Picture
wire busy_copy, late;
video video (
	.clk, .ce_pix, .long_frame, .flip, .h_adj, .v_adj,
	.cpu_a(a[16:0]), .cpu_d(dout), .we_pal(we & s_pal), .we_spr(we & s_spr), .we_spr2(we & s_spr2), .q_pal, .q_spr, .q_spr2,
	.gfx_req, .gfx_addr, .gfx_ack, .gfx_q, .gfx_ok,
	.vbl_start, .busy_copy, .late, .rgb, .hblank, .vblank, .hsync, .vsync
);
wire torn /* verilator public_flat_rd */ = busy_copy & we & (s_pal | s_spr | s_spr2);

//-------------------------------------------------------------------------------- Sound
wire [19:0] sa;
wire  [7:0] sdout, sq_ram, sq_rom, ym_q;
wire        swr, sio, sinta, ym_irq_n;
wire        ss_ram = sa[19:13] == 7'd0;
wire        ss_rom = &sa[19:18];
wire        ss_ym  = sa[15:1] == 15'h080;
wire  [7:0] sdin = sinta ? 8'h20 :
                   sio   ? (sa[15:0] == 16'h0080 ? latch : ss_ym ? ym_q : 8'h00) :
                   ss_ram ? sq_ram : ss_rom ? sq_rom : 8'h00;
wire        ym_we /* verilator public_flat_rd */ = swr & ces & sio & ss_ym;

dpram #(13) sram (.clk, .we_a(swr & ces & ~sio & ss_ram), .addr_a(sa[12:0]), .d_a(sdout), .q_a(sq_ram), .addr_b(13'd0), .q_b());
sdpram #(16) srom (.clk, .we(snd_we), .waddr(snd_wa), .d(snd_wd), .raddr(sa[15:0]), .q(sq_rom));

cpu8088 scpu (.clk(sclk), .ce(ces), .reset_n(~reset), .addr(sa), .din(sdin), .dout(sdout), .rd(), .wr(swr), .io(sio), .inta(sinta), .t1(), .t3(), .intr(~ym_irq_n), .nmi(snmi_cnt != 0));

// the YM2151 has a slower clock: a write stays until its next one
reg       ym_wr = 0, ym_a0;
reg [7:0] ym_d;
always @(posedge clk) begin
	if (cey2) ym_wr <= 0;
	if (ym_we) begin ym_wr <= 1; ym_a0 <= sa[0]; ym_d <= sdout; end
end

wire signed [15:0] left, right;
jt51 ym (.rst(reset), .clk(yclk), .cen(cey), .cen_p1(cey2), .cs_n(~ym_wr), .wr_n(1'b0), .a0(ym_a0), .din(ym_d), .dout(ym_q),
	.ct1(), .ct2(), .irq_n(ym_irq_n), .sample(), .left(), .right(), .xleft(left), .xright(right));

// both channels go to one speaker, as loud as in MAME
reg signed [16:0] mix;
always @(posedge clk) mix <= left + right;
assign audio = mix[16] == mix[15] ? mix[15:0] : {mix[16], {15{~mix[16]}}};

endmodule
