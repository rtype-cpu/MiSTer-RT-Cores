//============================================================================
//  Nichibutsu board of 1989: Oh! Paipee
//
//  Z80 at 5 MHz, YM3812 at 2.5 MHz, 8 bit DAC, blitter with two frame buffers
//  of 512 x 256 dots, gate array NB1413M3 for the inputs, the NMI and the
//  sample ROM.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	input             as_mame,      // for tests: the rules of MAME
	input             use_busy,     // for tests: the program sees the blitter work, also with as_mame
	input             leap,         // for tests: this clock counts for four
	input             fast_blit,

	input             rom_wr,       // 00000-0ffff program, 10000-1ffff samples, 20000 pictures
	input      [21:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input       [7:0] dsw_a, dsw_b,
	input       [7:0] in_sys, in_p1, in_p2,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorten,

	output            ce_out,       // the picture is taken with this
	output reg [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio,

	// SDRAM
	output            mem_rd,
	output     [20:0] mem_rd_addr,
	input      [15:0] mem_q,
	input             mem_rd_ok,
	output            mem_wr,
	output     [21:0] mem_wr_addr,
	output      [7:0] mem_wr_data,
	input             mem_wr_ok
);

////////////////////   CLOCK ENABLES   ////////////////////

wire drawing;
reg [4:0] div = 0;
wire frozen = as_mame & drawing;    // for tests: MAME draws in no time
always @(posedge clk) if (~frozen) div <= div + (leap ? 5'd4 : 5'd1);
wire   ce_pix = div[1:0] == 0 & ~frozen;
// A pause begins and ends with the vertical blanking, so the program finds the same time in every picture
wire vbl_tick;
reg  held = 0;
always @(posedge clk) begin
	if (vbl_tick) held <= pause;
	if (reset) held <= 0;
end
wire hold   = as_mame ? pause : held;
wire run    = (~hold & ~frozen) | reset;
reg  [3:0] ydiv = 0;                // stands still in a pause
always @(posedge clk) if (run) ydiv <= ydiv + (leap ? 4'd4 : 4'd1);
wire cen_p  = run & ydiv[2:0] == 0;
wire cen_n  = run & ydiv[2:0] == 4;
wire cen_ym = run & ydiv == 0;

////////////////////   LOADING   ////////////////////

// The first 128K go to memory in the FPGA, the pictures to the SDRAM
wire       to_pic = rom_wr & (rom_addr[21:17] != 0);
reg        wr_busy = 0;
reg [21:0] wr_a;
reg  [7:0] wr_d;
reg [21:0] pic_top = 0;             // behind the last byte loaded
always @(posedge clk) begin
	if (mem_wr_ok) wr_busy <= 0;
	if (to_pic) begin
		wr_busy <= 1; wr_a <= rom_addr - 22'h20000; wr_d <= rom_data;
		pic_top <= rom_addr - 22'h1ffff;
	end
end
assign mem_wr = wr_busy;
assign mem_wr_addr = wr_a;
assign mem_wr_data = wr_d;
assign rom_wait = wr_busy;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         irq = 0;
reg   [7:0] din;
reg   [4:0] nmi = 0;

T80pa cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(cen_p), .CEN_n(cen_n), .WAIT_n(1'b1), .INT_n(~irq), .NMI_n(nmi == 0), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .A(a), .DI(din), .DO(dout)
);

wire mem_we = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n;
wire iack   = ~iorq_n & ~m1_n;
reg  io_wr_old = 0;
always @(posedge clk) io_wr_old <= io_wr;
wire out = io_wr & ~io_wr_old;      // one clock
wire [7:0] port = a[7:0];
wire out_blit = out & (port[7:3] == 5'b00100);

wire [7:0] main_q, ram_q, voice_q, clut_q, pal_lo_q, pal_hi_q;
wire       in_f = a[15:12] == 4'hf;
wire       ram_we = mem_we & in_f & a[11];
wire       clut_we = mem_we & in_f & (a[11:10] == 2'b00);
wire       pal_we = mem_we & in_f & (a[11:10] == 2'b01);
dpram #(16) main_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[21:16] == 0), .a_dout(),
	.b_addr(a), .b_dout(main_q));
dpram #(11) ram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(ram_we), .a_dout(ram_q), .b_addr(11'd0), .b_dout());

// The samples are read with IN: the low half of the address is the high half of the port address
reg  [7:0] ctrl = 0;                // port b0: 1 coin counter, 5 NMI on, 6-7 sample bank
reg  [7:0] layers = 0;              // port e0: 0 layer 1, 1 layer 2, 2-3 layer 1-2 with holes, 5 test of the second ROM
wire [16:0] voice_a = {ctrl[7:6], a[6:0], a[15:8]};
dpram #(16) voice_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[21:16] == 1), .a_dout(),
	.b_addr(voice_a[15:0]), .b_dout(voice_q));

// With bit 5 of port e0 the program adds up 128K of another ROM at the start, once, and compares
// the sum with 8374. How the board connects that ROM is not known. This gives the same sum.
wire [7:0] test_q = {7'd0, voice_a < 17'h08374};

////////////////////   PORTS   ////////////////////

reg  [7:0] dac = 0, scroll = 0;
reg  [6:0] table_sel = 0;
reg  [3:0] bank = 0;

always @(posedge clk) begin
	if (out) case (port[7:4])
		4'h4: table_sel <= dout[6:0];
		4'h6: bank <= dout[3:0];
		4'h7: scroll <= dout;
		4'hb: ctrl <= dout;
		4'hd: dac <= dout;
		4'he: layers <= dout;
		default: ;
	endcase
	if (reset) begin table_sel <= 0; bank <= 0; scroll <= 0; ctrl <= 0; dac <= 0; layers <= 0; end
end

wire blit_busy, flip, show;

// For tests: MAME reads a port half a microsecond before the end of the bus cycle
reg [4:0] busy_age = 0, busy_lag = 5'd6;
always @(posedge clk) if (run | blit_busy)
	busy_age <= blit_busy ? busy_lag : busy_age > (leap ? 5'd4 : 5'd1) ? busy_age - (leap ? 5'd4 : 5'd1) : 5'd0;
wire busy_seen = as_mame ? use_busy & (busy_age != 0) : blit_busy;

always @(posedge clk) begin
	din <= 8'hff;
	if (iack) din <= 8'hff;
	else if (~iorq_n) begin
		casez (port)
			8'b0???????: din <= layers[5] ? test_q : voice_a[16] ? 8'hff : voice_q;
			8'h9?:       din <= {in_sys[7:1], ~busy_seen};
			8'ha?:       din <= in_p1;
			8'hb?:       din <= in_p2;
			8'hf?:       din <= port[0] ? dsw_b : dsw_a;
			default: ;
		endcase
	end
	else if (!in_f) din <= main_q;
	else casez (a[11:10])
		2'b1?: din <= ram_q;
		2'b01: din <= a[0] ? pal_hi_q : pal_lo_q;
		2'b00: din <= clut_q;
	endcase
end

////////////////////   INTERRUPTS   ////////////////////

// MAME: exactly 60 Hz, starting with the reset
reg [20:0] frame = 0, frame_from = 0;
reg  [8:0] nmi_div_from = 0;
wire [20:0] frame_step = leap ? 21'd12 : 21'd3;
wire frame_end = frame >= 21'd2000000 - frame_step;
always @(posedge clk) if (run) frame <= reset ? frame_from : frame_end ? frame + frame_step - 21'd2000000 : frame + frame_step;
wire irq_tick = as_mame ? frame_end & run : vbl_tick;

always @(posedge clk) begin
	if (irq_tick & run) irq <= 1;
	// The program writes to port f0 at the end of the interrupt routine and before it allows
	// interrupts: that clears the request. MAME clears it when the processor takes it.
	if (as_mame ? iack : out & port == 8'hf0) irq <= 0;
	if (reset) irq <= 0;
end

// 20 MHz / 256 goes to a counter of 4 bits, which starts at the high half of port 0.
// The program writes 6 there: 7812.5 Hz.
reg [8:0] nmi_div = 0;
reg [3:0] nmi_cnt = 0, nmi_from = 0;
wire [9:0] nmi_next = nmi_div + (leap ? 10'd4 : 10'd1);
wire       ctrl_wr = out & port[7:4] == 4'hb;
// For tests: a write to port b0 counts half a microsecond earlier in MAME
reg [4:0] nmi_age = 5'd31, nmi_kill = 0;
always @(posedge clk) begin
	if (run) begin
		if (nmi != 0) nmi <= nmi - 1'd1;
		nmi_div <= nmi_next[8:0];
		if (nmi_next[9]) begin
			nmi_cnt <= nmi_cnt == 4'd15 ? (as_mame ? 4'd0 : nmi_from) : nmi_cnt + 1'd1;
			if (nmi_cnt == 4'd14) begin
				nmi_age <= 0;
				if (ctrl_wr ? dout[5] : ctrl[5]) nmi <= 5'd31;
			end
		end
		else if (nmi_age < 5'd24) nmi_age <= nmi_age + (leap ? 5'd4 : 5'd1);
		if (nmi_kill != 0) nmi_kill <= nmi_kill - 1'd1;
		if (as_mame & ctrl_wr & nmi_age < 5'd17 & dout[5] != ctrl[5]) begin
			nmi <= dout[5] ? 5'd31 : 5'd0; nmi_kill <= dout[5] ? 5'd0 : 5'd16;
		end
	end
	if (out && port == 8'h00) begin nmi_from <= dout[7:4]; nmi_cnt <= dout[7:4]; end
	if (reset) begin nmi_div <= nmi_div_from; nmi_cnt <= nmi_div_from[8] ? 4'd0 : 4'd1; nmi_from <= 0; nmi <= 0; end
end

////////////////////   PICTURE   ////////////////////

wire        blit_rd;
wire [19:0] blit_addr;
wire [15:0] fb1_addr, fb2_addr, fb1_din, fb2_din, fb1_q, fb2_q, view1, view2;
wire        fb1_we, fb2_we;
wire [10:0] ca1, ca2;
wire  [7:0] clut1, clut2;

// The two copies of the colour tables are read together
wire [10:0] clut_a = {table_sel, a[3:0]};
dpram #(11) clut_a_ram (.clk(clk), .a_addr(clut_a), .a_din(dout), .a_we(clut_we), .a_dout(clut_q), .b_addr(ca1), .b_dout(clut1));
dpram #(11) clut_b_ram (.clk(clk), .a_addr(clut_a), .a_din(dout), .a_we(clut_we), .a_dout(), .b_addr(ca2), .b_dout(clut2));

// Nothing answers behind the last ROM; MAME has 0 there
wire [15:0] rd_q = {mem_rd_addr, 1'b0} < pic_top ? mem_q : {16{~as_mame}};
reg active = 0;
always @(posedge clk) active <= active ? ~mem_rd_ok : blit_rd & ~mem_rd_ok;
assign mem_rd = active;
reg [19:0] fetch_addr;
always @(posedge clk) if (!active) fetch_addr <= blit_addr;
assign mem_rd_addr = {1'b0, fetch_addr};
wire stale = fetch_addr != blit_addr;     // the program started again in the middle

blitter blitter
(
	.clk(clk), .reset(reset), .run(run), .instant(as_mame), .leap(leap), .fast(fast_blit),
	.wr(out_blit), .addr(port[2:0]), .din(dout), .bank(bank), .table_sel(table_sel), .layers(layers), .scroll(scroll),
	.clut_addr1(ca1), .clut_addr2(ca2), .clut1(clut1), .clut2(clut2),
	.busy(blit_busy), .drawing(drawing), .flip(flip), .show(show),
	.rom_rd(blit_rd), .rom_addr(blit_addr), .rom_q(rd_q), .rom_ok(active & mem_rd_ok & ~stale),
	.fb1_addr(fb1_addr), .fb2_addr(fb2_addr), .fb1_din(fb1_din), .fb2_din(fb2_din),
	.fb1_we(fb1_we), .fb2_we(fb2_we), .fb1_q(fb1_q), .fb2_q(fb2_q)
);

wire [9:0] h, x;                    // x: the dot shown
wire [8:0] v;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .shorten(shorten), .ce_out(ce_out), .x(x), .h(h), .v(v),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .vbl_tick(vbl_tick)
);

wire [8:0] vx = x[8:0] ^ {9{~flip}};
wire [7:0] vy = v[7:0] ^ {8{~flip}};
wire [7:0] vy2 = vy + scroll;
dpram #(16, 16) layer1 (.clk(clk), .a_addr(fb1_addr), .a_din(fb1_din), .a_we(fb1_we), .a_dout(fb1_q), .b_addr({vy, vx[8:1]}), .b_dout(view1));
dpram #(16, 16) layer2 (.clk(clk), .a_addr(fb2_addr), .a_din(fb2_din), .a_we(fb2_we), .a_dout(fb2_q), .b_addr({vy2, vx[8:1]}), .b_dout(view2));

wire [7:0] dot1 = vx[0] ? view1[7:0] : view1[15:8];
wire [7:0] dot2 = vx[0] ? view2[7:0] : view2[15:8];
wire [7:0] dot  = dot2 == 8'hff ? dot1 : dot2;

// Palette: red in the first byte, green and blue in the second
wire [7:0] pal_lo, pal_hi;
dpram #(8) palette_lo (.clk(clk), .a_addr(a[8:1]), .a_din(dout), .a_we(pal_we & ~a[0]), .a_dout(pal_lo_q), .b_addr(dot), .b_dout(pal_lo));
dpram #(8) palette_hi (.clk(clk), .a_addr(a[8:1]), .a_din(dout), .a_we(pal_we &  a[0]), .a_dout(pal_hi_q), .b_addr(dot), .b_dout(pal_hi));

always @(posedge clk) if (ce_out)
	rgb <= show ? {{2{pal_lo[3:0]}}, {2{pal_hi[7:4]}}, {2{pal_hi[3:0]}}} : 24'd0;

////////////////////   SOUND   ////////////////////

wire signed [15:0] fm;
wire ym_wr = out & (port[7:4] == 4'h8);
jtopl #(.OPL_TYPE(2)) ym3812
(
	.rst(reset), .clk(clk), .cen(cen_ym), .din(dout), .addr(a[0]),
	.cs_n(~ym_wr), .wr_n(~ym_wr), .dout(), .irq_n(), .snd(fm), .sample()
);

// The sum goes through a capacitor: removes the constant part (about 10 Hz)
// FM x 0.75, samples x 115: the relation in MAME, 0.6 dB louder; the mix of the board is not known
wire signed [17:0] fm3 = $signed({{2{fm[15]}}, fm}) + $signed({fm[15], fm, 1'b0});
wire signed [17:0] mix = $signed({{2{fm3[17]}}, fm3[17:2]}) + $signed({3'b000, dac, 7'd0}) - $signed({10'd0, dac}) - $signed({8'd0, dac, 2'd0}) - $signed({7'd0, dac, 3'd0});
reg signed [31:0] level = 0;
wire signed [18:0] ac = $signed(mix) - $signed(level[31:13]);
always @(posedge clk) if (div == 0 && ~frozen) begin
	level <= level + {{13{ac[18]}}, ac};
	audio <= ac > 32767 ? 16'sd32767 : ac < -32768 ? 16'sh8000 : ac[15:0];
end

endmodule
