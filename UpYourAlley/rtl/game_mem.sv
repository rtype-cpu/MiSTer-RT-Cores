//
// The board with its memories, clock enables, loading, sound mixer and the second picture generator.
// Order of the ROM file: master 1C000, slave 1C000, characters 3 x 4000, background map 8 x 4000,
// 93C46 80, battery RAM 4000. clk = 4 x 14.31818 MHz.
//
module game_mem
(
	input             clk, reset, pause, as_mame,
	input             locked,       // PLL
	input             load,         // while the ROMs are sent

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,
	input             nv_wr,        // saved: battery RAM, then 93C46
	input      [14:0] nv_addr,
	input       [7:0] nv_data,
	output      [7:0] nv_q,
	output            nv_changed,

	input       [3:0] button,
	input             start1, start2, coin1, coin2, service,
	input       [7:0] stick_y, stick_x,
	output            px_end,

	input             original, flip,
	input       [1:0] narrow,
	input signed [3:0] h_adj, v_adj,
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio,

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   CLOCK ENABLES   ////////////////////

reg [2:0] div = 0; reg [1:0] ad = 0; reg [6:0] ca = 0;
reg       pix_ce = 0, ay_ce = 0, cpu_ce = 0;
always @(posedge clk) begin
	div <= div + 1'd1; pix_ce <= &div;
	if (&div) ad <= ad + 1'd1;
	ay_ce <= &div & &ad;                                // 14.318 / 8
	cpu_ce <= ca >= 7'd94;                              // 6 MHz = 11/105 of clk
	ca <= ca >= 7'd94 ? ca - 7'd94 : ca + 7'd11;
end
assign ce_pix = pix_ce;

////////////////////   LOADING, SDRAM   ////////////////////

wire        ready, wr_ack;
reg         wr_req = 0; reg [18:0] wr_a; reg [7:0] wr_d;
assign rom_wait = wr_req | ~ready;
always @(posedge clk) begin
	if (wr_ack) wr_req <= 0;
	if (rom_wr & rom_addr < 19'h64000) begin wr_req <= 1; wr_a <= rom_addr; wr_d <= rom_data; end
end
wire        nv_def = rom_wr & rom_addr >= 19'h64000 & rom_addr < 19'h68080;
wire [14:0] nv_da  = rom_addr[14:0] - (rom_addr < 19'h64080 ? 15'h0000 : 15'h4080);     // 93C46 first: 4000-407F

wire [16:0] ma, sa, ta;
wire        mr, sr, treq, mreq, sreq, mok, sok, mgot, sgot;
wire  [7:0] mq, sq, tq;
wire [15:0] mw, sw;
wire [16:1] mt, st;
wire [18:0] sfull = {2'd0, sa} + 19'h1C000;
wire        mem_init, mem_again;
mem_start start (.clk(clk), .locked(locked), .load(load), .init(mem_init), .again(mem_again));
sdram sdram
(
	.clk(clk), .init(mem_init), .again(mem_again), .ready(ready),
	.map_req(treq), .map_a({2'd0, ta} + 19'h44000), .map_q(tq),
	.m_req(mreq), .m_a({2'd0, ma[16:1]}), .m_q(mw), .m_ok(mgot), .m_t(mt),
	.s_req(sreq), .s_a(sfull[18:1]), .s_q(sw), .s_ok(sgot), .s_t(st),
	.wr_req(wr_req), .wr_a(wr_a), .wr_d(wr_d), .wr_ack(wr_ack), .*
);
rom_word mword (.clk(clk), .reset(rom_wr), .rd(mr), .a(ma), .q(mq), .ok(mok), .req(mreq), .got(mgot), .t(mt), .d(mw));
rom_word sword (.clk(clk), .reset(rom_wr), .rd(sr), .a(sa), .q(sq), .ok(sok), .req(sreq), .got(sgot), .t(st - 16'hE000), .d(sw));

////////////////////   BOARD   ////////////////////

wire       px_we;
wire [8:0] px_x;
wire [7:0] px_y, px_c, dac0, dac1;
wire [9:0] ay;
upyoural #(2) board
(
	.clk(clk), .reset(reset), .pause(pause), .pix_ce(pix_ce), .cpu_ce(cpu_ce), .cpu_ce2(cpu_ce), .ay_ce(ay_ce), .ms_ce(pix_ce), .as_mame(as_mame),
	.m_rom_a(ma), .m_rom_rd(mr), .m_rom_q(mq), .m_rom_ok(mok), .s_rom_a(sa), .s_rom_rd(sr), .s_rom_q(sq), .s_rom_ok(sok),
	.map_a(ta), .map_req(treq), .map_q(tq),
	.gfx_we(rom_wr & rom_addr >= 19'h38000 & rom_addr < 19'h44000), .gfx_wa(rom_addr[15:0] - 16'h8000), .gfx_wd(rom_data),
	.nv_a(nv_def ? nv_da : nv_addr), .nv_d(nv_def ? rom_data : nv_data), .nv_we(nv_def | nv_wr), .nv_q(nv_q), .nv_changed(nv_changed),
	.button(button), .start1(start1), .start2(start2), .coin1(coin1), .coin2(coin2), .service(service), .stick_y(stick_y), .stick_x(stick_x),
	.px_we(px_we), .px_x(px_x), .px_y(px_y), .px_c(px_c), .px_end(px_end),
	.snd_ay(ay), .snd_dac0(dac0), .snd_dac1(dac1)
);

////////////////////   PICTURE   ////////////////////

wire [7:0] c;
retime retime
(
	.clk(clk), .ce(pix_ce), .px_we(px_we), .px_x(px_x), .px_y(px_y), .px_c(px_c), .px_end(px_end),
	.original(original), .flip(flip), .narrow(narrow), .h_adj(h_adj), .v_adj(v_adj),
	.c(c), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
// 220, 470, 1000 ohm for red and green, 220 and 470 for blue
function [7:0] lev(input [2:0] v);
	lev = (v[2] ? 8'd151 : 8'd0) + (v[1] ? 8'd71 : 8'd0) + (v[0] ? 8'd33 : 8'd0);
endfunction
assign rgb = {lev(c[2:0]), lev(c[5:3]), (c[7] ? 8'd168 : 8'd0) + (c[6] ? 8'd79 : 8'd0)};

////////////////////   SOUND   ////////////////////

// The chip and both converters come together through equal resistors; the capacitor behind them
// takes the constant part away.
reg         [16:0] sum;
reg signed  [35:0] low = 0;
wire signed [17:0] ac = $signed({1'b0, sum}) - $signed(low[35:18]);
always @(posedge clk) begin
	sum <= {2'd0, ay, 5'd0} + {2'd0, dac0, 7'd0} + {2'd0, dac1, 7'd0};
	if (pix_ce & ad[0]) low <= low + ac;                // 2 Hz
	audio <= ac > 18'sd65535 ? 16'h7FFF : ac < -18'sd65536 ? 16'h8000 : ac[16:1];
end
endmodule
