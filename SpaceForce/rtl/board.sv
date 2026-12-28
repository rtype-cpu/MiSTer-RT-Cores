//============================================================================
//  Venture Line Space Force (1980) and its other versions
//
//  8085A with a 6.144 MHz crystal (3.072 MHz inside), 8035 for the sound at
//  3.072 MHz, three SN76496 at 768 kHz.
//
//  clk is 24.576 MHz: 4 times the dot clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
	input             reset,
	input             pause,

	// 0000 main program (16 KB, 2000-27FF empty)  4000 sound program (2 KB, twice)
	// 5000 red (4 KB)  6000 green  7000 blue
	input             rom_wr,
	input      [14:0] rom_addr,
	input       [7:0] rom_data,

	input             meteors,      // interrupt and flip are on other outputs of the LS259
	input       [7:0] dsw,          // port 7000
	input       [7:0] in_p1,        // port 7001, active low
	input       [7:0] in_p2,        // port 7002, active low, bit 6 comes from the board

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg  [2:0] rgb,          // red, green, blue
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [1:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div == 2'd3);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Pause begins and ends only behind the last line of the picture, just before the
// blanking. So it lasts a whole number of pictures, the beam is at the same place
// again afterwards and the game goes on as if there had been no pause. All clocks
// below divide a picture (405504 clocks) without rest or stand still.
reg hold = 0;
always @(posedge clk) begin
	if (ce_pix && v == 9'd223 && h == 9'd260) hold <= pause;
	if (reset) hold <= 0;
end
wire vb_cpu = vb & ~hold;                           // it was low when the pause began

// T state of the 8085: 8 clocks. Clock of the sound chips: 32 clocks. Machine
// cycle of the 8035, 15 of its clocks: 120 clocks.
reg       reset_n = 0;
reg [4:0] cnt = 0;
reg [6:0] scnt = 0;
wire      m_cen  = (cnt[2:0] == 3'd7) & ~hold;
wire      sn_cen = (&cnt) & ~hold;
wire      s_cen  = (scnt == 7'd119) & ~hold;
always @(posedge clk) begin
	cnt <= cnt + 1'd1;
	if (~hold) scnt <= (scnt == 7'd119) ? 7'd0 : scnt + 1'd1;
	if (reset) begin reset_n <= 0; cnt <= 0; scnt <= 0; end
	else if (&cnt) reset_n <= 1;
end

// ---------------------------------------------------------------- 8085

wire [15:0] ma;
wire  [7:0] mdo;
reg   [7:0] mdi;
wire        mwr, irq;
i8085 main_cpu
(
	.clk(clk), .cen(m_cen), .reset_n(reset_n),
	.addr(ma), .dout(mdo), .din(mdi), .rd(), .wr(), .io(), .wr_stb(mwr),
	.trap(1'b0), .rst75(irq), .rst65(1'b0), .rst55(1'b0), .sid(1'b0), .sod(), .fetch()
);

wire sel_rom  = (ma[15:14] == 2'b00);               // 0000
wire sel_ram  = (ma[15:10] == 6'b010000);           // 4000
wire sel_io   = (ma[15:4]  == 12'h700);             // 7000
wire sel_code = (ma[15:10] == 6'b100000);           // 8000
wire sel_attr = (ma[15:10] == 6'b100100);           // 9000
wire sel_move = (ma[15:10] == 6'b101000);           // A000

// LS259 at 7008-700F. Space Force: 3 flip (low active), 6 interrupt. Meteors: 6 flip,
// 5 interrupt. What the others do is not known.
reg  [7:0] latch;
reg  [7:0] sound_code;                              // 7000
reg        sound_int_n;                             // 7001 bit 3
always @(posedge clk) begin
	if (mwr && sel_io) begin
		if (ma[3]) latch[ma[2:0]] <= mdo[0];
		if (ma[3:0] == 4'd0) sound_code  <= mdo;
		if (ma[3:0] == 4'd1) sound_int_n <= mdo[3];
	end                                             // 7002: lamps and coin counters
	if (!reset_n) begin latch <= 0; sound_code <= 0; sound_int_n <= 1; end
end
wire   flip = meteors ? ~latch[6] : ~latch[3];
assign irq  = vb_cpu & (meteors ? latch[5] : latch[6]);

wire [7:0] rom_q, ram_q, code_cq, attr_cq, move_cq, code_q, attr_q, move_q;
wire [9:0] va;
dpram #(14) main_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[14]), .a_dout(), .b_addr(ma[13:0]), .b_dout(rom_q));
dpram #(10) main_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_ram),  .a_dout(ram_q),   .b_addr(10'd0), .b_dout());
dpram #(10) code_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_code), .a_dout(code_cq), .b_addr(va), .b_dout(code_q));
dpram #(10) attr_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_attr), .a_dout(attr_cq), .b_addr(va), .b_dout(attr_q));
dpram #(10) move_ram (.clk(clk), .a_addr(ma[9:0]), .a_din(mdo), .a_we(mwr & sel_move), .a_dout(move_cq), .b_addr(va), .b_dout(move_q));

always @(posedge clk)
	mdi <= sel_rom ? rom_q : sel_ram ? ram_q : sel_code ? code_cq : sel_attr ? attr_cq : sel_move ? move_cq :
	       !sel_io ? 8'h00 : (ma[3:0] == 4'd0) ? dsw : (ma[3:0] == 4'd1) ? in_p1 :
	       (ma[3:0] == 4'd2) ? {in_p2[7], ~vb_cpu, in_p2[5:0]} : 8'h00;

// ---------------------------------------------------------------- picture

wire [2:0] colour;
video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .flip(flip), .osd_flip(osd_flip), .h(h), .v(v),
	.rom_wr(rom_wr & rom_addr[14] & (rom_addr[13:12] != 2'd0)),
	.rom_addr({rom_addr[13:12] - 2'd1, rom_addr[11:0]}), .rom_data(rom_data),
	.ram_a(va), .code_q(code_q), .attr_q(attr_q), .move_q(move_q),
	.rgb(colour)
);

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 3'd0 : colour;
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- 8035 and sound
// P1 is the byte for the sound chips, P2 bits 6, 5 and 4 select one. After every
// byte the program waits for T0 to go low and high again: that is READY of the
// chips, open collector outputs tied together. P2 bit 7 opens the latch with the
// sound code to the bus.

wire [11:0] sa;
wire  [7:0] sound_q, p1, p2;
wire  [2:0] ready;
dpram #(11) sound_rom
(
	.clk(clk),
	.a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[14:11] == 4'b1000)), .a_dout(),
	.b_addr(sa[10:0]), .b_dout(sound_q)
);
i8035 sound_cpu
(
	.clk(clk), .cen(s_cen), .hold(hold), .reset_n(reset_n),
	.rom_a(sa), .rom_q(sound_q),
	.int_n(sound_int_n), .t0(&ready), .t1(1'b0),
	.bus_in(p2[7] ? 8'hFF : sound_code), .bus_out(),
	.p1_in(8'hFF), .p1_out(p1), .p2_in(8'hFF), .p2_out(p2), .xa(), .xwr()
);

wire [14:0] snd1, snd2, snd3;
sn76496 sn1 (.clk(clk), .cen(sn_cen), .hold(hold), .reset_n(reset_n), .ce_n(p2[6]), .din(p1), .ready(ready[0]), .sound(snd1));
sn76496 sn2 (.clk(clk), .cen(sn_cen), .hold(hold), .reset_n(reset_n), .ce_n(p2[5]), .din(p1), .ready(ready[1]), .sound(snd2));
sn76496 sn3 (.clk(clk), .cen(sn_cen), .hold(hold), .reset_n(reset_n), .ce_n(p2[4]), .din(p1), .ready(ready[2]), .sound(snd3));

// The three chips together, centred by a high pass of 7 Hz (coupling capacitor,
// its value is not known). Louder than 16 bits is cut off.
reg         [16:0] sum = 0;
reg  signed [35:0] level = 0;
wire signed [18:0] ac = $signed({2'b00, sum}) - $signed(level[35:17]);
reg  signed [18:0] scaled;
always @(posedge clk) begin
	sum <= {2'd0, snd1} + {2'd0, snd2} + {2'd0, snd3};
	if (sn_cen && reset_n) level <= level + {{17{ac[18]}}, ac} * 36'sd8;
	if (reset) level <= 0;
	scaled <= ac;                                   // as loud as MAME, highest peak in the runs 28130
end
assign audio = hold ? 16'd0 : (scaled > 19'sd32767) ? 16'h7FFF : (scaled < -19'sd32768) ? 16'h8000 : scaled[15:0];

endmodule
