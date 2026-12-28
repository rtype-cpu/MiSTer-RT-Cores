//============================================================================
//  Nichibutsu quiz board of 1987: Hyhoo and Hyhoo 2
//
//  Z80 at 5 MHz, AY-3-8910 at 1.25 MHz, 8 bit DAC, blitter with a frame
//  buffer of 512 x 256 dots, gate array NB1413M3 for the inputs, the NMI and
//  the sample ROM.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,          // 40 MHz
	input             reset,
	input             pause,
	output            paused,       // the game stands still
	input             as_mame,      // for tests: the timing of MAME
	input             leap,         // for tests: this clock counts for four
	input             fast_blit,

	input             rom_wr,       // 00000-0ffff program, 10000-1ffff samples, 20000 pictures
	input      [21:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input             nv_wr,        // battery RAM
	input      [11:0] nv_addr,
	input       [7:0] nv_din,
	output      [7:0] nv_dout,
	output            nv_changed,   // the game writes to it

	input       [7:0] dsw_a, dsw_b,
	input       [7:0] in0, in1, in2, in_sys,
	input             osd_flip,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,      // 0 the picture of the board, 1 6 % and 2 12 % shorter

	output            ce_pix,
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

reg [4:0] div = 0;
always @(posedge clk) div <= div + (leap ? 5'd4 : 5'd1);
wire ce_dot = div[1:0] == 0;

// A pause starts and ends at the same place of the picture, so the game misses whole pictures and goes on
// exactly as without the pause. Two clocks after the tick, when no clock enable is near.
wire       vbl_tick;
reg        hold = 0;
reg  [1:0] tick_old = 0;
always @(posedge clk) begin
	tick_old <= {tick_old[0], vbl_tick};
	if (tick_old[1]) hold <= pause;
	if (reset) hold <= 0;
end
assign paused = hold;
wire run   = ~hold | reset;
wire cen_p = run & div[2:0] == 0;
wire cen_n = run & div[2:0] == 4;
wire cen_ay = run & div == 4;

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
wire io_rd  = ~iorq_n & ~rd_n & m1_n;
wire iack   = ~iorq_n & ~m1_n;
reg  io_wr_old = 0;
always @(posedge clk) io_wr_old <= io_wr;
wire out = io_wr & ~io_wr_old;      // one clock
wire [7:0] port = a[7:0];

wire [7:0] main_q, ram_q, voice_q;
wire       ram_we = mem_we & (a[15:12] == 4'hf);
dpram #(16) main_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[21:16] == 0), .a_dout(),
	.b_addr(a), .b_dout(main_q));
tdpram #(12) ram (.clk(clk), .a_addr(a[11:0]), .a_din(dout), .a_we(ram_we), .a_dout(ram_q),
	.b_addr(nv_addr), .b_din(nv_din), .b_we(nv_wr), .b_dout(nv_dout));
assign nv_changed = ram_we;

// The samples are read with IN: the low half of the address is the high half of the port address
reg  [7:0] ctrl = 0;                // port b0: 0 medal, 1 coin counter, 4 sample bank, 5 NMI on, 6 picture bank
dpram #(16) voice_rom (.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[21:16] == 1), .a_dout(),
	.b_addr({ctrl[4], a[6:0], a[15:8]}), .b_dout(voice_q));

////////////////////   PORTS   ////////////////////

reg  [7:0] in_sel = 8'hff, romsel = 0, dac = 0;
reg  [7:0] clut[0:15];

always @(posedge clk) begin
	if (out) case (port[7:4])
		4'ha: in_sel <= dout;
		4'hb: ctrl <= dout;
		4'hc: clut[port[3:0]] <= dout;
		4'hd: dac <= dout;
		4'he: romsel <= dout;
		default: ;
	endcase
	if (reset) begin in_sel <= 8'hff; ctrl <= 0; dac <= 0; romsel <= 0; end
end

wire        blit_busy, flip, show;
wire [15:0] src;
wire  [7:0] ay_q;
reg  [15:0] cpu_word = 0;

// For tests: MAME reads a port half a microsecond before the end of the bus cycle
reg [4:0] busy_age = 0, busy_lag = 5'd6;
always @(posedge clk) busy_age <= blit_busy ? busy_lag : busy_age > (leap ? 5'd4 : 5'd1) ? busy_age - (leap ? 5'd4 : 5'd1) : 5'd0;
wire busy_seen = as_mame ? busy_age != 0 : blit_busy;

