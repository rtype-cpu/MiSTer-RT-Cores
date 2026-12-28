//============================================================================
//  Bandit (Data East, 1989, never sold), boards DE-0289-2 and DE-0293-1
//
//  68000 at 10 MHz, dots at 6 MHz, 6502 and YM2203 at 1.5 MHz, YM3812 at 3 MHz,
//  MSM6295 at 1 MHz. The clock is 48 MHz, eight times the dots.
//  The board's 8751 is left out: the program never talks to it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module bandit_board
(
	input             steady,      // the clock is steady
	input             clk,
	input             reset,
	input             loading,     // ROMs may be written, the processors stay in reset
	input             pause,
	input             mame,        // simulation: layer order and timing as in MAME

	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input      [15:0] dsw,
	input      [15:0] in_p,        // 30C000, 0 = pressed
	input       [6:0] in_sys,      // 30C002, 0 = pressed
	input      [11:0] tx0, ty0, tx1, ty1,
	output            ball0_x_clr, ball0_y_clr, ball1_x_clr, ball1_y_clr,
	output reg  [1:0] coin_block = 0,

	input       [3:0] h_adj, v_adj,

	output            vbl_tick,
	output            game_tick,   // not in a pause
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output signed [15:0] audio,

	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	inout      [15:0] SDRAM_DQ,
	output            SDRAM_DQML, SDRAM_DQMH,
	output            SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   ROM IMAGE   ////////////////////

// 000000 program, 060000 samples, 070000 sound program, 078000 priority PROM,
// 080000 text, 0A0000 layer 2, 0E0000 layer 1, 120000 sprites, 1A0000 end.
// SDRAM: 000000 program, 060000 samples, 200000 text, 280000 layer 1, 300000 layer 2,
// 380000 sprites, the 16 dots of a row together in 8 bytes, one byte for each plane.
wire        wr_snd  = rom_wr & (rom_addr[20:15] == 6'h0E);
wire        in_prom = (rom_addr[20:15] == 6'h0F);                 // 1024 bytes, the rest is empty
wire        wr_prom = rom_wr & in_prom & (rom_addr[14:10] == 0);
wire        wr_ext  = rom_wr & ~wr_snd & ~in_prom & (rom_addr < 21'h1A0000);
wire [20:0] e2 = rom_addr - 21'h0A0000, e1 = rom_addr - 21'h0E0000, es = rom_addr - 21'h120000;

reg         m_wr = 0;
reg  [21:0] m_addr;
reg   [7:0] m_data;
wire        ready, m_gnt;
wire        rst = reset | loading | ~ready;
assign rom_wait = m_wr | ~ready;
// quarter of the ROMs -> bit of the dot's number
function [1:0] plane_t(input [1:0] n); case (n) 2'd0: plane_t = 2'd3; 2'd1: plane_t = 2'd1; 2'd2: plane_t = 2'd2; default: plane_t = 2'd0; endcase endfunction
function [1:0] plane(input [1:0] n);   case (n) 2'd0: plane = 2'd1;   2'd1: plane = 2'd3;   2'd2: plane = 2'd0;   default: plane = 2'd2;   endcase endfunction
always @(posedge clk) begin
	if (m_gnt) m_wr <= 0;
	if (wr_ext) begin
		m_wr   <= 1;
		m_data <= rom_data;
		if (rom_addr < 21'h070000)      m_addr <= {1'b0, rom_addr};
		else if (rom_addr < 21'h0A0000) m_addr <= {5'b10000, rom_addr[14:0], plane_t(rom_addr[16:15])};
		else if (rom_addr < 21'h0E0000) m_addr <= {4'b1100, e2[15:5], e2[3:0], plane(e2[17:16]), ~e2[4]};
		else if (rom_addr < 21'h120000) m_addr <= {4'b1010, e1[15:5], e1[3:0], plane(e1[17:16]), ~e1[4]};
		else                            m_addr <= {3'b111,  es[16:5], es[3:0], plane(es[18:17]), ~es[4]};
	end
end

////////////////////   SDRAM   ////////////////////

wire  [2:0] sphase;
wire [63:0] sq;
wire [15:0] sq0;
wire        sq_ok, sq0_ok;
wire        step = (sphase == 3'd6);
wire  [3:0] v_req, v_gnt, v_ok;
wire [21:3] v_addr[0:3];
wire        c_req, o_req;
wire [18:1] c_addr;
wire [17:3] o_addr;
reg   [5:0] rcnt = 0;
reg         r_due = 0, o_run = 0;
localparam [2:0] W_NONE = 7, W_CPU = 4, W_OKI = 5;       // 0-3 picture
reg   [2:0] who, own1 = W_NONE, own2 = W_NONE;
reg  [21:0] s_addr;
reg         v_turn = 0;                                  // every second turn at least is the tile layers'
always @* begin
	who = W_NONE; s_addr = m_addr;
	if (~m_wr) begin
		if (c_req)                begin who = W_CPU; s_addr = {3'b000, c_addr, 1'b0}; end
		else if (r_due)           who = W_NONE;
		else if (o_req & ~o_run)  begin who = W_OKI; s_addr = {6'b000110, o_addr[15:3], 3'd0}; end
		else if (v_req[0])        begin who = 3'd0; s_addr = {v_addr[0], 3'd0}; end
		else if (v_req[1])        begin who = 3'd1; s_addr = {v_addr[1], 3'd0}; end
		else if (v_req[2])        begin who = 3'd2; s_addr = {v_addr[2], 3'd0}; end
		else if (v_req[3])        begin who = 3'd3; s_addr = {v_addr[3], 3'd0}; end
	end
end
wire go = step & ready;
wire w_ok = m_wr & ~r_due;         // a refresh that is due goes before the loader
assign m_gnt = go & w_ok;
wire   c_gnt = go & (who == W_CPU);
genvar i;
generate for (i = 0; i < 4; i = i + 1) begin : own
	assign v_gnt[i] = go & (who == i);
	assign v_ok[i]  = sq_ok & (own2 == i);
end endgenerate
wire o_ok = sq_ok & (own2 == W_OKI);
always @(posedge clk) begin
	if (go) begin
		rcnt <= rcnt + 1'd1;
		if (rcnt == 6'd51) begin rcnt <= 0; r_due <= 1; end               // 7.6 us
		else if ((who == W_NONE) & ~w_ok) r_due <= 0;
		own1 <= who; own2 <= own1;
		if (who == W_OKI) o_run <= 1;
	end
	if (o_ok | reset | loading) o_run <= 0;
	// a read still on its way at a reset must not be taken for the first one after it
	if (rst) begin
		if (go ? (who == W_OKI) : (own1 == W_CPU || own1 == W_OKI)) own1 <= W_NONE;
		if (go ? (own1 == W_CPU || own1 == W_OKI) : (own2 == W_CPU || own2 == W_OKI)) own2 <= W_NONE;
	end
end

sdram sdram
(
	.clk(clk), .steady(steady), .phase(sphase), .rd(who != W_NONE), .wr(w_ok), .refresh(r_due),
	.addr(s_addr), .din(m_data), .q0(sq0), .q0_ok(sq0_ok), .q(sq), .q_ok(sq_ok), .ready(ready),
	.SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQ(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

////////////////////   68000   ////////////////////

// Pause begins and ends at the start of the blanking only, so whole pictures are left
// out: everything goes on as if there had been no pause and no interrupt is lost or added.
reg hold = 0;
assign game_tick = vbl_tick & ~hold;
always @(posedge clk) if (reset | loading) hold <= 0; else if (vbl_tick) hold <= pause;

// 20 MHz = 5 / 12 of the clock, taken in turns as the two halves of 10 MHz
reg  [3:0] frac = 0;
reg        half = 0, phi1 = 0, phi2 = 0;
always @(posedge clk) begin
	phi1 <= 0; phi2 <= 0;
	if (~hold) begin
		if (frac >= 4'd7) begin
			frac <= frac - 4'd7;
			half <= ~half;
			phi1 <= ~half; phi2 <= half;
		end
		else frac <= frac + 4'd5;
	end
	if (reset | loading) begin frac <= 0; half <= 0; end
end

wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2;
wire [23:1] a;
wire [15:0] dout;
reg  [15:0] din;
reg         irq = 0;
reg   [4:0] rcount = 0;
always @(posedge clk) if (rst) rcount <= 0; else if (phi1 && ~&rcount) rcount <= rcount + 1'd1;
wire        cpu_rst = ~&rcount;
wire        iack = fc0 & fc1 & fc2 & ~asn;
wire        dtack;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(), .VMAn(), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(~dtack), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(1'b1), .IPL1n(~irq), .IPL2n(~irq), .iEdb(din), .oEdb(dout), .eab(a)
);

wire       as = ~asn & ~iack;
wire       ds = as & ~(udsn & ldsn);
reg        ds_old = 0;
always @(posedge clk) ds_old <= ds;
wire       wr = ds & ~ds_old & ~rwn;             // one clock in each access
wire [1:0] we = {wr & ~udsn, wr & ~ldsn};

// The work and sprite memories are at 318000 and again at FF8000.
wire       top    = (a[23:19] == 5'b00110) & (a[18:16] == 3'd1);     // 31xxxx
wire       high   = (a[23:16] == 8'hFF);
wire       cs_rom = (a[23:19] == 0) & (a[18:17] != 2'b11);
wire       cs_24  = (a[23:16] == 8'h24);
wire       cs_30  = (a[23:16] == 8'h30);
wire       cs_ball = cs_30 & (a[15:12] == 4'h0);
wire       cs_io  = cs_30 & (a[15:12] == 4'hC);
wire       cs_ram = (top | high) & (a[15:14] == 2'b10);
wire       cs_spr = (top | high) & (a[15:11] == 5'b11000);
wire       cs_pal = top & (a[15:11] == 5'b00000), cs_pal2 = top & (a[15:11] == 5'b01000);

// Program words. The wanted word of a burst comes first and is used at once, the
// next three words are kept. The request goes out with the address, before AS.
reg  [63:0] line;
reg  [18:3] tag;
reg         have = 0, c_run = 0, c_dt = 0, fw_ok = 0;
reg  [18:1] c_at;
reg  [15:0] fw;
wire        hit = have & (tag == a[18:3]);
wire        mine = c_run & (c_at == a[18:1]);
assign      c_req  = cs_rom & ~hit & ~c_run & ~rst;
assign      c_addr = a[18:1];
always @(posedge clk) begin
	c_dt <= c_run;
	if (c_gnt) begin c_run <= 1; c_at <= a[18:1]; fw_ok <= 0; end
	if (sq0_ok & (own1 == W_CPU)) begin fw <= sq0; fw_ok <= 1; end
	if (sq_ok & (own2 == W_CPU)) begin line <= sq; tag <= c_at[18:3]; have <= 1; c_run <= 0; end
	if (rst) begin have <= 0; c_run <= 0; end
end
wire [15:0] word = hit ? line[{a[2:1], 4'd0} +: 16] : fw_ok ? fw : sq0;

// The picture chips answer at the next edge of the 6 MHz clock after the next
// edge of the 1.5 MHz clock (main board drawing, page 7). Everything else has no waits.
wire        m2h;
reg   [1:0] ws = 0;
always @(posedge clk) begin
	if (~as | ~cs_24)            ws <= 0;
	else if (ws == 0)            begin if (phi1) ws <= 1; end
	else if (ws == 1)            begin if (m2h) ws <= 2; end
	else if (ws == 2)            begin if (ce_pix) ws <= 3; end
end
assign dtack = as & (cs_rom ? hit | (mine & c_dt) : cs_24 ? (ws == 3) | mame : 1'b1);

wire [15:0] ram_q, vid_q;
ram16 #(13) ram (.clk(clk), .a_addr(a[13:1]), .a_din(dout), .a_we(we & {2{cs_ram}}), .a_dout(ram_q), .b_addr(13'd0), .b_dout());

wire        vbl;
`ifdef VERILATOR
reg   [1:0] vbl_test = 0;                        // simulation: the blanking bit at MAME's moments
wire        vbl_in = vbl_test[1] ? vbl_test[0] : vbl;
`else
wire        vbl_in = vbl;
`endif
reg  [15:0] io_q;
always @* begin
	io_q = 16'hFFFF;
	if (cs_io) case (a[4:1])
		4'd0: io_q = in_p;
		4'd1: io_q = {8'hFF, vbl_in, in_sys};
		4'd2: io_q = dsw;
		4'd4: io_q = 16'h0000;                   // answer of the 8751
		default: ;
	endcase
	if (cs_ball) case (a[4:1])
		4'd8:  io_q = {8'hFF, tx0[7:0]};
		4'd9:  io_q = {12'hFF0, tx0[11:8]};
		4'd10: io_q = {8'hFF, ty0[7:0]};
		4'd11: io_q = {12'hFF0, ty0[11:8]};
		4'd12: io_q = {8'hFF, tx1[7:0]};
		4'd13: io_q = {12'hFF0, tx1[11:8]};
		4'd14: io_q = {8'hFF, ty1[7:0]};
		4'd15: io_q = {12'hFF0, ty1[11:8]};
		default: ;
	endcase
end
// the counters stay at 0 while their reset is written
wire ball_w = cs_ball & as & ~rwn;
assign ball0_x_clr = ball_w & (a[5:3] == 3'd0);
assign ball0_y_clr = ball_w & (a[5:3] == 3'd1);
assign ball1_x_clr = ball_w & (a[5:3] == 3'd2);
assign ball1_y_clr = ball_w & (a[5:3] == 3'd3);

always @* din = cs_rom ? {word[7:0], word[15:8]} : cs_ram ? ram_q : (cs_30) ? io_q : vid_q;

// Interrupt 6 at the start of the blanking, off with a write to 30C018.
reg  [2:0] pri = 0;
wire       io_w = we[0] & cs_io & a[4];
wire       copy = wr & cs_io & (a[4:1] == 4'd9);
wire       latch_wr = io_w & (a[3:1] == 3'd2);
always @(posedge clk) begin
	if (wr & cs_io & (a[4:1] == 4'd12)) irq <= 0;
	if (vbl_tick & ~hold) irq <= 1;
	if (io_w & (a[3:1] == 3'd0)) pri <= dout[2:0];
	if (io_w & (a[3:1] == 3'd6)) coin_block <= dout[1:0];
	if (rst) begin irq <= 0; pri <= 0; coin_block <= 0; end
end

////////////////////   PICTURE, SOUND   ////////////////////

wire late;
video video
(
	.clk(clk), .reset(rst), .mame(mame), .cpu_a(a[15:1]), .cpu_d(dout), .cs_layer(cs_24), .cs_pal(cs_pal), .cs_pal2(cs_pal2), .cs_spr(cs_spr),
	.we(we), .q(vid_q), .copy(copy), .pri(pri),
	.prom_wr(wr_prom), .prom_addr(rom_addr[9:0]), .prom_data(rom_data[3:0]), .h_adj(h_adj), .v_adj(v_adj),
	.rom_req(v_req), .rom_addr(v_addr), .rom_gnt(v_gnt), .rom_q(sq), .rom_ok(v_ok),
	.vbl_tick(vbl_tick), .m2h(m2h), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .vbl(vbl), .hsync(hsync), .vsync(vsync), .late(late)
);

sound sound
(
	.clk(clk), .reset(rst), .pause(hold), .latch_wr(latch_wr), .latch_d(dout[7:0]),
	.prg_wr(wr_snd), .prg_addr(rom_addr[14:0]), .prg_data(rom_data),
	.rom_req(o_req), .rom_addr(o_addr), .rom_q(sq), .rom_ok(o_ok), .audio(audio)
);

endmodule
