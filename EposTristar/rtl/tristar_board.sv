//============================================================================
//  Epos Tristar 8000 and Tristar 9000 boards
//
//  Tristar 8000: Megadon, Catapult, The Glob, IGMO, Eeekk!
//  Tristar 9000: The Dealer, Revenger '84, Beastie Feastie
//
//  The Tristar 8000 follows the schematic in the IGMO manual. No schematic of
//  the Tristar 9000 is known. Its video timing, interrupt and watchdog are
//  taken from the Tristar 8000 and its CPU runs without wait states.
//
//  clk is 8 times the pixel clock: 44 MHz (8000) or 44.2368 MHz (9000).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The processor waits for its slot at the screen memory, from the Tristar 8000 schematic; MAME
// does not model this.
//
// The watchdog resets the board after 15 screens, from the Tristar 8000 schematic.
module tristar_board #(parameter [2:0] STEP = 3'd1)   // more than 1 only to speed up simulation
(
	input             clk,
	input             reset,
	input             pause,
	output            stopped,      // the program stands still
	input             t9000,        // Tristar 9000
	input             no_wait,      // leave out the wait states of the Tristar 8000

	// 0000-7FFF program, 8000-801F colour PROM
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] in_system,    // 8000: port 1 with bit 0 for the coin input itself
	input       [7:0] in_a,         // 8000: port 2, 9000: first set of inputs
	input       [7:0] in_b,         // 9000: second set of inputs
	output reg  [3:0] lamps,        // start 1, start 2, coin counter, colour bank

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio,        // signed

	// saved memory of the Tristar 9000
	input      [11:0] nv_addr,
	input       [7:0] nv_din,
	input             nv_we,
	output      [7:0] nv_dout,
	output reg        nv_dirty
);

// ---------------------------------------------------------------- clocks

reg [2:0] div = 0;
always @(posedge clk) div <= div + STEP;
assign ce_pix = (div == 3'd0 - STEP);

wire [8:0] h, v;
wire       hb, vb, hs, vs, v256;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .v256(v256), .hsync(hs), .vsync(vs)
);

// The CPU clock is the lowest bit of the line counter, upside down.
// Pause stops the board and lets it go on at one place, below the picture and
// before the interrupt, so that the game goes on as if nothing had happened.
reg  rst_n = 0;
reg  run = 1;
always @(posedge clk) begin
	if (!rst_n) run <= 1;
	else if (ce_pix && v == 9'd252 && h == 9'd1) run <= ~pause;
