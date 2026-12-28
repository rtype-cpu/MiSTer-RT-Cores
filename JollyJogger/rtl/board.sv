//============================================================================
//  Taito Jolly Jogger board (1981-82): Frog & Spiders, Jolly Jogger
//
//  Z80 at 3 MHz, AY-3-8910 at 1.79 MHz, characters and sprites as on
//  Galaxian and a picture memory of 24 KB with 8 colours.
//
//  clk is 24 MHz: 4 times the dot clock, 8 times the CPU clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // only the clocks in which the processor moves, to be faster
	output      [2:0] count_o,
	input             replay,       // take the interrupt from nmi_in, at MAME's times
	input             nmi_in,
`endif
	input             reset,
	input             pause,
	input             fspider,      // Frog & Spiders, otherwise Jolly Jogger

	// 0000 program (32 KB)  8000 pictures and colours, see video.sv
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw1,
	input       [7:0] dsw2,
	input       [7:0] in_play,
	input       [7:0] in_system,

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [2:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
assign ce_pix = &count[1:0];
`ifdef VERILATOR
assign count_o = count;
`else
wire cpu_clk = clk;
`endif

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;

// Pause starts and ends at one point of the picture and leaves out the interrupts between,
// so the program goes on exactly as without it.
reg  run = 1;
always @(posedge clk) begin
	if (ce_pix && h == 9'd1 && v == 9'd128) run <= ~pause;
	if (!rst_n) run <= 1;
