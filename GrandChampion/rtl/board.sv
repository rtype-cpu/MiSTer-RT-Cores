//============================================================================
//  Grand Champion (Taito, 1981): CPU board and game board
//
//  clk is 49.152 MHz, 8 times the dot clock (18.432 MHz / 3) and 16 times the
//  clock of the two processors here. The sound board has its own crystal, see
//  sound.sv. Page numbers are those of the manual's PDF.
//
//  Simulation only (VERILATOR): `mame` does what MAME does where it differs from
//  the board. The clocks are separate, so that everything but the picture can stand still
//  while a picture is drawn from one moment, as MAME draws it. In the core `mame` is 0
//  and there is one clock.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The processor waits for the text memory until the blanking of the line, from the schematics
// (page 34); MAME does not model this.
//
// The fog is a white that rises along the line, from the schematics (page 45, its strength is
// estimated from the parts); MAME does not model it.
module board
(
	input             clk,
`ifdef VERILATOR
	input             ras_clk,      // counters and collisions
	input             pic_clk,      // picture
	input             aud_clk,      // analog part of the sound
	input             cpu_clk,
	input             bus_clk,
	input             snd_clk,
	input             snd_bus,
	output            cpu_go,
	output            bus_go,
	output            snd_go,
	input             mame,
	input       [1:0] skip,         // clocks to leave out, when nothing would happen in them
	input             scan,         // collisions count, for `mame`
`endif
	input             reset,
	input             pause,

	// 00000 main 16K, 04000 sub 16K, 08000 sound 8K, 0A000 pictures (video.sv), 14040 bytes
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] accel,
	input       [7:0] wheel,
	input       [7:0] dswa,
	input       [7:0] dswb,
	input       [7:0] in6,          // 7 coin A, 6 coin B (1 = coin), 5 service, 4 tilt, 2 high gear, 1 clear scores

	input             flip,         // added: turns the picture by 180 degrees
	input             low_rate,     // added: 15.754 kHz instead of 16.000 kHz
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input       [1:0] trim,
	input             dark,

	output            running,      // 0 in a pause
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

`ifndef VERILATOR
wire mame = 0, scan = 0;
wire [1:0] skip = 0;
wire ras_clk = clk, pic_clk = clk, cpu_clk = clk, bus_clk = clk;
`endif

// ---------------------------------------------------------------- clocks, page 34 and 39
// A line starts with the blanking: 128 dots, sync 48-79. The line counter steps with
// the sync. Lines 16-239 are the picture, 240-255 blank, 256-263 sync, 0-15 blank.
//
// "Line Rate (added)", not on the board: 390 dots x 260 lines instead of 384 x 264, for
// monitors that don't lock at 16.000 kHz. That is 15.754 kHz, and 60.592 Hz instead of 60.606.
// All clocks stay. Dot 16 of the blanking lasts 7 dots; nothing happens there. The lines 242,
// 243, 9 and 10 are left out, two before and two after the sync wherever V Position puts it.
// Both numbers of dots are even, so the processors keep their place to the dots.

