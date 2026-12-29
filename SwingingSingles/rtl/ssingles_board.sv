//============================================================================
//  Swinging Singles (Yachiyo Denki / Ent. Ent. Ltd., 1983)
//
//  Z80 at 3.5 MHz, two AY-3-8910 at 1.75 MHz, 6845 and a speech chip, all but
//  the last from one crystal of 14 MHz (as on Computer Quiz Atama no Taisou,
//  a board of the same maker).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ssingles_board
`ifdef VERILATOR
#(parameter DOT = 4)                  // clocks for each dot, half of them for speed
`else
#(parameter DOT = 8)
`endif
(
	input             clk,            // DOT x 7 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the processor does something
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	input             slow,           // the game keeps step with the monitor, 5.4 % slower than the board
	input             as_mame,        // simulation: speech always ready

	// 00000 program, 08000 speech, 10000 characters (two halves of 32 KB, one for each colour bit)
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_port,        // 1C
	input       [7:0] in_dsw0,        // 16
	input       [7:0] in_dsw1,        // 18
	input             turn,
	input       [3:0] h_adj, v_adj,

	output reg        ce_pix = 0,
	output      [4:0] pen,
	output reg        flip = 0,       // of the board: player 2 of a cocktail cabinet
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

wire [8:0] h;
wire [7:0] v;
wire       line_start;

// The game stops and goes on only at one place of the picture, behind the interrupt of the frame
reg        stop = 0;
wire       stop_here = ce_pix && v == 8'd250 && h == 9'd0;
always @(posedge clk) if (reset) stop <= 0; else if (stop_here) stop <= pause;

// Each dot is half a clock of the Z80
reg  [1:0] phase = 0;
wire       step = ce_pix & ~stop;
always @(posedge clk) if (step) phase <= phase + 1'd1;
wire cen_p = step & phase[0];
wire cen_n = step & ~phase[0];
wire ce_ay = step & (phase == 2'd3);

reg  [9:0] sdiv = 0;                                       // 7 MHz / 875 = 8 kHz
wire       ce_8k = step & (sdiv == 10'd874);
always @(posedge clk) if (step) sdiv <= ce_8k ? 10'd0 : sdiv + 1'd1;

reg  [7:0] mdi;
reg        m_nmi = 0;
reg        rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (step && phase == 2'd2) rst_n <= 1;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 0, c_n = 1, c_nmi = 1;
reg [7:0] c_mdi = 0;
wire      ph1 = step ? ~phase[0] : phase[0];
always @(posedge cpu_clk) begin c_p <= ph1; c_n <= ~ph1; c_mdi <= mdi; c_nmi <= ~m_nmi; end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n, c_nmi = ~m_nmi;
wire [7:0] c_mdi = mdi;
`endif

// ---------------------------------------------------------------- picture timing

wire       g_hblank, g_vblank;
wire [4:0] g_pen;
ssingles_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .slow(slow),
	.h(h), .v(v), .line_start(line_start), .hblank(g_hblank), .vblank(g_vblank)
);

