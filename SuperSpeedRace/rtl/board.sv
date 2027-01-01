//============================================================================
//  Super Speed Race (Midway 1979, licensed from Taito)
//
//  Z80 mother board A082-90004, game logic board A084-90704-C762, audio board
//  A084-90900-C762 and display board A084-91335-C762, after the schematics in
//  the Midway manual (pages 21-31).
//
//  clk is 57.2727 MHz, four times the crystal of the game logic board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The tilt switch holds the processor in reset, from the schematics in the Midway manual; MAME
// does not model it.
module board
(
	input             clk,
`ifdef VERILATOR
	input             c_clk, f_clk, s_clk,     // the same clock, given only when it matters (faster simulation)
	output            c_step,
`endif
	input             reset,
	input             pause,
	input             as_mame,        // for the comparison only

	input             rom_wr,
	input      [13:0] rom_addr,       // 0000 program, 1000 player's car, 1800 other cars, 2000 track
	input       [7:0] rom_data,

	input       [7:0] dsw,            // as the program reads it
	input       [5:0] wheel_code,
	input       [4:0] pedal_code,
	input             gear,           // 1 high
	input             coin, tilt,

	input             panel_on, flip, pastel,
	input       [3:0] h_adj, v_adj,
	input       [1:0] shorter,

	output            frame_tick,
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output     [15:0] audio
);

`ifndef VERILATOR
wire c_clk = clk, f_clk = clk, s_clk = clk;
`endif

// ---------------------------------------------------------------- clocks

reg [2:0] phase = 0;
always @(posedge clk) phase <= phase + 1'd1;

