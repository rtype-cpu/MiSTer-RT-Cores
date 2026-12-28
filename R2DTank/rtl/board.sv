//============================================================================
//  R2D Tank (Sigma, 1980), Orca board OVG-17A
//
//  6809 at 700 kHz runs the game, 6802 at 895 kHz plays the sound on two
//  AY-3-8910. The picture is a bitmap in the 4116 memory next to the 6809:
//  one bit per dot, and one of 8 colours for each group of 8 dots.
//
//  clk is 44.8 MHz: 8 times the dot clock and 64 times the CPU clock.
//
//  No schematic was found. What follows is read from the game's program:
//  - The data bus to the PIA and the sound latches goes through inverting
//    8226 drivers. The sound program never sends FF as the value of a switch,
//    because the 6809 would see it as 0, which means "the tune has ended".
//  - Bit 5 of the sound PIA's port B selects which half of the memory is
//    shown. The big tank on the title is drawn in the half that is hidden.
//  - Port A of the second AY has a third set of switches.
//  - NMI is the test switch. It works while no game is played.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter MULT = 8)      // clk per dot; 1 makes the simulation faster
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,    // clk, but only when the 6809 or its data register has work
	output            cpu_clk_en,
`endif
	input             reset,
	input             pause,

	// 0000 r2d1 (2 KB)  0800 r2d2  1800 r2d3  2800 r2d4 (4 KB)  3800 r2d5 (2 KB)
	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	// switches as the program sees them
	input       [7:0] dsw_a, dsw_b, dsw_c,
	// buttons, active high
	input       [6:0] in0,        // start 2, start 1, fire 2, fire 1, service, coin 2, coin 1
	input       [7:0] in1,        // down 1, up 1, up 2, down 2, right 1, left 1, left 2, right 2
	input             test,
	input             coin_short, // each press of a coin button gives one pulse of 0.1 s

	// saved coin counters
	input             nv_wr,
	input       [2:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output reg        nv_change = 0,

	input       [3:0] h_adj,      // signed, moves the picture, 2 dot steps
	input       [3:0] v_adj,      // signed, 1 line steps

	output            ce_pix,
	output reg  [2:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

////////////////////   CLOCKS   ///////////////////

reg [2:0] sub = 0, dotn = 0;
assign ce_pix = sub == MULT - 1;
always @(posedge clk) begin
	sub <= ce_pix ? 3'd0 : sub + 3'd1;
	if (ce_pix) dotn <= dotn + 3'd1;
end
wire   char_en = ce_pix && dotn == 7;
wire   cen_e   = char_en & ~pause;
wire   cen_q   = ce_pix && dotn == 5 && !pause;

// 3.579545 MHz / 4
localparam [25:0] FCLK = 26'd5600000 * MULT;
reg [25:0] sacc = 0;
reg        cen_s = 0;
always @(posedge clk) begin
	cen_s <= 0;
	if (sacc >= FCLK - 26'd894886) begin sacc <= sacc - (FCLK - 26'd894886); cen_s <= ~pause; end
	else sacc <= sacc + 26'd894886;
end

reg [7:0] rst_cnt = 0;
reg       rst = 1, mrst_n = 0;
always @(posedge clk) begin
	if (reset) begin rst_cnt <= 0; rst <= 1; mrst_n <= 0; end
	else begin
		if (char_en && ~&rst_cnt) rst_cnt <= rst_cnt + 8'd1;
		if (cen_s && rst_cnt[4]) rst <= 0;
		if (cen_e && rst_cnt[4]) mrst_n <= 1;
	end
end

////////////////////   MAIN PROCESSOR   ///////////

wire [15:0] ma;
wire  [7:0] mdo;
wire        rnw;
reg   [7:0] mdi;
wire        main_irq, q123;
reg         nmi_n = 1;

`ifndef VERILATOR
wire cpu_clk = clk;
`else
assign cpu_clk_en = char_en | (ce_pix & (dotn == 5 || dotn == 3));
`endif

// the memory has answered by the middle of the cycle
reg [7:0] mdi_r;
always @(posedge cpu_clk) if (ce_pix && dotn == 3) mdi_r <= mdi;