always @(posedge clk) begin
	din <= 8'hff;
	if (iack) din <= 8'hff;
	else if (~iorq_n) begin
		casez (port)
			8'b0???????: din <= voice_q;
			8'h81:       din <= ay_q;
			8'h9?:       din <= {in_sys[7:1], ~busy_seen};
			8'ha?:       din <= (in_sel[0] ? 8'hff : in0) & (in_sel[1] ? 8'hff : in1);
			8'hb?:       din <= in_sel[2] ? 8'hff : in2;
			8'he?:       din <= port[0] ? cpu_word[15:8] : cpu_word[7:0];
			default: ;
		endcase
	end
	else din <= (a[15:12] == 4'hf) ? ram_q : main_q;
end

////////////////////   INTERRUPTS   ////////////////////

// MAME: exactly 60 Hz, starting with the reset
reg [20:0] frame = 0;
reg  [5:0] frame_lead = 6'd6;
wire [20:0] frame_step = leap ? 21'd12 : 21'd3;
wire frame_end = frame >= 21'd2000000 - frame_step;
always @(posedge clk) if (run) frame <= reset ? {15'd0, frame_lead} : frame_end ? frame + frame_step - 21'd2000000 : frame + frame_step;
wire irq_tick = as_mame ? frame_end : vbl_tick;

always @(posedge clk) begin
	if (irq_tick & run) irq <= 1;
	// Both programs read port d0 at the end of the interrupt routine and before they wait
	// for the next one: that clears the request. MAME clears it when the processor takes it.
	if (as_mame ? iack : io_rd & port[7:4] == 4'hd) irq <= 0;
	if (reset) irq <= 0;
end

// 20 MHz / 256 / 10
reg [12:0] nmi_cnt = 0;
always @(posedge clk) if (run) begin
	if (nmi != 0) nmi <= nmi - 1'd1;
	nmi_cnt <= nmi_cnt - (leap ? 13'd4 : 13'd1);
	if (nmi_cnt < (leap ? 13'd4 : 13'd1)) begin
		nmi_cnt <= nmi_cnt + (leap ? 13'd5116 : 13'd5119);
		if (ctrl[5]) nmi <= 5'd31;
	end
	if (reset) begin nmi_cnt <= 13'd7167; nmi <= 0; end
end

////////////////////   PICTURE   ////////////////////

wire        blit_rd;
wire [20:0] blit_addr;
wire [15:0] fb_addr;
wire [31:0] fb_din, fb_q, view_q;
wire        fb_we;
wire  [3:0] ca1, ca2;

// What is behind the last ROM reads as ff
reg         owner = 0, active = 0, cpu_want = 0;
wire        rd_ok = active & mem_rd_ok;
wire [15:0] rd_q = {mem_rd_addr, 1'b0} < pic_top ? mem_q : 16'hffff;
wire [20:0] cpu_addr = {ctrl[6], romsel[7:6], romsel[1:0], src};

blitter blitter
(
	.clk(clk), .reset(reset), .run(run), .instant(as_mame), .leap(leap), .fast(fast_blit),
	.wr(out & port[7:4] == 4'h9), .addr(port[2:0]), .din(dout), .romsel(romsel), .bank4(ctrl[6]), .src(src),
	.clut_addr1(ca1), .clut_addr2(ca2), .clut1(clut[ca1]), .clut2(clut[ca2]),
	.busy(blit_busy), .flip(flip), .show(show),
	.rom_rd(blit_rd), .rom_addr(blit_addr), .rom_q(rd_q), .rom_ok(rd_ok & ~owner),
	.fb_addr(fb_addr), .fb_din(fb_din), .fb_we(fb_we), .fb_q(fb_q)
);

// One word for the blitter, or the word the processor can read at ports e0 and e1
reg [20:0] cpu_addr_old = 0;
always @(posedge clk) begin
	cpu_addr_old <= cpu_addr;
	if (!active) begin
		if (cpu_want) begin active <= 1; owner <= 1; cpu_want <= 0; end
		else if (blit_rd & ~rd_ok) begin active <= 1; owner <= 0; end
	end
	else if (mem_rd_ok) begin
		active <= 0;
		if (owner) cpu_word <= rd_q;
	end
	if (cpu_addr != cpu_addr_old || reset) cpu_want <= 1;
end
assign mem_rd = active;
assign mem_rd_addr = owner ? fetch_addr : blit_addr;
reg [20:0] fetch_addr;
always @(posedge clk) if (!active) fetch_addr <= cpu_addr;

wire [9:0] h;
wire [8:0] v;
video_timing timing
(
	.clk(clk), .ce_dot(ce_dot), .leap(leap), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .ce_pix(ce_pix), .h(h), .v(v),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .vbl_tick(vbl_tick)
);

wire       turned = flip ^ osd_flip;
wire [8:0] vx = h[8:0] ^ {9{turned}};
wire [7:0] vy = v[7:0] ^ {8{turned}};
dpram #(16, 32) frame_buffer (.clk(clk), .a_addr(fb_addr), .a_din(fb_din), .a_we(fb_we), .a_dout(fb_q), .b_addr({vy, vx[8:1]}), .b_dout(view_q));

wire [15:0] dot = vx[0] ? view_q[15:0] : view_q[31:16];
always @(posedge clk) if (ce_pix)
	rgb <= show ? {dot[15:10], dot[15:14], dot[9:5], dot[9:7], dot[4:0], dot[4:2]} : 24'd0;

////////////////////   SOUND   ////////////////////

reg  [3:0] ay_reg = 0;
always @(posedge clk) if (out && port == 8'h83) ay_reg <= dout[3:0];
wire [9:0] ay_snd;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0)) ay      // AY-3-8910 levels with a 1 kOhm load, as in MAME
(
	.rst_n(~reset), .clk(clk), .clk_en(cen_ay), .addr(ay_reg), .cs_n(1'b0), .wr_n(~(out && port == 8'h82)), .din(dout), .sel(1'b1),
	.dout(ay_q), .sound(ay_snd), .A(), .B(), .C(), .sample(),
	.IOA_in(dsw_a), .IOA_out(), .IOA_oe(), .IOB_in(dsw_b), .IOB_out(), .IOB_oe()
);

// The sum goes through a capacitor: removes the constant part (about 10 Hz)
wire [16:0] mix = 17'd23 * ay_snd + {3'b000, dac, 6'd0};       // the balance of MAME
reg signed [31:0] level = 0;
wire signed [18:0] ac = $signed({2'b00, mix}) - $signed(level[31:13]);
always @(posedge clk) if (div == 0) begin
	level <= level + {{13{ac[18]}}, ac};
	audio <= ac > 32767 ? 16'sd32767 : ac < -32768 ? 16'sh8000 : ac[15:0];
end

endmodule