wire [8:0] mh;
wire [7:0] mv;
ssingles_monitor monitor
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(mh), .v(mv),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// The 6845 gives its picture sync right after the last line, that is the NMI
wire picture_end = line_start & (v == 8'd223) & ~stop;

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m_mreq_n, m_iorq_n, m_wr_n, m_rd_n, m_m1_n;

T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(c_nmi), .BUSRQ_n(1'b1),
	.M1_n(m_m1_n), .MREQ_n(m_mreq_n), .IORQ_n(m_iorq_n), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~m_mreq_n & ~m_wr_n;
wire iow_now = ~m_iorq_n & ~m_wr_n;
wire ior_now = ~m_iorq_n & ~m_rd_n;
wire mrd_now = ~m_mreq_n & ~m_rd_n;
reg  mwr_old = 0, iow_old = 0, prd_old = 0;
wire sel_prot = ma[15:1] == 15'h6000;                      // C000 C001
wire prd_now  = mrd_now & sel_prot & ma[0];
always @(posedge clk) {mwr_old, iow_old, prd_old} <= {mwr_now, iow_now, prd_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;

wire sel_code = ma[15:8] == 8'h00;                         // 0000-00FF, write only
wire sel_attr = ma[15:8] == 8'h08;                         // 0800-08FF, write only
wire sel_ram  = ma[15:11] == 5'b11111;                     // F800-FFFF

// Protection: only its answers to the program are known (from MAME)
reg  [7:0] prot = 0;
always @(posedge clk) begin
	if (prd_now & ~prd_old) prot <= 8'hC4;
	if (mwr & sel_prot & ma[0]) prot <= prot ^ mdo ^ 8'h11;
	if (reset) prot <= 0;
end

wire [7:0] rom_q, ram_q, ay2_q;
always @(posedge clk) begin
	if (ior_now) case (ma[7:0])
		8'h08:   mdi <= ay2_q;
		8'h16:   mdi <= in_dsw0;
		8'h18:   mdi <= in_dsw1;
		8'h1C:   mdi <= in_port;
		default: mdi <= 8'h00;
	endcase
	else mdi <= (ma[15:13] == 3'd0 || ma[15:13] == 3'd3 || ma[15:14] == 2'b10) ? rom_q :
	            sel_ram ? ram_q :
	            (sel_prot & ~ma[0]) ? prot : 8'h00;
end

// Program ROMs: 0000, 6000, 8000, A000
wire [1:0] rom_n = ma[15:13] == 3'd0 ? 2'd0 : ma[15:13] == 3'd3 ? 2'd1 : {1'b1, ma[13]};
dpram #(15) main_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:15] == 2'd0), .a_dout(),
	.b_addr({rom_n, ma[12:0]}), .b_dout(rom_q)
);

// The RAMs are cleared before the start, as MAME has them
reg  [10:0] clr = 0;
always @(posedge clk) if (!reset) clr <= 0; else clr <= clr + 1'd1;
wire [10:0] ram_a  = reset ? clr : ma[10:0];
wire  [7:0] ram_d  = reset ? 8'h00 : mdo;
dpram #(11) ram     (.clk(clk), .a_addr(ram_a),      .a_din(ram_d), .a_we(reset | (mwr & sel_ram)),  .a_dout(ram_q), .b_addr(11'd0), .b_dout());

wire [7:0] vram_a, cq, aq;
dpram #(8)  coderam (.clk(clk), .a_addr(ram_a[7:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_code)), .a_dout(), .b_addr(vram_a), .b_dout(cq));
dpram #(8)  attrram (.clk(clk), .a_addr(ram_a[7:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_attr)), .a_dout(), .b_addr(vram_a), .b_dout(aq));

// 1A turns the picture, FE FF are the 6845. Of the 6845 only the start address
// changes in the game, the size of the picture is fixed in ssingles_timing
reg  [4:0] crtc_reg = 0;
reg [13:0] crtc_start = 0;
always @(posedge clk) begin
	if (iow) case (ma[7:0])
		8'h1A: flip     <= mdo[0];
		8'hFE: crtc_reg <= mdo[4:0];
		8'hFF: begin
			if (crtc_reg == 5'd12) crtc_start[13:8] <= mdo[5:0];
			if (crtc_reg == 5'd13) crtc_start[7:0]  <= mdo;
		end
		default: ;
	endcase
`ifdef VERILATOR
	if (nmi_now) m_nmi <= 1;
`else
	if (picture_end) m_nmi <= 1;
`endif
	else if (line_start && v == 8'd227) m_nmi <= 0;
	if (reset) begin flip <= 0; crtc_reg <= 0; crtc_start <= 0; m_nmi <= 0; end
end

// The 6845 takes a new start address with the first line of a picture
reg  [7:0] start = 0;
always @(posedge clk) if (line_start && v == 8'd255) start <= crtc_start[8:1];

`ifdef VERILATOR
// Simulation only: MAME decides an interrupt at the very end of an instruction
// differently from one instruction to the next, this gives it at MAME's cycle
reg  [5:0] mame_late = 0, nmi_wait = 0;
always @(posedge clk) if (picture_end) nmi_wait <= mame_late; else if (cen_p && nmi_wait != 0) nmi_wait <= nmi_wait - 1'd1;
wire nmi_now = mame_late == 0 ? picture_end : cen_p && nmi_wait == 1;
`endif

// ---------------------------------------------------------------- sound chips

// 00 04 first chip register and data, 06 0A second chip, 08 reads the second chip
wire       ay1_w  = iow && (ma[7:0] == 8'h00 || ma[7:0] == 8'h04);
wire       ay2_w  = iow && (ma[7:0] == 8'h06 || ma[7:0] == 8'h0A);
wire       ay2_rd = ior_now && ma[7:0] == 8'h08;
wire [9:0] snd1, snd2;
wire [7:0] talk;
wire       talk_on, busy;

jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay),
	.bdir(ay1_w), .bc1(ay1_w && ma[7:0] == 8'h00), .din(mdo), .sel(1'b1), .dout(), .sound(snd1),
	.A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay),
	.bdir(ay2_w), .bc1((ay2_w && ma[7:0] == 8'h06) | ay2_rd), .din(mdo), .sel(1'b1), .dout(ay2_q), .sound(snd2),
	.A(), .B(), .C(), .sample(), .IOA_in({7'h7F, ~busy | as_mame}), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(talk), .IOB_oe(talk_on)
);

// ---------------------------------------------------------------- speech

wire        [14:0] talk_a;
wire         [7:0] talk_q;
wire signed  [7:0] voice;
dpram #(15) speech_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:15] == 2'd1), .a_dout(),
	.b_addr(talk_a), .b_dout(talk_q)
);
speech speech
(
	.clk(clk), .reset(reset), .ce_8k(ce_8k), .cmd(talk), .cmd_on(talk_on), .busy(busy),
	.rom_a(talk_a), .rom_q(talk_q), .sample(voice)
);

wire [10:0] both = {1'b0, snd1} + {1'b0, snd2};

// The program leaves channels on with period 0, that is a tone of 109 kHz. The mean of
// 16 chip clocks, one wave of it, keeps it from coming back as a whistle at 48 kHz
reg   [3:0] mix_n = 0;
reg  [14:0] mix_sum = 0, mix = 0;
wire [14:0] mix_next = mix_sum + {4'd0, both};
// The game reaches a third of the scale, all six channels at full volume together with speech would pass it
wire signed [16:0] total = $signed({2'b0, mix}) + $signed({{2{voice[7]}}, voice, 7'd0});
always @(posedge clk) begin
	if (ce_ay) begin
		mix_n   <= mix_n + 1'd1;
		mix_sum <= (&mix_n) ? 15'd0 : mix_next;
		if (&mix_n) mix <= mix_next;
	end
	audio <= (total > 17'sd32767) ? 16'h7FFF : total[15:0];
end

// ---------------------------------------------------------------- picture

`ifndef NO_VIDEO
wire [14:0] gfx_a;
wire  [7:0] g0, g1;
dpram #(15) gfx0 (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:15] == 2'd2), .a_dout(), .b_addr(gfx_a), .b_dout(g0));
dpram #(15) gfx1 (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[16:15] == 2'd3), .a_dout(), .b_addr(gfx_a), .b_dout(g1));

ssingles_video video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .flip(flip), .start(start),
	.vram_a(vram_a), .code_q(cq), .attr_q(aq), .gfx_a(gfx_a), .gfx0_q(g0), .gfx1_q(g1), .pen(g_pen)
);
ssingles_frames frames
(
	.clk(clk), .ce_pix(ce_pix), .g_hblank(g_hblank), .g_vblank(g_vblank), .g_pen(g_pen),
	.h(mh), .v(mv), .turn(turn), .pen(pen)
);
`else
assign vram_a = 0; assign g_pen = 0; assign pen = 0;
`endif

endmodule