end
wire cen_p = (count == 3'd7) & run;
wire cen_n = (count == 3'd3) & run;

// 3.579545 MHz / 2
reg [25:0] ay_acc = 0;
reg        ay_cen = 0;
always @(posedge clk) begin
	ay_cen <= 0;
	if (run) begin
		if (ay_acc >= 26'd48000000 - 26'd3579545) begin
			ay_acc <= ay_acc - (26'd48000000 - 26'd3579545);
			ay_cen <= 1;
		end
		else ay_acc <= ay_acc + 26'd3579545;
	end
end

always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (&count && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        mreq_n, rd_n, wr_n;
reg         nmi = 0;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(mreq_n), .IORQ_n(), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock per write
wire wr_level = ~mreq_n & ~wr_n;
reg  wr_old = 0;
always @(posedge clk) wr_old <= wr_level;
wire wr = wr_level & ~wr_old;

//   8000-87FF work RAM           9000-93FF characters   A000-FFFF dots
//   8FF8 DSW1 / AY address       9800-983F column scroll and colour
//   8FF9 stick and buttons       9840-987F sprites
//   8FFA coins / AY data         98A0-98AF bullets (Frog & Spiders)
//   8FFC picture register        8FFD bit 0 coin lockout, others not known
//   8FFF DSW2
wire sel_ram  = a[15:11] == 5'b10000;
wire sel_reg  = a[15:3]  == 13'h11FF;
wire sel_char = a[15:10] == 6'b100100;
wire sel_attr = a[15:10] == 6'b100110;
wire sel_dots = a[15] & (a[14:13] != 2'd0);

`ifdef VERILATOR
wire vbl_start = replay ? nmi_in : ce_pix && h == 9'd383 && v == 9'd239;
`else
wire vbl_start = ce_pix && h == 9'd383 && v == 9'd239;
`endif

// With 9 credits or in free play the program shuts the coin slots, so that a new
// coin falls through without closing its switch.
reg       lockout = 0;
reg [1:0] coin_ok = 0;
wire [7:0] system = in_system & {4'hF, coin_ok, 2'b11};

reg [7:0] misc = 0;
always @(posedge clk) begin
	if (wr && sel_reg && a[2:0] == 3'd4) misc <= cpu_do;
	if (wr && sel_reg && a[2:0] == 3'd5) lockout <= cpu_do[0];
	if (!in_system[2]) coin_ok[0] <= ~lockout;
	if (!in_system[3]) coin_ok[1] <= ~lockout;
	if (!rst_n) begin misc <= 0; lockout <= 0; end

	if (vbl_start && run) nmi <= 1;
	if (!misc[7]) nmi <= 0;
end

// ---------------------------------------------------------------- memories

wire  [7:0] rom_q, ram_q, char_q, attr_q, dots0_q, dots1_q, dots2_q;
wire  [9:0] vid_vram_a;
wire  [7:0] vid_vram_q;
wire [12:0] vid_dots_a;
wire [23:0] vid_dots_q;

dpram #(15) rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[15]), .a_dout(),
	.b_addr(a[14:0]), .b_dout(rom_q)
);
dpram #(11) ram  (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(wr & sel_ram),  .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(10) attr (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(wr & sel_attr), .a_dout(attr_q), .b_addr(10'd0), .b_dout());
dpram #(10) vram (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(wr & sel_char), .a_dout(char_q), .b_addr(vid_vram_a), .b_dout(vid_vram_q));
dpram #(13) dots0 (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_dots & (a[14:13] == 2'd1)), .a_dout(dots0_q), .b_addr(vid_dots_a), .b_dout(vid_dots_q[7:0]));
dpram #(13) dots1 (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_dots & (a[14:13] == 2'd2)), .a_dout(dots1_q), .b_addr(vid_dots_a), .b_dout(vid_dots_q[15:8]));
dpram #(13) dots2 (.clk(clk), .a_addr(a[12:0]), .a_din(cpu_do), .a_we(wr & sel_dots & (a[14:13] == 2'd3)), .a_dout(dots2_q), .b_addr(vid_dots_a), .b_dout(vid_dots_q[23:16]));

always @(posedge clk) begin
	if      (!a[15])   cpu_di <= rom_q;
	else if (sel_ram)  cpu_di <= ram_q;
	else if (sel_char) cpu_di <= char_q;
	else if (sel_attr) cpu_di <= attr_q;
	else if (sel_dots) cpu_di <= (a[14:13] == 2'd1) ? dots0_q : (a[14:13] == 2'd2) ? dots1_q : dots2_q;
	else if (sel_reg) case (a[2:0])
		3'd0:    cpu_di <= dsw1;
		3'd1:    cpu_di <= in_play;
		3'd2:    cpu_di <= system;
		3'd7:    cpu_di <= dsw2;
		default: cpu_di <= 8'h00;
	endcase
	else cpu_di <= 8'h00;
end

// ---------------------------------------------------------------- picture

video video
(
	.clk(clk), .ce_pix(ce_pix), .fspider(fspider), .osd_flip(osd_flip), .h(h), .v(v),
	.flip_x(misc[0]), .flip_y(misc[1]), .pri(misc[2]), .bank(misc[5]), .dots_off(misc[6]),
	.rom_wr(rom_wr & rom_addr[15] & ~rom_addr[14]), .rom_addr(rom_addr[13:0]), .rom_data(rom_data),
	.attr_wr(wr & sel_attr & (a[9:8] == 2'd0)), .attr_a(a[7:0]), .attr_d(cpu_do),
	.vram_a(vid_vram_a), .vram_q(vid_vram_q), .dots_a(vid_dots_a), .dots_q(vid_dots_q),
	.rgb(rgb)
);

always @(posedge clk) if (ce_pix) begin
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

wire       ay_wr = wr & sel_reg & ((a[2:0] == 3'd0) | (a[2:0] == 3'd2));
wire [9:0] ay_sound;

// the chip plays a tone or noise period of 0 like 1; Frog & Spiders uses it
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay
(
	.rst_n(rst_n), .clk(clk), .clk_en(ay_cen),
	.bdir(ay_wr), .bc1(ay_wr & ~a[1]), .din(cpu_do),
	.sel(1'b1), .dout(), .sound(ay_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(),
	.IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors, so the level is centred slowly (4 Hz).
wire signed [16:0] raw = $signed({2'b00, ay_sound, 5'd0});
reg  signed [32:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[32:16]);
always @(posedge clk) if (ay_cen) level <= level + ac;
assign audio = !run ? 16'd0 : (ac > 17'sd32767) ? 16'h7FFF : (ac < -17'sd32768) ? 16'h8000 : ac[15:0];

endmodule