end
assign stopped = ~run | ~rst_n;
wire cpu_cen_p = ce_pix &  h[0] & run;
wire cpu_cen_n = ce_pix & ~h[0] & run;
wire ay_cen    = ce_pix & (h[2:0] == 3'd7) & run;

// ---------------------------------------------------------------- reset and watchdog
// A 4 bit counter counts screens and the program clears it. The last count
// holds the board in reset until the next screen.

reg  [3:0] wd_cnt;
reg        v256_old;
wire       wd_clear;
wire       wd_reset = (wd_cnt == 4'd15) & ~v256;
always @(posedge clk) begin
	v256_old <= v256;
	if (reset || wd_clear) wd_cnt <= 0;
	else if (v256 && !v256_old && run) wd_cnt <= wd_cnt + 1'd1;
end
always @(posedge clk) rst_n <= ~(reset | wd_reset);

// ---------------------------------------------------------------- CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n;
reg         wait_n, int_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(cpu_cen_p), .CEN_n(cpu_cen_n),
	.WAIT_n(wait_n), .INT_n(int_n), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// The interrupt comes with the vertical sync and stays until it is taken (U62).
always @(posedge clk) begin
	if (!rst_n || (!iorq_n && !m1_n)) int_n <= 1;
	else if (v256 && !v256_old && run) int_n <= 0;
end

// Screen memory gives the CPU the first half of every 8 pixels. An access
// waits for that slot (the other half of U62).
wire vram_sel = a[15] & iorq_n;
reg  slot;
always @(posedge clk) begin
	if (!vram_sel) slot <= 0;
	else if (ce_pix && h[2:0] == 3'd7 && run) slot <= 1;
end
always @(*) wait_n = ~(vram_sel & ~slot) | t9000 | no_wait;

wire mem_wr = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n & m1_n;
wire io_rd  = ~iorq_n & ~rd_n & m1_n;
reg  io_wr_old;
always @(posedge clk) io_wr_old <= io_wr;
wire io_wr_new = io_wr & ~io_wr_old;

// ---------------------------------------------------------------- Tristar 9000 ports

wire p_pal  = (a[7:4] == 4'h0);
wire p_ppi  = (a[7:2] == 6'b000100);
wire p_key  = (a[7:0] >= 8'h20) && (a[7:0] <= 8'h24);
wire p_ayw  = (a[7:0] == 8'h34);
wire p_ayr  = (a[7:0] == 8'h38);
wire p_aya  = (a[7:0] == 8'h3C);
wire p_wd9  = (a[7:0] == 8'h40);

// The write address, not the data, steps the decryption key.
reg [1:0] key;
always @(posedge clk) begin
	if (!rst_n) key <= 0;
	else if (io_wr_new && t9000 && p_key) key <= a[2] ? key + 1'd1 : key - 1'd1;
end

// 8255: port A reads the inputs, port C selects the inputs and the half of U4
reg [7:0] ppi_c;
always @(posedge clk) begin
	if (!rst_n) ppi_c <= 8'h60;
	else if (io_wr_new && t9000 && p_ppi) begin
		if (a[1:0] == 2'd2) ppi_c <= cpu_do;
		if (a[1:0] == 2'd3) begin
			if (cpu_do[7]) ppi_c <= 0;
			else ppi_c[cpu_do[3:1]] <= cpu_do[0];
		end
	end
end
wire       coin_in;
wire [7:0] ppi_a = (ppi_c[5] ? 8'hFF : in_a) & (ppi_c[6] ? 8'hFF : {in_b[7], ~coin_in, in_b[5:0]});

// ---------------------------------------------------------------- program ROM

wire [14:0] rom_a = (t9000 && a[14:13] == 2'b11) ? {2'b11, ppi_c[0], a[11:0]} : a[14:0];
wire  [7:0] rom_q;
dpram #(15) rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[15]), .a_dout(),
	.b_addr(rom_a), .b_dout(rom_q)
);

// Four data scramblings. The upper 4 KB always use the first one.
wire [7:0] x  = rom_q ^ 8'hBD;
wire [7:0] k0 = {x[2], x[6], x[4], x[0], x[5], x[7], x[1], x[3]};
wire [7:0] k1 = k0 ^ 8'h01;
reg  [7:0] plain;
always @(*) begin
	case ((a[14:13] == 2'b11) ? 2'd0 : key)
		2'd0: plain = k0;
		2'd1: plain = {k0[7], k0[5], k0[4], k0[6], k0[3], k0[2], k0[1], k0[0]};
		2'd2: plain = {k1[7], k1[6], k1[5], k1[4], k1[3], k1[0], k1[2], k1[1]};
		2'd3: plain = {k1[7], k1[5], k1[4], k1[6], k1[3], k1[0], k1[2], k1[1]};
	endcase
end

// ---------------------------------------------------------------- work RAM
// 2 KB at 7800 (8000) or 4 KB with battery at 7000 (9000)

wire       ram_sel = ~a[15] & (&a[14:12]) & (a[11] | t9000);
wire       ram_we  = mem_wr & ram_sel;
wire [7:0] ram_q;
wire [11:0] ram_a = nv_we ? nv_addr : {a[11] & t9000, a[10:0]};
dpram #(12) ram
(
	.clk(clk),
	.a_addr(ram_a), .a_din(nv_we ? nv_din : cpu_do), .a_we(ram_we | nv_we), .a_dout(ram_q),
	.b_addr(nv_addr), .b_dout(nv_dout)
);
always @(posedge clk) nv_dirty <= ram_we & t9000;

// ---------------------------------------------------------------- screen memory

wire  [7:0] vram_q, vid_q;
reg  [14:0] vid_a;
dpram #(15) vram
(
	.clk(clk),
	.a_addr(a[14:0]), .a_din(cpu_do), .a_we(mem_wr & a[15]), .a_dout(vram_q),
	.b_addr(vid_a), .b_dout(vid_q)
);

// One counter runs through 136 x 236 bytes, 2 pixels each, the left pixel in
// the low half. The Tristar 9000 can turn the picture. Turned, the counter
// runs backwards and the halves change places.
localparam [14:0] LAST = 15'd32095;
wire       flip9;
wire       flip = (t9000 & flip9) ^ osd_flip;
reg        flip_now;
reg  [7:0] pair;
wire [8:0] h1 = h + 1'd1;
wire       fetch = ~vb & (h1 >= 9'd36) & (h1 <= 9'd307) & ~h1[0];
always @(posedge clk) begin
	if (v256) begin
		flip_now <= flip;
		vid_a <= flip ? LAST : 15'd0;
	end
	else if (ce_pix && fetch) begin
		pair  <= vid_q;
		vid_a <= flip_now ? vid_a - 1'd1 : vid_a + 1'd1;
	end
end
wire [3:0] pen = (h[0] ^ flip_now) ? pair[7:4] : pair[3:0];

// ---------------------------------------------------------------- colours
// 8000: PROM with two banks. 9000: 16 colours written by the program.
// Resistors: red and green 240, 510, 1000 ohm, blue 240, 510 ohm.

reg [7:0] pal[32];
wire      pal_we = io_wr_new & t9000 & p_pal;
always @(posedge clk) begin
	if (rom_wr && rom_addr[15:5] == 11'h400) pal[rom_addr[4:0]] <= rom_data;
	else if (pal_we) pal[{1'b0, a[3:0]}] <= cpu_do;
end
wire [7:0] c = pal[{lamps[3] & ~t9000, pen}];
wire [7:0] red   = (c[7] ? 8'h92 : 8'h00) + (c[6] ? 8'h4A : 8'h00) + (c[5] ? 8'h23 : 8'h00);
wire [7:0] green = (c[4] ? 8'h92 : 8'h00) + (c[3] ? 8'h4A : 8'h00) + (c[2] ? 8'h23 : 8'h00);
wire [7:0] blue  = (c[1] ? 8'hAD : 8'h00) + (c[0] ? 8'h52 : 8'h00);

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : {red, green, blue};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- Tristar 8000 ports
// Only A0 and A1 select a port. A2 tells the sound chip address from data.

assign wd_clear = io_wr & (t9000 ? p_wd9 : (a[1:0] == 2'd0));

always @(posedge clk) begin
	if (!rst_n) lamps <= 0;
	else if (io_wr_new && !t9000 && a[1:0] == 2'd1) lamps <= cpu_do[3:0];
end

// The coin switch is bit 0 of port 1 (8000) or bit 6 of the second set (9000).
coin_queue coin_queue
(
	.clk(clk), .reset(reset), .screen(v256 & ~v256_old & run), .run(run),
	.coin(t9000 ? ~in_b[6] : in_system[0]), .out(coin_in)
);

// A coin sets a flip-flop that the program clears.
reg coin, coin_old;
always @(posedge clk) begin
	coin_old <= coin_in;
	if (io_wr && run && !t9000 && a[1:0] == 2'd3) coin <= 0;
	else if (coin_in && !coin_old) coin <= 1;
	if (reset) coin <= 0;
end

// ---------------------------------------------------------------- sound

wire ay_data = io_wr & (t9000 ? p_ayw : (a[1:0] == 2'd2 && !a[2]));
wire ay_addr = io_wr & (t9000 ? p_aya : (a[1:0] == 2'd2 &&  a[2]));
wire ay_read = io_rd & t9000 & p_ayr;

wire [7:0] ay_q, ay_pb;
wire       ay_pb_oe;
wire [9:0] ay_sound;
wire       pb_flip = ay_pb_oe ? ay_pb[7] : 1'b1;
wire       pb_mux  = ay_pb_oe ? ay_pb[6] : 1'b1;
assign flip9 = pb_flip;

// COMP 7: the 16 levels of the AY-3-8912. A period of 0 sounds like 1.
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_data | ay_addr), .bc1(ay_addr | ay_read), .din(cpu_do),
	.sel(1'b1), .dout(ay_q), .sound(ay_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(pb_mux ? 8'hFF : dsw), .IOA_out(), .IOA_oe(),
	.IOB_in(8'hFF), .IOB_out(ay_pb), .IOB_oe(ay_pb_oe)
);

// A tone of period 0 or 1 is 43 kHz. Nobody hears it, but what is left of it
// after the 48 kHz sampling could be. The mean of now and half a period ago
// takes it out.
reg  [9:0] past[8];
integer    n;
always @(posedge clk) if (ay_cen) begin
	past[0] <= ay_sound;
	for (n = 1; n < 8; n = n + 1) past[n] <= past[n-1];
end
wire [10:0] smooth = ay_sound + past[7];

// The amplifier is coupled through capacitors, so the level is
// centred slowly (7 Hz).
reg signed [30:0] level = 0;
wire signed [16:0] raw = $signed({2'b00, smooth, 4'd0});
wire signed [16:0] ac  = raw - $signed(level[30:14]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = ~run ? 16'd0 : (ac > 17'sd32767) ? 16'h7FFF : (ac < -17'sd32768) ? 16'h8000 : ac[15:0];

// ---------------------------------------------------------------- CPU reads

always @(posedge clk) begin
	if (!iorq_n) begin
		if (!m1_n) cpu_di <= 8'hFF;
		else if (t9000) begin
			if (p_ayr) cpu_di <= ay_q;
			else if (p_ppi) case (a[1:0])
				2'd0:    cpu_di <= ppi_a;
				2'd2:    cpu_di <= ppi_c;
				default: cpu_di <= 8'hFF;
			endcase
			else cpu_di <= 8'hFF;
		end
		else case (a[1:0])
			2'd0: cpu_di <= dsw;
			2'd1: cpu_di <= {in_system[7:2], 1'b0, coin};
			2'd2: cpu_di <= in_a;
			2'd3: cpu_di <= 8'hFF;          // plug for later games, not fitted
		endcase
	end
	else if (a[15])   cpu_di <= vram_q;
	else if (ram_sel) cpu_di <= ram_q;
	else              cpu_di <= t9000 ? plain : rom_q;
end

endmodule
