//============================================================================
//  Taito Space Cyclone (1980)
//
//  Z80 at 2.5 MHz for the game, a bitmap of 256 x 224 dots with three planes,
//  one large sprite, moving stars and an MB14241 shifter. A second Z80 at
//  2.5 MHz plays music on a DAC and feeds a one bit speech decoder. Two
//  SN76477 make the other sounds.
//
//  clk is 39.948 MHz: 4 times the crystal, 8 times the dot clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             m_clk,        // clk, but only when m_step (s_step) is high, or in reset
	input             s_clk,
	output            m_step_o,
	output            s_step_o,
`endif
	input             reset,
	input             pause,
	input             as_mame,      // simulation only: clocks of MAME, no picture turn for player 2

	// 0000 main program (12 KB)  3000 sound program (8 KB)
	// 5000 pictures and colours (4 KB), see video.sv
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] in0,
	input       [7:0] in1,

	input             osd_flip,
	input             effects_on,
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input       [1:0] shorter,      // picture, see video_timing.sv

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

// To be faster the simulation has half the clocks: div is even there, and the
// processors only get the clocks they use.
`ifdef FULL_CLOCK
localparam [3:0] STEP = 4'd1;                                  // simulation of the shorter picture
localparam [25:0] HZ_BOARD = 26'd39948000, HZ_MAME = 26'd40000000;
`elsif VERILATOR
localparam [3:0] STEP = 4'd2;
localparam [25:0] HZ_BOARD = 26'd19974000, HZ_MAME = 26'd20000000;
`else
localparam [3:0] STEP = 4'd1;
localparam [25:0] HZ_BOARD = 26'd39948000, HZ_MAME = 26'd40000000;
wire m_clk = clk, s_clk = clk;
`endif
localparam [3:0] LAST = 4'd0 - STEP;

reg [3:0] div = 0;
always @(posedge clk) div <= div + STEP;
wire ce = (div[2:0] == LAST[2:0]);

wire [8:0] h, v;                // of the board, for the game
wire [7:0] x;                   // dot of the picture
wire       hb, vb, hs, vs;
video_timing #(.STEP(STEP)) timing
(
	.clk(clk), .ce(ce), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter),
	.h(h), .v(v), .ce_pix(ce_pix), .x(x), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
wire vbl_start = ce && (h == 9'd319) && (v == 9'd223);

// main CPU: crystal / 4. T80pa steps half a clock at a time
// A pause begins and ends where a picture ends. So it lasts whole pictures, and for the
// processors nothing has happened: no interrupt is lost or added.
reg run = 0;
always @(posedge clk) if (vbl_start | reset) run <= ~pause;
wire game_vbl = vbl_start & run;
wire m_cen_p = run & (div == LAST);
wire m_cen_n = run & (div == {1'b0, LAST[2:0]});

// the sound board has its own crystal, 5 MHz, and the speech clock is 14.4 kHz
wire [25:0] clk_hz = as_mame ? HZ_MAME : HZ_BOARD;
reg  [25:0] s_acc = 0, b_acc = 0, a_acc = 0;
reg         s_half = 0, b_clk = 0, s_step = 0, b_step = 0, a_tick = 0;
wire [25:0] s_next = s_acc + 26'd5000000;
wire [25:0] b_next = b_acc + 26'd28800;
wire [25:0] a_next = a_acc + 26'd48000;
always @(posedge clk) begin
	{s_step, b_step, a_tick} <= 0;
	if (run) begin
		s_acc <= s_next; b_acc <= b_next; a_acc <= a_next;
		if (s_next >= clk_hz) begin s_acc <= s_next - clk_hz; s_step <= 1; s_half <= ~s_half; end
		if (b_next >= clk_hz) begin b_acc <= b_next - clk_hz; b_step <= 1; b_clk  <= ~b_clk;  end
		if (a_next >= clk_hz) begin a_acc <= a_next - clk_hz; a_tick <= 1; end
	end
end
`ifdef VERILATOR
assign m_step_o = m_cen_p | m_cen_n | ~rst_n;
assign s_step_o = s_step | ~rst_n;
`endif
wire s_cen_p = s_step &  s_half;
wire s_cen_n = s_step & ~s_half;
wire b_rise  = b_step &  b_clk;
wire b_fall  = b_step & ~b_clk;

reg [5:0] rst_cnt = 0;
wire      rst_n = &rst_cnt;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (ce && !rst_n) rst_cnt <= rst_cnt + 1'd1;
end

// ---------------------------------------------------------------- processors

wire [15:0] ma, sa;
wire  [7:0] mdo, sdo;
reg   [7:0] mdi, sdi;
wire        m_m1_n, m_mreq_n, m_iorq_n, m_wr_n;
wire        s_m1_n, s_mreq_n, s_iorq_n, s_wr_n;
reg         m_int = 0, s_int = 0;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(m_clk), .CEN_p(m_cen_p), .CEN_n(m_cen_n),
	.WAIT_n(1'b1), .INT_n(~m_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(s_clk), .CEN_p(s_cen_p), .CEN_n(s_cen_n),
	.WAIT_n(1'b1), .INT_n(~s_int), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(s_m1_n), .MREQ_n(s_mreq_n), .IORQ_n(s_iorq_n), .RD_n(), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire mwr_now = ~m_mreq_n & ~m_wr_n;
wire iow_now = ~m_iorq_n & ~m_wr_n;
wire swr_now = ~s_mreq_n & ~s_wr_n;
reg  mwr_old = 0, iow_old = 0, swr_old = 0;
always @(posedge clk) {mwr_old, iow_old, swr_old} <= {mwr_now, iow_now, swr_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;
wire swr = swr_now & ~swr_old;

wire m_inta = ~m_m1_n & ~m_iorq_n;
wire s_inta = ~s_m1_n & ~s_iorq_n;

// ---------------------------------------------------------------- ports of the main CPU

reg  [7:0] ctrl;            // 03: 0 game runs, 1 coin lockout, 2 changes in the demo, 3 player 2
reg  [7:0] spr_x, spr_y, spr_colour, spr_code, scroll, sfx;
reg  [7:0] mask1, mask2;    // 40 and 80: colours for the left and right half of a byte
reg [14:0] shift;           // MB14241
reg  [2:0] shift_n;
reg  [7:0] command;         // to the sound board
reg        hit, hit_now;    // the sprite touched a white dot
reg  [5:0] frame;

wire touch;
always @(posedge clk) begin
	if (iow) case (ma[7:0])
		8'h00: shift_n    <= ~mdo[2:0];
		8'h01: shift      <= {mdo, shift[14:8]};
		8'h03: ctrl       <= mdo;
		8'h04: spr_x      <= mdo;
		8'h05: spr_y      <= mdo;
		8'h08: spr_colour <= mdo;
		8'h09: spr_code   <= mdo;
		8'h0A: scroll     <= mdo;
		8'h0E: sfx        <= mdo;
		8'h0F: command    <= mdo;
		8'h40: mask1      <= mdo;
		8'h80: mask2      <= mdo;
		default: ;          // 06 is the watchdog
	endcase
	if (swr && sa[15:12] == 4'h3 && sa[2:0] == 3'd1) command <= 0;

	if (run && ce_pix && !hb && !vb && touch) hit_now <= 1;
	if (game_vbl) begin
		hit     <= hit_now;
		hit_now <= 0;
		frame   <= frame + 1'd1;
	end

	// RST 10 at the end of the picture
	if (m_inta)    m_int <= 0;
	if (game_vbl)  m_int <= 1;
	if (s_inta)    s_int <= 0;
	if (b_rise)    s_int <= 1;

	if (!rst_n) begin
		ctrl <= 0; spr_x <= 0; spr_y <= 0; spr_colour <= 0; spr_code <= 0; scroll <= 0; sfx <= 0;
		mask1 <= 0; mask2 <= 0; shift <= 0; shift_n <= 0; command <= 0; hit <= 0; hit_now <= 0;
		frame <= 0; m_int <= 0; s_int <= 0;
	end
end

wire [14:0] shifted = shift >> shift_n;

// ---------------------------------------------------------------- memory of the main CPU

wire [15:0] va       = ma - 16'h4400;
wire        sel_ram  = (ma[15:10] == 6'b010000);                // 4000-43FF
wire        sel_vram = (ma[15:13] == 3'b010) & ~sel_ram;        // 4400-5FFF
wire  [7:0] mrom_q, ram_q, srom_q, sram_q;
wire [23:0] cpu_vq, vid_q;
wire [12:0] vid_a;

// a dot that is set gets the colour of its pair of bits, a dot that is not set gets black
wire  [7:0] off0 = {{2{mask1[4]}}, {2{mask1[0]}}, {2{mask2[4]}}, {2{mask2[0]}}};
wire  [7:0] off1 = {{2{mask1[5]}}, {2{mask1[1]}}, {2{mask2[5]}}, {2{mask2[1]}}};
wire  [7:0] off2 = {{2{mask1[6]}}, {2{mask1[2]}}, {2{mask2[6]}}, {2{mask2[2]}}};

dpram #(.AW(14), .SIZE('h3000)) main_rom
(
	.clk(clk),
	.a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr < 15'h3000)), .a_dout(),
	.b_addr(ma[13:0]), .b_dout(mrom_q)
);
dpram #(10) main_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_ram), .a_dout(ram_q), .b_addr(10'd0), .b_dout());
dpram #(.AW(13), .DW(24), .SIZE('h1C00)) vram
(
	.clk(clk),
	.a_addr(va[12:0]), .a_din({mdo & ~off2, mdo & ~off1, mdo & ~off0}), .a_we(mwr & sel_vram), .a_dout(cpu_vq),
	.b_addr(vid_a), .b_dout(vid_q)
);

wire coin = in0[4] & ~ctrl[1];
always @(posedge clk) begin
	if (m_inta)         mdi <= 8'hD7;
	else if (!m_iorq_n) case (ma[7:0])
		8'h00:   mdi <= shifted[7:0];
		8'h01:   mdi <= {in0[7:5], coin, in0[3:0]};
		8'h02:   mdi <= {in1[7:1], hit};
		8'h03:   mdi <= dsw;
		default: mdi <= 8'h00;
	endcase
	else if (ma < 16'h3000) mdi <= mrom_q;
	else if (sel_ram)       mdi <= ram_q;
	else if (sel_vram)      mdi <= cpu_vq[7:0] | cpu_vq[15:8] | cpu_vq[23:16];
	else                    mdi <= 8'h00;
end

// ---------------------------------------------------------------- picture

// The program sets bit 3 for player 2 in any cabinet, so the board has to
// combine it with the Cabinet switch.
wire       turn = ctrl[3] & ~dsw[2] & ~as_mame;
wire [2:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .flip(turn ^ osd_flip), .h(x), .v(v), .frame(frame),
	.spr_x(spr_x), .spr_y(spr_y), .spr_colour(spr_colour[1:0]), .spr_code(spr_code[2:0]), .scroll(scroll),
	.vram_a(vid_a), .vram_q(vid_q),
	.rom_wr(rom_wr & (rom_addr[14:12] == 3'd5)), .rom_addr(rom_addr[11:0]), .rom_data(rom_data),
	.rgb(colour), .touch(touch)
);

reg hb1, vb1, hs1, vs1;
always @(posedge clk) if (ce_pix) begin
	{hb1, vb1, hs1, vs1} <= {hb, vb, hs, vs};
	rgb    <= (hb1 | vb1) ? 24'd0 : {{8{colour[2]}}, {8{colour[1]}}, {8{colour[0]}}};
	hblank <= hb1;
	vblank <= vb1;
	hsync  <= hs1;
	vsync  <= vs1;
end

// ---------------------------------------------------------------- sound board

wire [14:0] sp_addr = rom_addr - 15'h3000;
dpram #(13) sound_rom
(
	.clk(clk),
	.a_addr(sp_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr >= 15'h3000) & (rom_addr < 15'h5000)), .a_dout(),
	.b_addr(sa[12:0]), .b_dout(srom_q)
);
dpram #(10) sound_ram (.clk(clk), .a_addr(sa[9:0]), .a_din(sdo), .a_we(swr & (sa[15:10] == 6'b001000)), .a_dout(sram_q), .b_addr(10'd0), .b_dout());

always @(posedge clk) begin
	if (!s_iorq_n)                  sdi <= 8'hFF;
	else if (sa[15:13] == 0)        sdi <= srom_q;
	else if (sa[15:10] == 6'h08)    sdi <= sram_q;
	else if (sa == 16'h3000)        sdi <= command;
	else                            sdi <= 8'h00;
end

reg [7:0] dac, speech;
reg       fz_n, bit_q;
always @(posedge clk) begin
	if (b_rise) begin
		bit_q  <= speech[7];
		speech <= {speech[6:0], 1'b0};
	end
	if (swr && sa[15:12] == 4'h3) case (sa[2:0])
		3'd0: dac    <= sdo;
		3'd2: speech <= sdo;
		3'd3: fz_n   <= ~sdo[1];
		default: ;
	endcase
	if (!rst_n) begin
		dac <= 8'h80; speech <= 0; fz_n <= 1; bit_q <= 0;
	end
end

wire signed [15:0] voice, fx;
hc55516 cvsd
(
	.clk(clk), .reset(~rst_n), .rise(b_rise), .fall(b_fall), .din(b_rise ? speech[7] : bit_q), .fz_n(fz_n), .sound(voice)
);
effects effects (.clk(clk), .reset(~rst_n), .tick(a_tick), .port(sfx), .sound(fx));

// DAC and speech have the levels of MAME (1 to 4), all of it 1.8 times louder
wire signed  [8:0] dac_s = $signed({1'b0, dac}) - 9'sd128;
reg  signed [25:0] mix;
reg  signed [35:0] level;
wire signed [17:0] ac = $signed(mix[25:8]) - $signed(level[33:16]);
always @(posedge clk) begin
	mix <= dac_s * 26'sd11796 + voice * 26'sd184 + (effects_on ? $signed({{2{fx[15]}}, fx, 8'd0}) : 26'sd0);
	if (a_tick) begin
		// coupling capacitor: 7 Hz high pass
		level <= level + ($signed({{18{ac[17]}}, ac}) <<< 6);
		audio <= (ac > 18'sd32767) ? 16'sd32767 : (ac < -18'sd32768) ? 16'sh8000 : ac[15:0];
	end
	if (!rst_n) begin level <= 0; audio <= 0; end
end

endmodule