mc6809is maincpu
(
	.clk(cpu_clk), .cen_E(cen_e), .cen_Q(cen_q),
	.D(mdi_r), .DOut(mdo), .ADDR(ma), .RnW(rnw),
	.BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(~main_irq), .nFIRQ(1'b1), .nNMI(nmi_n),
	.nHALT(1'b1), .nRESET(mrst_n), .nDMABREQ(1'b1)
);
always @(posedge clk) if (cen_e) nmi_n <= ~test;

wire mwr     = cen_e & ~rnw & mrst_n;
wire cs_ram  = ma[15:14] == 2'b00;
wire cs_col  = ma[15:14] == 2'b01;
wire cs_pia  = ma[15:3] == 13'b1000_0000_0000_0 && !ma[2];
wire cs_snd  = ma[15:0] == 16'h8004;
wire cs_crtc = ma[15:1] == 15'b1011_0000_0000_000;
wire cs_nv   = ma[15:3] == 13'b1100_0000_0000_0;
wire cs_rom  = ma >= 16'hC800;

wire [7:0] ram_q, vram_q, rom_q, pia_q;
wire [2:0] col_q, vcol_q;
reg  [7:0] cmd = 0, answer = 0;
wire [13:0] vaddr;

dpram #(14, 8) ram    (.clk(clk), .a_addr(ma[13:0]), .a_din(mdo),      .a_we(mwr & cs_ram), .a_dout(ram_q), .b_addr(vaddr), .b_dout(vram_q));
dpram #(14, 3) colram (.clk(clk), .a_addr(ma[13:0]), .a_din(mdo[7:5]), .a_we(mwr & cs_col), .a_dout(col_q), .b_addr(vaddr), .b_dout(vcol_q));

wire [15:0] mrom = ma - 16'hC800;
dpram #(14, 8) rom    (.clk(clk), .a_addr(rom_wr ? rom_addr : mrom[13:0]), .a_din(rom_data), .a_we(rom_wr), .a_dout(rom_q), .b_addr(14'd0), .b_dout());

// The data bus of the battery memory is inverted and wired in reverse order in one direction: the
// program writes ~reverse(digit) and reads the digit back. Here it is stored as it is read.
wire [7:0] nv_in = ~{mdo[0], mdo[1], mdo[2], mdo[3], mdo[4], mdo[5], mdo[6], mdo[7]};
reg [7:0] nv[0:7];
integer k;
initial for (k = 0; k < 8; k = k + 1) nv[k] = 0;
always @(posedge clk) begin
	nv_change <= 0;
	if (nv_wr) nv[nv_addr] <= nv_din;
	else if (mwr & cs_nv) begin nv[ma[2:0]] <= nv_in; nv_change <= nv[ma[2:0]] != nv_in; end
end
assign nv_dout = nv[nv_addr];

always @* begin
	mdi = 8'h00;                      // what the bus gives here is not known; the game does not show it
	if (cs_ram)  mdi = ram_q;
	if (cs_col)  mdi = {col_q, 5'h00};
	if (cs_pia)  mdi = ~pia_q;
	if (cs_snd)  mdi = ~answer;
	if (cs_nv)   mdi = nv[ma[2:0]];
	if (cs_rom)  mdi = rom_q;
end

// The program stops the game until the coin switch opens again. A coin passes the
// switch in a moment, but a button can be held.
reg  [1:0] coin_old = 0, coin_on = 0;
reg [16:0] coin_t0 = 0, coin_t1 = 0;         // in cycles of 700 kHz
always @(posedge clk) begin
	coin_old <= in0[1:0];
	if (cen_e) begin
		if (coin_t0 != 0) coin_t0 <= coin_t0 - 17'd1;
		if (coin_t1 != 0) coin_t1 <= coin_t1 - 17'd1;
	end
	if (in0[0] & ~coin_old[0] && coin_t0 == 0) coin_t0 <= 17'd70000;
	if (in0[1] & ~coin_old[1] && coin_t1 == 0) coin_t1 <= 17'd70000;
	if (rst) begin coin_t0 <= 0; coin_t1 <= 0; end
	coin_on <= coin_short ? {coin_t1 != 0, coin_t0 != 0} : in0[1:0];
end

// While the game is paused the picture goes on. Its interrupt must not wait for the program
// when it continues, or the game gets one more picture ahead with every pause.
reg q_held = 0;
always @(posedge clk) if (!pause) q_held <= q123;

wire flip_n, strobe, irq_ma, irq_mb;
pia6821 pia_main
(
	.clk(clk), .cen(cen_e), .rst(rst), .cs(cs_pia), .we(~rnw), .rs(ma[1:0]), .din(~mdo), .dout(pia_q),
	.pa_i({q123, in0[6:2], coin_on}), .pa_o(), .ca1(q_held), .ca2_i(1'b1), .ca2_o(),
	.pb_i(in1), .pb_o(), .cb1(strobe), .cb2_i(1'b1), .cb2_o(flip_n),
	.irqa(irq_ma), .irqb(irq_mb)
);
assign main_irq = irq_ma | irq_mb;

reg cmd_wr = 0;
always @(posedge clk) begin
	cmd_wr <= mwr & cs_snd;
	if (mwr & cs_snd) cmd <= ~mdo;
end

////////////////////   SOUND PROCESSOR   //////////

wire [15:0] sa;
wire  [7:0] sdo;
wire        swe, irq_sa, irq_sb;
reg   [7:0] sdi;
wire  [7:0] srom_q, spia_q, sram_q, psg_pa, pb;

cpu6802 soundcpu
(
	.clk(clk), .cen(cen_s), .rst(rst), .irq(irq_sa | irq_sb), .nmi(1'b0),
	.din(sdi), .addr(sa), .dout(sdo), .we(swe), .sync(), .pc_o()
);
wire swr     = cen_s & swe;
wire cs_sram = sa[15:7] == 0;
wire cs_spia = sa[15:12] == 4'hD;
wire cs_lat  = sa[15:12] == 4'hF && !sa[11];

dpram #(7, 8)  sram (.clk(clk), .a_addr(sa[6:0]), .a_din(sdo), .a_we(swr & cs_sram), .a_dout(sram_q), .b_addr(7'd0), .b_dout());
dpram #(11, 8) srom (.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[13:11] == 3'd7), .a_dout(), .b_addr(sa[10:0]), .b_dout(srom_q));

always @* begin
	sdi = srom_q;
	if (cs_sram) sdi = sram_q;
	if (cs_spia) sdi = spia_q;
	if (cs_lat)  sdi = cmd;
end
always @(posedge clk) if (swr & cs_lat) answer <= sdo;

wire [7:0] psg_bus;
pia6821 pia_audio
(
	.clk(clk), .cen(cen_s), .rst(rst), .cs(cs_spia), .we(swe), .rs(sa[1:0]), .din(sdo), .dout(spia_q),
	.pa_i(psg_bus), .pa_o(psg_pa), .ca1(cmd_wr), .ca2_i(1'b1), .ca2_o(strobe),
	.pb_i(8'h00), .pb_o(pb), .cb1(1'b1), .cb2_i(1'b1), .cb2_o(),
	.irqa(irq_sa), .irqb(irq_sb)
);
wire bank = pb[5];

// port B: 0 BC1, 1 BC2, 2 BDIR, 3 and 4 select the chips
wire [7:0] ay1_q, ay2_q;
wire [9:0] ay1_snd, ay2_snd;
wire bdir = pb[2], bc1 = pb[0];
wire act  = pb[1];
assign psg_bus = (act & bc1 & ~bdir & pb[3]) ? ay1_q : (act & bc1 & ~bdir & pb[4]) ? ay2_q : 8'hFF;

// the AYs take the switches as levels, the opposite of what the 6809 sees
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(~rst), .clk(clk), .clk_en(cen_s), .bdir(bdir & act & pb[3]), .bc1(bc1 & act & pb[3]), .din(psg_pa), .sel(1'b1),
	.dout(ay1_q), .sound(ay1_snd), .A(), .B(), .C(), .sample(),
	.IOA_in(~dsw_b), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(~rst), .clk(clk), .clk_en(cen_s), .bdir(bdir & act & pb[4]), .bc1(bc1 & act & pb[4]), .din(psg_pa), .sel(1'b1),
	.dout(ay2_q), .sound(ay2_snd), .A(), .B(), .C(), .sample(),
	.IOA_in(~dsw_c), .IOA_out(), .IOA_oe(), .IOB_in(~dsw_a), .IOB_out(), .IOB_oe()
);

// the amplifier is fed through a capacitor: remove the constant part (about 4 Hz)
wire signed [16:0] mix = {2'b00, {1'b0, ay1_snd} + {1'b0, ay2_snd}, 4'b0000};
reg  signed [32:0] dc = 0;
wire signed [17:0] ac = {mix[16], mix} - {dc[32], dc[32:16]};
reg  [7:0] adiv = 0;
always @(posedge clk) begin
	adiv <= adiv == 32 * MULT - 1 ? 8'd0 : adiv + 8'd1;
	if (adiv == 0) begin
		dc <= dc + {{8{ac[17]}}, ac, 7'd0};
		audio <= ac > 18'sd32767 ? 16'sh7FFF : ac < -18'sd32768 ? 16'sh8000 : ac[15:0];
	end
end

////////////////////   PICTURE   //////////////////

wire  [7:0] hcc, hs_pos;
wire  [8:0] line, vs_pos;
wire [13:0] cma;
wire  [4:0] cra;
wire  [3:0] hs_len, vs_len;
wire        de, last_char;

crtc6845 crtc
(
	.clk(clk), .char_en(char_en), .cen(cen_e), .wr(cs_crtc & ~rnw & mrst_n), .rs(ma[0]), .din(mdo),
	.hcc(hcc), .line(line), .de(de), .ma(cma), .ra(cra),
	.hs_pos(hs_pos), .hs_len(hs_len), .vs_pos(vs_pos), .vs_len(vs_len), .last_char(last_char), .last_line()
);

wire flip = ~flip_n;
assign vaddr = {bank, {cma[9:5], cra[2:0], cma[4:0]} ^ {13{flip}}};

// one byte is read in each character and shown in the next one
reg [7:0] shift = 0;
reg [2:0] colour = 0;
reg       de_d = 0, vb_d = 0;
reg [8:0] line_d = 0;
reg [7:0] hcc_d = 0;
wire [10:0] dot  = {hcc_d, dotn};
// a new position is taken over once per picture, in the middle of it, so that no sync pulse is cut
reg  [10:0] hs_a = 11'd296;
reg   [8:0] vs_a = 9'd232;
always @(posedge clk) if (char_en && line == 9'd100 && hcc == 8'd8) begin
	hs_a <= {hs_pos, 3'd0} - {{6{h_adj[3]}}, h_adj, 1'b0};
	vs_a <= vs_pos - {{5{v_adj[3]}}, v_adj};
end
wire  [4:0] hs_n = hs_len == 0 ? 5'd16 : {1'b0, hs_len};
wire  [4:0] vs_n = vs_len == 0 ? 5'd16 : {1'b0, vs_len};

always @(posedge clk) begin
	if (char_en) begin
		shift  <= flip ? {vram_q[0], vram_q[1], vram_q[2], vram_q[3], vram_q[4], vram_q[5], vram_q[6], vram_q[7]} : vram_q;
		colour <= vcol_q;
		de_d   <= de; hcc_d <= hcc; line_d <= line; vb_d <= line >= 9'd224;
	end
	else if (ce_pix) shift <= {shift[6:0], 1'b0};

	if (ce_pix) begin
		rgb    <= (de_d & shift[7]) ? colour : 3'd0;
		hblank <= hcc_d >= 8'd32;
		vblank <= vb_d;
		hsync  <= dot >= hs_a && dot < hs_a + {3'd0, hs_n, 3'd0};
		if (dot == hs_a) vsync <= line_d >= vs_a && line_d < vs_a + {4'd0, vs_n};
	end
end

// 74123: starts again at the end of each shown line and runs for 70.4 us, so
// that it only ends in the vertical blanking. 0.32 x 22 kOhm x 0.01 uF.
reg [11:0] t123 = 0;
reg        de_old = 0;
always @(posedge clk) begin
	de_old <= de;
	if (de_old & ~de) t123 <= 12'd394 * MULT;
	else if (t123 != 0) t123 <= t123 - 12'd1;
end
assign q123 = t123 != 0;

endmodule