// the processor has its own crystal, 19.968 MHz / 8. Two enables a clock, 4.992 MHz
localparam [27:0] CPU_STEP = 28'd23397346;     // 4.992 / 57.272727 * 2^28
reg [27:0] acc = 0;
reg        half = 0, half_step = 0, run = 1;
always @(posedge clk) begin
	half_step <= 0;
	if (run) begin
		{half_step, acc} <= {1'b0, acc} + CPU_STEP;
	end
	if (half_step) half <= ~half;
end
wire cen_p = half_step & ~half;
wire cen_n = half_step &  half;
`ifdef VERILATOR
assign c_step = half_step | ~rst_n;
`endif

wire       vb;
reg        vb_old = 1;
always @(posedge clk) vb_old <= vb;
wire       vb_start = vb & ~vb_old;
assign     frame_tick = vb_start & run;

// The processor, the sound and the counters of the picture stop and go on at the same place, just after
// the picture ended, so a pause of any length leaves the game as it was
wire [8:0] line_h, line_v;
always @(posedge clk) begin
	if (line_v == 9'h0F8 && line_h == 9'h03A && phase == 0) run <= ~pause;
	if (reset) run <= 1;
end

// ---------------------------------------------------------------- reset: power, tilt, watchdog (A4, F4)

// the 555 gives about 135 Hz (4.7k, 51k, 0.1 uF); 15 of its clocks without a write to port 6 reset the game
localparam [18:0] WD_LEN = 19'd423000;
reg [18:0] wd_div = 0;
reg  [3:0] wd = 0;
reg [15:0] tilt_c = 0;                          // the switches have an RC of about 1 ms
reg  [7:0] rst_cnt = 0;
wire       wd_wr;
always @(posedge clk) begin
	if (run) begin
		wd_div <= (wd_div == WD_LEN) ? 19'd0 : wd_div + 1'd1;
		if (wd_div == WD_LEN) wd <= wd + 1'd1;
	end
	if (wd_wr | reset) wd <= 0;
	tilt_c <= tilt ? (&tilt_c ? tilt_c : tilt_c + 1'd1) : (|tilt_c ? tilt_c - 1'd1 : tilt_c);
	if (reset | tilt_c[15] | (&wd)) rst_cnt <= 0;
	else if (~&rst_cnt) rst_cnt <= rst_cnt + 1'd1;
end
wire rst_n = &rst_cnt;

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire  [7:0] do_cpu;
reg   [7:0] di;
wire        m1_n, mreq_n, iorq_n, wr_n, rd_n;
reg         irq = 0;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(c_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(~irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(di), .DO(do_cpu),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// one clock long
wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n;
wire ior_now = ~iorq_n & ~rd_n;
reg  mwr_old = 0, iow_old = 0, ior_old = 0;
always @(posedge clk) {mwr_old, iow_old, ior_old} <= {mwr_now, iow_now, ior_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;
wire ior = ior_now & ~ior_old;

wire iow_m = iow & (a[5:3] == 3'b000);          // J1 on the mother board: ports 0-7
wire iow_v = iow & a[4];                        // D3 on the logic board: ports 10-1F
assign wd_wr = iow_m & (a[2:0] == 3'd6);

always @(posedge clk) begin
	if (iow_v && a[3:0] == 4'hF) irq <= 0;
	if (vb_start) irq <= 1;
	if (as_mame & reset) irq <= 0;             // on the board the first interrupt already waits
end

// ---------------------------------------------------------------- memory

wire [7:0] rom_q, ram_q;
dpram #(12) main_rom (.clk(clk), .we(rom_wr && rom_addr[13:12] == 2'd0), .wr_addr(rom_addr[11:0]), .wr_data(rom_data), .rd_addr(a[11:0]), .rd_data(rom_q));
dpram #(9)  main_ram (.clk(clk), .we(mwr && a[15:13] == 3'd1), .wr_addr(a[8:0]), .wr_data(do_cpu), .rd_addr(a[8:0]), .rd_data(ram_q));

wire [9:0]  car_a, drone_a;
wire [10:0] track_a;
wire        car_a10, drone_a10;
wire [7:0]  car_d, drone_d, track_d;
dpram #(11) car_rom   (.clk(clk), .we(rom_wr && rom_addr[13:11] == 3'd2), .wr_addr(rom_addr[10:0]), .wr_data(rom_data), .rd_addr({car_a10, car_a}),     .rd_data(car_d));
dpram #(11) drone_rom (.clk(clk), .we(rom_wr && rom_addr[13:11] == 3'd3), .wr_addr(rom_addr[10:0]), .wr_data(rom_data), .rd_addr({drone_a10, drone_a}), .rd_data(drone_d));
dpram #(11) track_rom (.clk(clk), .we(rom_wr && rom_addr[13:11] == 3'd4), .wr_addr(rom_addr[10:0]), .wr_data(rom_data), .rd_addr(track_a),              .rd_data(track_d));

// ---------------------------------------------------------------- inputs

// A coin is kept until the program looked at it: it does not look for two seconds after a game,
// and for a moment at the start. (On the cabinet such a coin is lost.)
// Coins that come meanwhile, also in a pause, wait in a queue and are given one after the other.
localparam C_IDLE = 3'd0, C_LOOK = 3'd1, C_LOW = 3'd2, C_LOOK_OFF = 3'd3, C_HIGH = 3'd4;
reg       coin_old = 0;
reg [2:0] coin_st = C_IDLE, coin_left = 0;
reg [3:0] coin_wait = 0;
wire      coin_edge = coin & ~coin_old;
wire      coin_low  = (coin_st == C_LOOK) | (coin_st == C_LOW) | (coin_st == C_IDLE && coin);
wire      looked    = ior && a[5:0] == 6'd4;
always @(posedge clk) begin
	coin_old <= coin;
	if (coin_edge && coin_st != C_IDLE && ~&coin_wait) coin_wait <= coin_wait + 1'd1;
	if (|coin_left && vb_start && run) coin_left <= coin_left - 1'd1;
	case (coin_st)
		C_IDLE: if (coin_edge) coin_st <= C_LOOK;
			else if (|coin_wait) begin coin_st <= C_LOOK; coin_wait <= coin_wait - 1'd1; end
		C_LOOK: if (looked) begin coin_st <= C_LOW; coin_left <= 3'd4; end
		C_LOW:  if (coin_left == 0 && (~coin | (|coin_wait))) coin_st <= C_LOOK_OFF;
		C_LOOK_OFF: if (looked) begin coin_st <= C_HIGH; coin_left <= 3'd4; end
		C_HIGH: if (coin_left == 0) coin_st <= C_IDLE;
		default: coin_st <= C_IDLE;
	endcase
	if (reset) begin coin_st <= C_IDLE; coin_wait <= 0; coin_left <= 0; end
end

always @(*) begin
	di = 8'hFF;
	if (~iorq_n) begin
		if (m1_n) case (a[5:0])                 // the interrupt answer is FF, RST 38
			6'd0: di = {2'b11, wheel_code};
			6'd1: di = {3'b111, pedal_code};
			6'd3: di = dsw;
			6'd4: di = {4'hF, ~coin_low, gear, 2'b11};
			default: ;
		endcase
	end
	else case (a[15:12])
		4'h0: di = rom_q;
		4'h2, 4'h3: di = ram_q;
		default: ;
	endcase
end

// ---------------------------------------------------------------- outputs

reg   [5:0] snd1 = 0;               // 0-3 speed, 4 high gear, 5 low gear
reg   [4:0] snd2 = 0;               // 0 boom, 1 engine off, 2 skid, 3 crash noise, 4 silence
reg   [3:0] lamps = 0;              // 0 game over, 1 extended play, 3 coin counter
reg [103:0] digits = {26{4'hF}};
always @(posedge clk) begin
	if (iow_m) case (a[2:0])
		3'd0: snd1  <= do_cpu[5:0];
		3'd1: snd2  <= do_cpu[4:0];
		3'd2: lamps <= do_cpu[3:0];
		3'd4: digits[96 +: 4]  <= do_cpu[3:0];
		3'd5: digits[100 +: 4] <= do_cpu[3:0];
		default: ;
	endcase
	if (mwr && a[15:8] == 8'h7F && !a[5] && a[4:3] != 2'd3) digits[{a[4:0], 2'b00} +: 4] <= ~do_cpu[3:0];
	if (~rst_n) {snd1, snd2} <= 0;
end

// ---------------------------------------------------------------- picture and sound

wire       pix_ce, pix_on;
wire [8:0] pix_x;
wire [7:0] pix_y;
wire [3:0] pix;
wire       line_start;

video video
(
	.clk(clk), .phase(phase), .as_mame(as_mame), .restart(as_mame & reset), .run(run),
	.io_wr(iow_v), .io_addr(a[3:0]), .io_data(do_cpu),
	.vblank(vb), .h(line_h), .v(line_v), .line_start(line_start),
	.pix_ce(pix_ce), .pix_on(pix_on), .pix_x(pix_x), .pix_y(pix_y), .pix(pix),
	.car_addr(car_a), .car_a10(car_a10), .car_data(car_d),
	.drone_addr(drone_a), .drone_a10(drone_a10), .drone_data(drone_d),
	.track_addr(track_a), .track_data(track_d)
);

frame frame
(
	.clk(f_clk), .pix_ce(pix_ce), .pix_on(pix_on & run), .new_pic(vb_start & run), .hold(~run),
	.pix_x(pix_x), .pix_y(pix_y), .pix(pix), .line_start(line_start), .line(line_v),
	.panel_on(panel_on), .flip_in(flip), .pastel(pastel), .h_adj_in(h_adj), .v_adj_in(v_adj), .shorter_in(shorter),
	.digits(digits), .lamp_over(lamps[0]), .lamp_ext(lamps[1]), .gear_low(~gear),
	.ce(ce_pix), .rgb(rgb), .hblank(hblank), .vblank_o(vblank), .hsync(hsync), .vsync(vsync)
);

sound sound
(
	.clk(s_clk), .reset(reset), .run(run), .snd1(snd1), .snd2(snd2), .audio(audio)
);

endmodule