reg [3:0] count = 0;
reg [8:0] h = 0, v = 9'd240;
reg       low = 0;                                            // changes with the position, see the end
reg [2:0] wait_h = 0;
wire      hold = low && (h == 9'd16) && (wait_h != 3'd6);
always @(posedge ras_clk) count <= count + 1'd1 + skip;
wire ce = (count[2:0] == 3'd7);
assign ce_pix = ce;
wire step_v = ce && (h == 9'd47);
always @(posedge ras_clk) if (ce) begin
	wait_h <= hold ? wait_h + 1'd1 : 3'd0;
	if (!hold) h <= (h == 9'd383) ? 9'd0 : h + 1'd1;
	if (h == 9'd47) v <= (v == 9'd263) ? 9'd0 : (low && (v == 9'd241 || v == 9'd8)) ? v + 9'd3 : v + 1'd1;
end
wire vbl       = (v < 9'd16) || (v >= 9'd240);
wire vbl_start = step_v && (v == 9'd239);
wire hbl       = (h >= 9'd2) && (h < 9'd120);                 // HBLANK of page 34

// A pause starts and ends at one point of the picture and so lasts whole pictures:
// afterwards the processors stand to the picture as before. (A count of 15 comes in every second dot.)
reg  run_r = 1;
always @(posedge clk) if (reset) run_r <= 1; else if (count == 4'd15 && v == 9'd100 && h[8:1] == 8'd100) run_r <= ~pause;
wire run   = run_r;
assign running = run_r;
`ifndef VERILATOR
wire cen_p = (count == 4'd15) & run;
wire cen_n = (count == 4'd7)  & run;
`else
// The simulation runs the processors' clocks only when they have something to
// do, to be faster: see sim/top.sv.
reg  cen_p, cen_n;
always @(posedge bus_clk) begin cen_p <= count[3] & run; cen_n <= ~count[3] & run; end
assign cpu_go = ce;
assign bus_go = (count[2:0] == 3'd4 || count[2:0] == 3'd5);
`endif

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
wire      dog_bite;
always @(posedge clk) begin
	if (reset | dog_bite) rst_cnt <= 0;
	else if (count == 4'd15 && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- two processors

wire [15:0] a[2];
wire  [7:0] d[2];
reg   [7:0] di[2];
wire  [1:0] m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n;
reg         wait_n = 1;                                       // only the first processor ever waits
reg   [1:0] irq = 0, wr_old = 0, io_old = 0;
wire  [1:0] mem_wr = ~mreq_n & ~wr_n;
wire  [1:0] io_wr  = ~iorq_n & ~wr_n & m1_n;
wire  [1:0] mwr = mem_wr & ~wr_old;                           // one clock per write
wire  [1:0] pwr = io_wr & ~io_old;
reg         cpu_rst_n = 0;
reg   [1:0] int_n = 2'b11;
always @(posedge clk) begin wr_old <= mem_wr; io_old <= io_wr; end
always @(posedge bus_clk) begin cpu_rst_n <= rst_n; int_n <= ~irq; end

genvar i;
generate for (i = 0; i < 2; i = i + 1) begin : z80
	T80pa cpu
	(
		.RESET_n(cpu_rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
		.WAIT_n(i ? 1'b1 : wait_n), .INT_n(int_n[i]), .NMI_n(1'b1), .BUSRQ_n(1'b1),
		.M1_n(m1_n[i]), .MREQ_n(mreq_n[i]), .IORQ_n(iorq_n[i]), .RD_n(rd_n[i]), .WR_n(wr_n[i]),
		.RFSH_n(rfsh_n[i]), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
		.A(a[i]), .DI(di[i]), .DO(d[i]),
		.REG(), .DIRSet(1'b0), .DIR(212'd0),
		.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
	);
end endgenerate

// ---------------------------------------------------------------- game processor, page 32 to 34

wire [15:0] ma = a[0];
wire  [7:0] md = d[0];
wire sel_work = (ma[15:11] == 5'b01000);                      // 4000-47FF
wire sel_rad  = (ma[15:11] == 5'b01001);                      // 4800-4FFF
wire sel_text = (ma[15:11] == 5'b01010);                      // 5000-57FF
wire sel_obj  = (ma[15:11] == 5'b01011);                      // 5800-5FFF

// The text memory answers only during the blanking of a line. Page 34, 13J: the first
// half asks for the wait at the rise of the clock, from the address and /MREQ alone
// (/WR would come too late), the other holds the write back until half a clock after
// the end of the wait. Not in MAME.
reg  [1:0] text_wait = 0;
always @(posedge clk) begin
	if (count == 4'd15) text_wait[0] <= sel_text & ~mreq_n[0] & rfsh_n[0] & ~hbl & ~mame;
	if (count == 4'd7)  text_wait[1] <= text_wait[0];
end
always @(posedge bus_clk) wait_n <= ~text_wait[0];

reg [7:0] o0[16];                                             // outputs 0-F
reg [7:0] to_sub[4];
wire out_main = pwr[0] & ~ma[7] & ~ma[5] & ~ma[4];
wire out_comm = pwr[0] & ~ma[7] & ~ma[5] &  ma[4];
wire cmd_wr   = out_main & (ma[3:0] == 4'hE);
wire dog_kick = out_main & (ma[3:0] == 4'hD);
integer n;
always @(posedge clk) begin
	if (out_main) o0[ma[3:0]] <= md;
	if (out_comm) to_sub[ma[1:0]] <= md;
	if (!rst_n) begin for (n = 0; n < 16; n = n + 1) o0[n] <= 0; for (n = 0; n < 4; n = n + 1) to_sub[n] <= 0; end
end

// The watchdog resets the board after 8 pictures without a sign of life.
reg [3:0] dog = 0;
assign dog_bite = dog[3];
always @(posedge clk) begin
	if (vbl_start & run) dog <= dog + 1'd1;
	if (dog_kick | !rst_n) dog <= 0;
end

// ---------------------------------------------------------------- second processor, page 46 and 48

wire [15:0] sa = a[1];
wire  [7:0] sd = d[1];
wire sel_left  = (sa[15:11] == 5'b00100);                     // 2000-27FF
wire sel_right = (sa[15:11] == 5'b00101);                     // 2800-2FFF
wire sel_cen   = (sa[15:11] == 5'b00110);                     // 3000-37FF
wire sel_swork = (sa[15:11] == 5'b01000);                     // 4000-47FF
wire sel_srom  = (sa[15:13] == 3'd0) || (sa[15:12] == 4'd5) || (sa[15:12] == 4'd6);

reg [7:0] o1[16];
always @(posedge clk) begin
	if (pwr[1]) o1[sa[3:0]] <= sd;
	if (!rst_n) for (n = 0; n < 16; n = n + 1) o1[n] <= 0;
end

// The end of the picture interrupts both, if they want.
always @(posedge clk) begin
	if (vbl_start & run) irq <= 2'b11;
	if (!o0[0][0]) irq[0] <= 0;
	if (!o1[4][0]) irq[1] <= 0;
end

// ---------------------------------------------------------------- memories

wire [7:0] mrom_q, srom_q, work_q, swork_q, rad_q, text_q, obj_q, left_q, right_q, cen_q;
wire [7:0] v_rad_q, v_text_q, v_obj_q, v_left_q, v_right_q, v_cen_q, v_obj_a;
wire [9:0] v_rad_a, v_text_a;
wire [10:0] v_left_a, v_right_a, v_cen_a;

dpram #(14) main_rom (.clk(clk), .b_clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:14] == 3'd0)), .a_dout(), .b_addr(ma[13:0]), .b_dout(mrom_q));
dpram #(14) sub_rom  (.clk(clk), .b_clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[16:14] == 3'd1)), .a_dout(),
                      .b_addr({sa[14], sa[14] ^ sa[12], sa[11:0]}), .b_dout(srom_q));
dpram #(10) work_ram (.clk(clk), .b_clk(clk), .a_addr(ma[9:0]),  .a_din(md), .a_we(mwr[0] & sel_work),  .a_dout(work_q),  .b_addr(10'd0), .b_dout());
dpram #(10) rad_ram  (.clk(clk), .b_clk(pic_clk), .a_addr(ma[9:0]),  .a_din(md), .a_we(mwr[0] & sel_rad),   .a_dout(rad_q),   .b_addr(v_rad_a), .b_dout(v_rad_q));
dpram #(10) text_ram (.clk(clk), .b_clk(pic_clk), .a_addr(ma[9:0]),  .a_din(md), .a_we(text_we),            .a_dout(text_q),  .b_addr(v_text_a), .b_dout(v_text_q));
dpram #(8)  obj_ram  (.clk(clk), .b_clk(pic_clk), .a_addr(ma[7:0]),  .a_din(md), .a_we(mwr[0] & sel_obj),   .a_dout(obj_q),   .b_addr(v_obj_a), .b_dout(v_obj_q));
dpram #(10) swork_ram(.clk(clk), .b_clk(clk), .a_addr(sa[9:0]),  .a_din(sd), .a_we(mwr[1] & sel_swork), .a_dout(swork_q), .b_addr(10'd0), .b_dout());

// While the program uses a tile memory, the picture reads the program's address
// (page 43, 44 and 47). Not in MAME.
wire tile_use = ~mreq_n[1] & (~rd_n[1] | ~wr_n[1]) & ~mame;
dpram #(11) left_ram  (.clk(clk), .b_clk(pic_clk), .a_addr(sa[10:0]), .a_din(sd), .a_we(mwr[1] & sel_left),  .a_dout(left_q),  .b_addr(tile_use & sel_left  ? sa[10:0] : v_left_a),  .b_dout(v_left_q));
dpram #(11) right_ram (.clk(clk), .b_clk(pic_clk), .a_addr(sa[10:0]), .a_din(sd), .a_we(mwr[1] & sel_right), .a_dout(right_q), .b_addr(tile_use & sel_right ? sa[10:0] : v_right_a), .b_dout(v_right_q));
dpram #(11) cen_ram   (.clk(clk), .b_clk(pic_clk), .a_addr(sa[10:0]), .a_din(sd), .a_we(mwr[1] & sel_cen),   .a_dout(cen_q),   .b_addr(tile_use & sel_cen   ? sa[10:0] : v_cen_a),   .b_dout(v_cen_q));

wire text_we = mem_wr[0] & sel_text & ~text_wait[1];

// ---------------------------------------------------------------- collisions, PC3259, page 42
// The chip keeps the first place where two things meet, until /HTCLR. What the
// four upper bits mean is not in the drawings: bit 12 is a hit, bit 13 the car with
// an object, 14 the car with the track, 15 an object with the track. All three
// always count, and only the first of a picture is kept. The program needs this: a
// standing car touches a letter in each picture, and only because another car
// meets the edge of the track further up does the program get to its test for
// TIME 0. Output 1 also goes to the chip (pin 23, 0 to 7 pulses after a clear).
// What it does there is not known, and it is not used here.
// When the picture is turned the lines come in the other order, so there the
// place that the board would have found first replaces the others.

wire       hit_object, hit_car, hit_track, hit_shown;
wire       visible_x = (h >= 9'd136) || (h < 9'd8);
wire [8:0] draw_v;
wire [7:0] line = draw_v[7:0];
wire       show = (draw_v >= 9'd16) && (draw_v < 9'd240);
reg [15:0] found = 0;
wire       clear_n = o0[0][1];
reg        clear_old = 0;
wire       trk  = mame ? hit_shown : hit_track;
wire       c_o  = hit_car & hit_object & clear_n;
wire       c_t  = hit_car & trk & clear_n;
wire       o_t  = hit_object & trk & (clear_n | mame);
wire [7:0] x    = {h[7] ^ (h[8:3] != 0), h[6:0]} - 8'd8;       // dot of the picture; the last 8 are at h 0-7
wire [7:0] col  = mame ? x : x + 8'd8;
reg  [7:0] found_line = 0;
wire       earlier = flip & (line < found_line);
always @(posedge ras_clk) begin
	clear_old <= clear_n;
	if (ce && run && visible_x && show && (!mame || scan) && (c_o | c_t | o_t) && (!found[12] || earlier)) begin
		found <= {~(c_o | c_t) , ~c_o & c_t, c_o, 1'b1, 1'b0, ~line[7], ~line[7:3], ~col[7:3]};
		found_line <= line;
	end
	if (mame ? (clear_old & ~clear_n) : ~clear_n) found <= 0;
end
reg [3:0] nib;
always @(*) case (ma[4:3])
	2'd0: nib = found[3:0];
	2'd1: nib = found[7:4];
	2'd2: nib = found[11:8];
	2'd3: nib = found[15:12];
endcase

// ---------------------------------------------------------------- inputs, page 40 and 41
// Output 9 bit 1 lets the coins through. Coin B also needs switch 3 of DIP B off (1).
// Added, not on the board: the lock counts only once the program has opened it. The program of
// set 3 never does and would take no coin at all; how its own board handled coins is not known.

reg        lock_used = 0;
always @(posedge clk) if (!rst_n) lock_used <= 0; else if (o0[9][1]) lock_used <= 1;
wire       coin_on = o0[9][1] | ~lock_used;
wire [7:0] port6 = mame ? in6 : {in6[7] & coin_on, in6[6] & coin_on & dswb[2], in6[5:0]};
reg  [7:0] port;
always @(*) case (ma[2:0])
	3'd0:    port = accel;
	3'd1:    port = {nib, nib};
	3'd2:    port = o1[8];
	3'd3:    port = wheel;
	3'd4:    port = dswa;
	3'd5:    port = dswb;
	3'd6:    port = port6;
	default: port = mame ? 8'h00 : 8'hFF;
endcase
wire [7:0] none = mame ? 8'h00 : 8'hFF;

always @(posedge bus_clk) begin
	if (!iorq_n[0])            di[0] <= !m1_n[0] ? 8'hFF : ma[7] ? none : port;
	else if (ma[15:14] == 0)   di[0] <= mrom_q;
	else if (sel_work)         di[0] <= work_q;
	else if (sel_rad)          di[0] <= rad_q;
	else if (sel_text)         di[0] <= text_q;
	else if (sel_obj)          di[0] <= obj_q;
	else                       di[0] <= none;

	if (!iorq_n[1])            di[1] <= !m1_n[1] ? 8'hFF : to_sub[sa[1:0]];
	else if (sel_srom)         di[1] <= srom_q;
	else if (sel_left)         di[1] <= left_q;
	else if (sel_right)        di[1] <= right_q;
	else if (sel_cen)          di[1] <= cen_q;
	else if (sel_swork)        di[1] <= swork_q;
	else                       di[1] <= none;
end

// ---------------------------------------------------------------- sound board

wire signed [15:0] snd;
sound sound
(
	.clk(clk),
`ifdef VERILATOR
	.aud_clk(aud_clk), .cpu_clk(snd_clk), .bus_clk(snd_bus), .cpu_go(snd_go),
`endif
	.rst_n(rst_n), .run(run), .mame(mame), .skip(skip),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.cmd_wr(cmd_wr), .cmd(md), .port_c(o1[12]), .port_d(o1[13]), .port_e(o1[14][0]), .trim(trim), .dark(dark),
	.audio(snd)
);
assign audio = snd;

// ---------------------------------------------------------------- picture
// The board's line counters are loaded in the vertical blanking and count from line
// 16 on. Here they are worked out from the line number, so that the lines can also be
// drawn from the last to the first, for "Flip Screen (added)": line 254 - v is drawn
// while line v is shown, one line ahead, and each line is read backwards.

assign draw_v = flip ? 9'd254 - v : v;
reg [7:0] left_l, right_l, cen_l, car_l, rx_l, ry_l;
always @(posedge pic_clk) if (vbl) begin
	left_l <= o1[2]; right_l <= o1[7]; cen_l <= o1[11]; car_l <= o0[3]; rx_l <= o0[8]; ry_l <= o0[7];
end
wire [7:0] row = line - 8'd16;
reg  [7:0] left_y, right_y, cen_y, car_y, car_x;
reg  [3:0] rain_x, rain_y;
always @(posedge pic_clk) begin
	left_y  <= left_l + row;
	right_y <= right_l + row;
	cen_y   <= cen_l + row;
	car_y   <= car_l - row;
	rain_y  <= ry_l[3:0] - line[3:0];
	if (ce) begin
		car_x  <= (h >= 9'd48 && h < 9'd128) ? o0[2] : car_x - 1'd1;
		rain_x <= rx_l[3:0] + h[3:0] + 1'd1;
	end
end

// The fog comes slowly and goes at once: about 0.6 s nothing, then 0.3 s until it is
// full (page 45, estimated from the parts).
reg [7:0] fog_cut = 8'hFF;
reg [5:0] fog_n = 0;
always @(posedge clk) begin
	if (vbl_start & run) begin
		if (fog_n != 6'd36) fog_n <= fog_n + 1'd1;
		else fog_cut <= (fog_cut > 8'd14) ? fog_cut - 8'd14 : 8'd0;
	end
	if (!o0[0][6]) begin fog_n <= 0; fog_cut <= 8'hFF; end
end

wire [23:0] colour;
wire        seen;
video video
(
	.clk(pic_clk), .ce(ce), .mame(mame), .h(h), .line(line), .show(show),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.text_a(v_text_a), .text_q(v_text_q), .obj_a(v_obj_a), .obj_q(v_obj_q), .rad_a(v_rad_a), .rad_q(v_rad_q),
	.left_a(v_left_a), .left_q(v_left_q), .right_a(v_right_a), .right_q(v_right_q), .cen_a(v_cen_a), .cen_q(v_cen_q),
	.change(o0[0][5]), .lamp(o0[0][4]), .fog(o0[0][6]), .radar_on(o0[0][7]), .car_tile(o0[4][3:0]), .rain_tile(o0[4][7:4]),
	.side_x({o1[1][0], o1[0]}), .cen_x({o1[10][0], o1[9]}), .cen_narrow(o1[3][5]), .palette(o1[3][4]), .fog_cut(fog_cut),
	.left_y(left_y), .right_y(right_y), .cen_y(cen_y), .car_x(car_x), .car_y(car_y), .rain_x(rain_x), .rain_y(rain_y),
	.hit_object(hit_object), .hit_car(hit_car), .hit_track(hit_track), .hit_shown(hit_shown),
	.rgb(colour), .visible(seen)
);

// two lines, for the turned picture
reg  [7:0] x1;
reg        bank;
wire [23:0] turned;
dpram #(9, 24) lines (.clk(pic_clk), .b_clk(pic_clk), .a_addr({bank, x1}), .a_din(colour), .a_we(ce & flip & seen), .a_dout(), .b_addr({~bank, ~x1}), .b_dout(turned));

// H and V Position (added). The later the sync, the further to the left the picture. A new
// value counts from the middle of a picture on, far from both syncs. Line 263 is followed by line 0.
reg  [3:0] h_set = 0, v_set = 0;
always @(posedge pic_clk) if (ce && v == 9'd100 && h == 9'd200) begin h_set <= h_adj; v_set <= v_adj; low <= low_rate; end
wire [8:0] hs_at = 9'd48 - {{4{h_set[3]}}, h_set, 1'b0} - {7'd0, low, 1'b0};      // 2 dots earlier in the longer line: the picture stays in the middle
wire [9:0] vs_at = 10'd256 - {{6{v_set[3]}}, v_set};
wire [9:0] vs_v  = {1'b0, v} + (hs_at < 9'd48 ? 10'd1 : 10'd0);         // v steps at the end of dot 47
wire       in_vs = (vs_v >= vs_at && vs_v < vs_at + 10'd8) || (vs_v + 10'd264 >= vs_at && vs_v + 10'd264 < vs_at + 10'd8);
reg  hb1, vb1, hs1, vs1;
always @(posedge pic_clk) if (ce) begin
	x1 <= x; bank <= v[0];
	hb1 <= ~visible_x; vb1 <= vbl;
	hs1 <= (h >= hs_at) && (h < hs_at + 9'd32);
	if (h == hs_at) vs1 <= in_vs;
	{hblank, vblank, hsync, vsync} <= {hb1, vb1, hs1, vs1};
	rgb <= (hb1 | vb1) ? 24'd0 : flip ? turned : colour;
end

endmodule
