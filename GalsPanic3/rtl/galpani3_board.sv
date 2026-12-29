//============================================================================
//  Kaneko Gals Panic 3 board
//
//  68000 at 14.318 MHz, three GRAP2 picture chips, a priority memory, the
//  CG24173 + CG24143 sprite chips, YMZ280B sound at 16.667 MHz and the Toybox
//  protection chip. clk is 57.2727 MHz, twice the crystal of the board.
//
//  MAME = 1 is for the comparison with MAME: the pictures are unpacked at once
//  (sim/fast.sv), the memory never waits and the interrupts come where MAME has them.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// see ram.sv
`ifndef CLASH
`ifdef VERILATOR
`define CLASH(when, q) if (when) q <= $bits(q)'($urandom);
`else
`define CLASH(when, q)
`endif
`endif

module galpani3_board #(parameter MAME = 0, PD = 8, HT = 460, VT = 261, TOP = 11)
(
	input             clk,
	input             reset,
	input             pause,
	input             init,          // starts the SDRAM again
	output            ready,

	// loading, one byte at a time, 16 MB (see the .mra)
	input             rom_wr,
	input      [23:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	// settings memory
	input             nv_wr,
	input       [6:0] nv_addr,
	input       [7:0] nv_d,
	output      [7:0] nv_q,
	output            nv_changed,

	input       [7:0] dsw, in_p1, in_p2, in_sys,
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output signed [15:0] audio,
	output            still,         // the game stands still
	output            tick,          // the game gets a new picture (not while it stands still)

	inout      [15:0] SDRAM_DQ,
	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	output            SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

// ======== SDRAM ========
// 0 68000, 1 sound, 2 layers, 3 protection chip, 4 sprites, 5 older sprites, 6 sprites kept,
// 7-9 unpackers reading, 10-12 unpackers writing, 13 loader
localparam N = 14;
wire        [N-1:0] m_req, m_we, m_ack, m_valid;
wire [N-1:0] [23:0] m_addr;
wire [N-1:0]  [2:0] m_len;
wire [N-1:0] [15:0] m_wd;
wire [N-1:0]  [1:0] m_wm;
wire          [2:0] m_idx;
wire         [15:0] m_q;
wire                m_last;
wire        [15:0] near_q;                                  // MAME = 1: word at c_at, at once
wire        [23:0] c_at;
wire         [2:0] now_go;
generate if (MAME) begin : ideal
	sdram_ideal #(N) sdram
	(
		.clk(clk), .ready(ready),
		.req(m_req), .we(m_we), .addr(m_addr), .len(m_len), .wdata(m_wd), .wmask(m_wm), .ack(m_ack), .widx(m_idx),
		.rdata(m_q), .rvalid(m_valid), .rlast(m_last), .near_a(c_at), .near_q(near_q), .go(now_go),
		.src({greg[2][12][7:0], greg[2][13], greg[1][12][7:0], greg[1][13], greg[0][12][7:0], greg[0][13]}),
		.ypar({greg[2][14], greg[1][14], greg[0][14]}), .xpar({greg[2][15], greg[1][15], greg[0][15]})
	);
	assign SDRAM_CKE = 0;
end
else begin : real_
	sdram #(N) sdram
	(
		.clk(clk), .init(init), .ready(ready),
		.req(m_req), .we(m_we), .addr(m_addr), .len(m_len), .wdata(m_wd), .wmask(m_wm), .ack(m_ack), .widx(m_idx),
		.rdata(m_q), .rvalid(m_valid), .rlast(m_last), .*
	);
	assign near_q = 0;
end endgenerate
assign m_we = {4'b1111, 3'd0, 1'b1, 5'd0, c_we};
assign m_len[1] = 0; assign m_len[2] = 7; assign m_len[3] = 7; assign m_len[4] = 7; assign m_len[5] = 7; assign m_len[6] = 7;
assign m_wd[5:1] = 0; assign m_wm[5:1] = 0; assign m_wm[6] = 2'b11;

// ---- loader: two bytes make a word ----
reg         l_req = 0;
reg  [23:0] l_addr;
reg  [15:0] l_data;
always @(posedge clk) begin
	if (m_ack[13]) l_req <= 0;
	if (rom_wr) begin
		if (~rom_addr[0]) l_data[7:0] <= rom_data;
		else begin l_data[15:8] <= rom_data; l_addr <= {1'b0, rom_addr[23:1]}; l_req <= 1; end
	end
end
assign rom_wait = l_req | ~ready;
assign m_req[13] = l_req; assign m_addr[13] = l_addr; assign m_len[13] = 0; assign m_wd[13] = l_data; assign m_wm[13] = 2'b11;

// ======== timing ========
wire       ce, line_start, hb, vb, hs, vs;
wire [9:0] h, v;
wire       idle;                                            // nothing under way that a pause would change
wire       stop, hold;                                      // stop: MAME = 1 only
assign     still = hold;
wire       vbl_tick, irq2_tick, irq3_tick, irq5_tick;
assign ce_pix = ce;
video_timing #(.PD(PD), .HT(HT), .VT(VT), .TOP(TOP)) timing
(
	.clk(clk), .stop(stop), .h_adj(h_adj), .v_adj(v_adj), .ce_pix(ce), .line_start(line_start), .h(h), .v(v),
	.hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);
generate if (MAME) begin : mame
	// 512 lines, 60 pictures per second. At the end of a picture everything stands
	// still until it has been shown, because MAME draws it in no time.
	reg  [26:0] acc = 0;
	reg   [8:0] n = 9'd240;
	reg   [1:0] show = 0;
	reg   [3:0] wt = 0;
	reg  [17:0] long = 0;                                   // the memory test at the start gives endless sprites
	reg         skip = 0;                                   // set by the test bench: no picture
	reg         started = 0;
	wire        go_on = started & ~hold;
	wire        t = go_on && acc >= 27'd57272727 - 27'd61440;
	wire  [8:0] n1 = n + 1'd1;
	assign irq3_tick = t && n1 == 0;
	assign irq5_tick = t && n1 == 128;
	assign irq2_tick = t && n1 == 240;
	assign vbl_tick  = irq2_tick, tick = irq2_tick;
	assign stop = show != 2;
	assign hold = pause | (show != 0) | box_busy;
	always @(posedge clk) begin
		if (!cpu_rst) started <= 1;
		if (go_on) acc <= t ? acc + 27'd61440 - 27'd57272727 : acc + 27'd61440;
		if (t) n <= n1;
		if (vbl_tick && !skip) begin show <= 1; wt <= 0; end
		if (show == 1) begin wt <= wt + 1'd1; long <= long + 1'd1; if (&wt) begin if (spr_active && !(&long)) wt <= 4'd14; else show <= 2; end end
		else long <= 0;
		if (show == 2 && ce && h == HT - 1 && v == VT - 1) show <= 0;
	end
end
else begin : board
	// End of the picture: sprites are drawn, the scroll values are taken over
	// A pause begins and ends at this moment, so that the 68000 finds everything as it left it.
	// It waits for the unpackers, the protection chip and an access to the SDRAM.
	reg  held = 0;
	wire freeze = pause && (held || idle);
	always @(posedge clk) if (cpu_rst) held <= 0; else if (vbl_tick) held <= freeze;
	assign stop = 0;
	assign hold = held;
	assign vbl_tick  = line_start && v == TOP + 240;
	assign tick      = vbl_tick && !freeze;
	// Where the board asks for interrupts 3 and 5 is not known. The program tells: interrupt 2 (objects, texts) needs
	// up to 4 ms for its texts and most of a picture for its objects. Interrupt 3 closes the list of texts and begins a
	// new one, so it must come long after interrupt 2: the test menu fails when it comes some lines later. It also sets
	// colours and scroll values for the next picture. So it comes 9 lines before the end of the picture.
	// Interrupt 5 makes only the sound.
	assign irq3_tick = line_start && v == TOP + 231 && !held;
	assign irq5_tick = line_start && v == 55 && !held;
	assign irq2_tick = tick;
end endgenerate

// ======== 68000 ========
// (MAME = 1: half the clocks for each cycle, to save time)
reg   [1:0] phase = 0;
always @(posedge clk) if (!hold || (MAME && phase != 0)) phase <= phase + (MAME ? 2'd2 : 2'd1);
wire        phi1 = MAME ? phase == 0 && !hold : phase == 1 && !hold, phi2 = MAME ? phase == 2 : phase == 3 && !hold;
reg   [4:0] rst_cnt = 0;
reg         cpu_rst = 1;
always @(posedge clk) begin
	if (reset | ~ready) begin rst_cnt <= 0; cpu_rst <= 1; end
	else if (~&rst_cnt) rst_cnt <= rst_cnt + 1'd1;
	else cpu_rst <= 0;
end

wire [23:1] a;
wire [15:0] dout;
reg  [15:0] din;
wire        as_n, uds_n, lds_n, rw;
wire  [2:0] fc;
reg         dtack_n = 1;
wire        iack = (fc == 3'd7) && !as_n;
reg   [2:0] ipl;
fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(cpu_rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rw), .ASn(as_n), .LDSn(lds_n), .UDSn(uds_n), .E(), .VMAn(), .FC0(fc[0]), .FC1(fc[1]), .FC2(fc[2]),
	.BGn(), .oRESETn(), .oHALTEDn(), .DTACKn(dtack_n), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(din), .oEdb(dout), .eab(a)
);

// interrupts stay until the 68000 takes them
reg irq2, irq3, irq5;
always @(posedge clk) begin
	if (irq2_tick) irq2 <= 1;
	if (irq3_tick) irq3 <= 1;
	if (irq5_tick) irq5 <= 1;
	if (iack && as_old) case (a[3:1]) 3'd2: irq2 <= 0; 3'd3: irq3 <= 0; 3'd5: irq5 <= 0; default: ; endcase
	if (cpu_rst) {irq2, irq3, irq5} <= 0;
	ipl <= irq5 ? 3'd5 : irq3 ? 3'd3 : irq2 ? 3'd2 : 3'd0;
end

// ---- addresses ----
wire        bus = !as_n && fc != 3'd7;
wire        ds  = bus && (!uds_n || !lds_n);
wire  [1:0] be  = {~uds_n, ~lds_n};
wire        rom_cs  = a[23:20] == 4'h0;                     // 000000
wire        wram_cs = a[23:19] == 5'b0010_0;                // 200000
wire        spal_cs = a[23:19] == 5'b0010_1;                // 280000
wire        list_cs = a[23:19] == 5'b0011_0;                // 300000
wire        sreg_cs = a[23:19] == 5'b0011_1;                // 380000
wire        mram_cs = a[23:19] == 5'b0100_0;                // 400000
wire        com_cs  = a[23:19] == 5'b0101_1 || a[23:20] == 4'h6 || a[23:19] == 5'b0111_0;  // 580000 600000 680000 700000
wire        stat_cs = a[23:19] == 5'b0111_1;                // 780000
wire        grap_cs = a[23] && a[22:21] != 2'b11;           // 800000, A00000, C00000
wire  [1:0] chip    = a[22:21];
wire        greg_cs = grap_cs && a[20:19] == 2'd0;
wire        gpal_cs = grap_cs && a[20:19] == 2'd1;
wire        gmem_cs = grap_cs && a[20];
wire        pmem_cs = a[23:19] == 5'b1110_0;                // E00000
wire        preg_cs = a[23:19] == 5'b1110_1;                // E80000
wire        io_cs   = a[23:20] == 4'hF;                     // F00000
wire        slow    = gmem_cs | pmem_cs;

reg  as_old = 0, ds_old = 0, ds_old2 = 0;
always @(posedge clk) begin as_old <= !as_n; ds_old <= ds; ds_old2 <= ds_old; end
wire access = ds && !ds_old;                                // first clock of an access
wire wr     = access && !rw;                                // one clock
wire rd_end = !ds && ds_old;                                // after a reading
reg  rw_old; reg [23:1] a_old;
always @(posedge clk) if (ds) begin rw_old <= rw; a_old <= a; end

// ---- memories in the chip ----
wire [15:0] wram_q, spal_q, list_q, mram_q, list_qb, spal_qb, mram_qb;
wire [12:0] list_b; wire [13:0] spal_b; wire [14:0] mram_b; wire [1:0] mram_web; wire [15:0] mram_db;
ram16 #(15) wram (.clk(clk), .a(a[15:1]), .we({2{wr & wram_cs}} & be), .d(dout), .q(wram_q), .b(15'd0), .qb());
ram16 #(14) spal (.clk(clk), .a(a[14:1]), .we({2{wr & spal_cs}} & be), .d(dout), .q(spal_q), .b(spal_b), .qb(spal_qb));
ram16 #(13) list (.clk(clk), .a(a[13:1]), .we({2{wr & list_cs}} & be), .d(dout), .q(list_q), .b(list_b), .qb(list_qb));
ram16w #(15) mram (.clk(clk), .a(a[15:1]), .we({2{wr & mram_cs}} & be), .d(dout), .q(mram_q), .b(mram_b), .web(mram_web), .db(mram_db), .qb(mram_qb));

// ---- registers ----
reg [15:0] sreg[0:15];                                      // sprites, low halves
reg [15:0] sreg_hi[0:15];
reg [15:0] greg[0:2][0:15];                                 // C00-C1E of each picture chip
reg [15:0] gsx[0:2];                                        // 400
reg [15:0] prix, priy, primode;
reg  [2:0] go;                                              // start unpacking
reg  [2:0] tog;
wire [2:0] unpacking;
wire       wr_g = wr && greg_cs && a[18:12] == 0;
always @(posedge clk) begin
	go <= 0;
	if (MAME && wr_g && a[11:10] == 2'd3 && a[9:1] == 9'h00F) go[chip] <= 1;
	if (wr && sreg_cs) begin
		if (~a[1]) begin if (be[0]) sreg[a[5:2]][7:0] <= dout[7:0]; if (be[1]) sreg[a[5:2]][15:8] <= dout[15:8]; end
		else begin if (be[0]) sreg_hi[a[5:2]][7:0] <= dout[7:0]; if (be[1]) sreg_hi[a[5:2]][15:8] <= dout[15:8]; end
	end
	if (wr_g && a[11:10] == 2'd1 && a[9:1] == 0) gsx[chip] <= dout;
	if (wr_g && a[11:10] == 2'd3 && a[9:5] == 0) begin
		if (a[4:1] == 4'hB) begin if (!MAME && be[0] && dout[0]) go[chip] <= 1; end
		else begin if (be[0]) greg[chip][a[4:1]][7:0] <= dout[7:0]; if (be[1]) greg[chip][a[4:1]][15:8] <= dout[15:8]; end
	end
	if (wr && preg_cs) case (a[2:1]) 2'd0: prix <= dout; 2'd1: priy <= dout; 2'd2: primode <= dout; default: ; endcase
	// MAME has no real busy bit, it changes with every reading
	if (rd_end && rw_old && a_old[23] && a_old[20:1] == 20'h0060B && a_old[22:21] != 3) tog[a_old[22:21]] <= ~tog[a_old[22:21]];
	if (cpu_rst) begin
		for (int i = 0; i < 16; i++) begin sreg[i] <= 0; sreg_hi[i] <= 0; for (int k = 0; k < 3; k++) greg[k][i] <= 0; end
		for (int k = 0; k < 3; k++) gsx[k] <= 0;
		prix <= 0; priy <= 0; primode <= 0; tog <= 3'b111;
	end
end
// 000-3FF and 800-BFF of each picture chip are memories without a known use
wire [15:0] unk_q;
ram16 #(11) unk (.clk(clk), .a({chip, a[11], 8'd0} | {3'd0, a[8:1]}), .we({2{wr_g & ~a[10] & ~a[9]}} & be), .d(dout), .q(unk_q), .b(11'd0), .qb());

wire [2:0] [15:0] gpal_q;
wire [2:0]  [1:0] gpal_we;
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : gp
	assign gpal_we[g] = {2{wr & gpal_cs & (chip == g)}} & be;
end endgenerate

reg [15:0] greg_q;
always @* begin
	if (a[11:10] == 2'd3) greg_q = a[4:1] == 4'hB ? {15'h7FFF, MAME ? tog[chip] : unpacking[chip]}
		: MAME ? (a[4:1] == 4'h2 ? greg[chip][1] : 16'd0) : greg[chip][a[4:1]];
	else greg_q = a[10] ? gsx[chip] : unk_q;
end

// ---- program: 1 MB in SDRAM behind a cache of 512 x 4 words ----
localparam CW = 9;                                          // groups of 4 words
(* ramstyle = "no_rw_check" *) reg [8:0] tag[0:(1<<CW)-1];
reg       [8:0] tag_q;                                      // valid, a[19:12]
reg    [CW-1:0] wipe = 0;
reg         c_req = 0;                                      // 68000's SDRAM request
reg         c_we = 0;
reg  [23:0] c_addr;
reg   [2:0] c_len;
reg   [7:0] c_wd;
reg   [1:0] c_got;
reg         c_fill = 0, c_fill1 = 0, c_fill2 = 0, c_read = 0;
reg   [7:0] c_byte;
reg         c_done = 0;
reg         c_odd;
wire [15:0] cache_q;
ram1r1w #(CW + 2, 16) cache (.clk(clk), .we(m_valid[0] & c_fill), .wa({a[2+CW:3], c_got}), .d(m_q), .ra(a[2+CW:1]), .q(cache_q));
wire tag_we = m_valid[0] & c_fill & m_last;
reg  tag_bad = 0;                                           // written in the clock it was read: tag_q is undefined
`ifdef BREAK
wire hit = MAME || tag_q == {1'b1, a[19:12]};               // simulation only: with the fault, to try the check
`else
wire hit = MAME || (!tag_bad && tag_q == {1'b1, a[19:12]});
`endif
always @(posedge clk) begin
	if (tag_we | reset) tag[reset ? wipe : a[2+CW:3]] <= reset ? 9'd0 : {1'b1, a[19:12]};
	wipe <= wipe + 1'd1;
	tag_q <= tag[a[2+CW:3]]; tag_bad <= tag_we;
	`CLASH(tag_we, tag_q)
`ifdef BREAK
	if (tag_we) tag_q <= {1'b1, a[19:12]};                  // undefined data that looks valid
`endif
end

// picture memory: one byte per 16 bit word of the 68000
wire  [1:0] lay  = pmem_cs ? 2'd3 : chip;
wire [23:0] p_at = {1'b1, lay[0], 4'd0, lay[1], a[18:2]};
assign c_at = slow ? p_at : {5'd0, a[19:1]};
assign now_go = go;

assign m_req[0] = c_req; assign m_addr[0] = c_addr; assign m_len[0] = c_len;
assign m_wd[0] = {2{c_wd}}; assign m_wm[0] = {c_odd, ~c_odd};

always @(posedge clk) begin
	c_fill1 <= c_fill; c_fill2 <= c_fill1;
	if (m_ack[0]) c_req <= 0;
	if (!ds) c_done <= 0;

	if (m_valid[0]) begin
		c_got <= c_got + 1'd1;
		if (c_read) begin c_byte <= c_odd ? m_q[15:8] : m_q[7:0]; c_read <= 0; c_done <= 1; end
		if (m_last) c_fill <= 0;
	end

	// a program word that is not in the cache
	if (ds && ds_old && ds_old2 && rom_cs && rw && !hit && !c_fill && !c_fill1 && !c_fill2 && !c_req) begin
		c_req <= 1; c_we <= 0; c_addr <= {5'd0, a[19:3], 2'd0}; c_len <= 3'd3; c_got <= 0; c_fill <= 1;
	end
	// picture memory: a writing does not have to wait for its end
	if (ds && slow && !c_done && !c_read && !c_req) begin
		c_addr <= p_at; c_odd <= a[1]; c_len <= 0; c_we <= !rw;
		if (rw && MAME) begin c_byte <= a[1] ? near_q[15:8] : near_q[7:0]; c_done <= 1; end
		else if (rw) begin c_req <= 1; c_read <= 1; end
		else begin c_req <= be[0]; c_wd <= dout[7:0]; c_done <= 1; end
	end
	if (reset) begin c_fill <= 0; c_read <= 0; c_done <= 0; end
end

// ---- what the 68000 reads ----
wire [7:0] ymz_q;
wire       box_busy;
always @(posedge clk) begin
	din <= 16'hFFFF;
	if (rom_cs)  din <= MAME ? {near_q[7:0], near_q[15:8]} : {cache_q[7:0], cache_q[15:8]};
	if (wram_cs) din <= wram_q;
	if (spal_cs) din <= spal_q;
	if (list_cs) din <= list_q;
	if (sreg_cs) din <= a[1] ? sreg_hi[a[5:2]] : sreg[a[5:2]];
	if (mram_cs) din <= mram_q;
	if (stat_cs) din <= {15'd0, box_busy};
	if (greg_cs) din <= greg_q;
	if (gpal_cs) din <= gpal_q[chip];
	if (slow)    din <= {8'd0, c_byte};
	if (io_cs) case (a[6:1])
		6'h08: din <= {in_p1, 8'hFF};
		6'h09: din <= {in_p2, 8'hFF};
		6'h0A: din <= {in_sys, 8'hFF};
		6'h10, 6'h11: din <= {8'hFF, ymz_q};
		default: ;
	endcase
end
// the data is in din 2 clocks after the address, 1 clock after a cache hit is known
always @(posedge clk)
	if (MAME) dtack_n <= !bus;                              // the data is there two clocks later, soon enough
	else dtack_n <= !(ds && (!rw ? (!slow || c_done) : slow ? c_done : rom_cs ? (ds_old2 && hit) : ds_old));

// ======== protection chip ========
wire com_wr = wr & com_cs;
toybox toybox
(
	.clk(clk), .reset(cpu_rst), .com_wr({com_wr & a[20:19] == 2'b10, com_wr & a[20:19] == 2'b01, com_wr & a[20:19] == 2'b00, com_wr & a[20:19] == 2'b11}),
	.com_d(dout), .com_be(be), .busy(box_busy), .dsw(dsw),
	.ram_a(mram_b), .ram_we(mram_web), .ram_d(mram_db), .ram_q(mram_qb),
	.rom_req(m_req[3]), .rom_addr(m_addr[3]), .rom_ack(m_ack[3]), .rom_valid(m_valid[3]), .rom_data(m_q),
	.nv_wr(nv_wr), .nv_addr(nv_addr), .nv_d(nv_d), .nv_q(nv_q), .nv_changed(nv_changed)
);

assign idle = unpacking == 0 && !box_busy && !c_req && !c_fill && !(ds && slow);

// ======== picture unpackers ========
generate for (g = 0; g < 3; g = g + 1) begin : up
	if (MAME) begin : none
		assign unpacking[g] = 0;
		assign m_req[7+g] = 0; assign m_addr[7+g] = 0; assign m_req[10+g] = 0; assign m_addr[10+g] = 0; assign m_wd[10+g] = 0; assign m_wm[10+g] = 0;
	end
	else begin : real_
		blit #(g) blit
		(
			.clk(clk), .reset(cpu_rst), .start(go[g]), .src({greg[g][12][7:0], greg[g][13]}), .ypar(greg[g][14]), .xpar(greg[g][15]), .busy(unpacking[g]),
			.rd_req(m_req[7+g]), .rd_addr(m_addr[7+g]), .rd_ack(m_ack[7+g]), .rd_valid(m_valid[7+g]), .rd_data(m_q),
			.wr_req(m_req[10+g]), .wr_addr(m_addr[10+g]), .wr_data(m_wd[10+g]), .wr_mask(m_wm[10+g]), .wr_idx(m_idx), .wr_ack(m_ack[10+g])
		);
	end
	assign m_len[7+g] = 7; assign m_len[10+g] = 7; assign m_wd[7+g] = 0; assign m_wm[7+g] = 0;
end endgenerate

// ======== sprites ========
wire        spr_rd, spr_late, spr_active;
wire  [8:0] spr_x; wire [7:0] spr_y; wire [15:0] spr_q;
sprites sprites
(
	.clk(clk), .reset(cpu_rst), .start(vbl_tick), .active(spr_active), .late(spr_late),
	.list_a(list_b), .list_q(list_qb), .regs(sreg),
	.rom_req(m_req[4]), .rom_addr(m_addr[4]), .rom_ack(m_ack[4]), .rom_valid(m_valid[4]), .rom_data(m_q),
	.rd(spr_rd), .rd_x(spr_x), .rd_y(spr_y), .rd_q(spr_top)
);
wire [15:0] spr_top;
wire        old_late;
frames frames
(
	.clk(clk), .reset(cpu_rst), .start(vbl_tick), .swap(MAME || !hold), .trail(sreg[1][2]),
	.rd(spr_rd), .top(spr_top), .q(spr_q),
	.rd_req(m_req[5]), .rd_addr(m_addr[5]), .rd_ack(m_ack[5]), .rd_valid(m_valid[5]), .rd_data(m_q),
	.wr_req(m_req[6]), .wr_addr(m_addr[6]), .wr_data(m_wd[6]), .wr_idx(m_idx), .wr_ack(m_ack[6]), .late(old_late)
);

// ======== layers and mixer ========
wire [9:0]  nl   = v + 10'd1 - TOP[9:0];                    // line after this one
wire [23:0] rgb_i;
wire        lay_late;
video video
(
	.clk(clk), .ce_pix(ce), .line_start(line_start), .h(h), .line(v[8:0] - TOP[8:0]), .fetch_on(nl < 240), .next_line(nl[8:0]), .vis(~hb & ~vb),
	.take(vbl_tick),
	.scroll_x({gsx[2], gsx[1], gsx[0]}), .scroll_y({greg[2][0], greg[1][0], greg[0][0]}),
	.bright1({greg[2][8], greg[1][8], greg[0][8]}), .bright2({greg[2][9], greg[1][9], greg[0][9]}),
	.enable({|greg[2][1], |greg[1][1], |greg[0][1]}), .flip({greg[2][2][8], greg[1][2][8], greg[0][2][8]}),
	.pri_x(prix), .pri_y(priy), .pri_flip(primode[0]), .back({greg[2][3], greg[1][3], greg[0][3]}),
	.pal_a(a[8:1]), .pal_we(gpal_we), .pal_d(dout), .pal_q(gpal_q),
	.spal_a(spal_b), .spal_q(spal_qb),
	.spr_rd(spr_rd), .spr_x(spr_x), .spr_y(spr_y), .spr_q(spr_q),
	.rd_req(m_req[2]), .rd_addr(m_addr[2]), .rd_ack(m_ack[2]), .rd_valid(m_valid[2]), .rd_data(m_q), .late(lay_late), .rgb(rgb_i)
);

// the mixer needs 10 clocks
localparam D = PD == 8 ? 1 : 2;
reg [2:0] hbd, vbd, hsd, vsd;
always @(posedge clk) if (ce) begin
	hbd <= {hbd[1:0], hb}; vbd <= {vbd[1:0], vb}; hsd <= {hsd[1:0], hs}; vsd <= {vsd[1:0], vs};
	rgb <= rgb_i; hblank <= hbd[D]; vblank <= vbd[D]; hsync <= hsd[D-1]; vsync <= vsd[D-1];
end

// ======== sound ========
// 33.333 MHz / 384 = 86804.6875 per second out of 57272726 clocks, both times 16
localparam [30:0] SCLK = 31'd916363616, SSTEP = MAME ? 31'd2777750 : 31'd1388875;
reg [30:0] sacc = 0;
wire       stick = !hold && sacc >= SCLK;
always @(posedge clk) if (!hold) sacc <= stick ? sacc - SCLK + SSTEP : sacc + SSTEP;
wire signed [15:0] ymz_snd;
wire        ymz_cs = io_cs && a[6:2] == 5'b01000;
wire        ymz_late;
wire [23:0] ymz_a;
wire        ymz_ok = ymz_a < 24'h300000;
wire [22:0] ymz_w = ymz_a[23:1] + 23'h100000;
ymz280b ymz
(
	.clk(clk), .reset(cpu_rst), .tick(stick),
	.wr(wr & ymz_cs & be[0]), .a0(a[1]), .din(dout[7:0]), .rd(rd_end & rw_old & a_old[23:20] == 4'hF & a_old[6:2] == 5'b01000), .dout(ymz_q),
	.rom_req(m_req[1]), .rom_addr(ymz_a), .rom_ack(m_ack[1]), .rom_valid(m_valid[1]), .rom_data(ymz_ok ? (ymz_a[0] ? m_q[15:8] : m_q[7:0]) : 8'd0),
	.snd(ymz_snd), .late(ymz_late)
);
assign m_addr[1] = {1'b0, ymz_w};
assign audio = hold && !MAME ? 16'sd0 : ymz_snd;

endmodule
