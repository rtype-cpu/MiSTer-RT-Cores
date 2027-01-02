//============================================================================
//  Konami / Stern Astro Invader board and Shoei Space Intruder board
//
//  game 0: Kamikaze, Astro Invader, Kosmo Killer, Beta Force
//  game 1: Space King 2
//  game 2: Space Intruder
//
//  Kamikaze follows the text and timing diagrams of the Astro Invader service
//  manual. Nothing is known about the other two boards beyond what MAME has.
//
//  clk is 10 times the pixel clock, 49.152 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module astinvad_board #(parameter PIX = 10)   // clocks per pixel, 2 only to speed up simulation
(
	input             clk,
	input             reset,
	input             pause,
	input       [1:0] game,
	input             no_wait,      // leave out the wait states

	// 0000-1FFF program, 2000-23FF colour PROM
	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0,
	input       [7:0] in1,
	input             coin,
	input             cocktail,

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output reg        halted = 0,   // paused
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

wire spcking2 = (game == 2'd1);
wire spaceint = (game == 2'd2);

// ---------------------------------------------------------------- clocks

reg [3:0] div = 0;
assign ce_pix = (div == PIX - 1);
always @(posedge clk) div <= ce_pix ? 4'd0 : div + 1'd1;

// The CPU has its own 2 MHz crystal. 4 MHz = 4.9152 MHz * PIX * 625 / (768 * PIX)
localparam [13:0] CPU_DIV = 14'd768 * PIX;
reg [13:0] cpu_acc = 0;
reg        cpu_edge = 0, cpu_half = 0;
wire [13:0] cpu_next = cpu_acc + 14'd625;
always @(posedge clk) begin
	cpu_edge <= 0;
	if (!halted) begin
		cpu_acc <= (cpu_next >= CPU_DIV) ? cpu_next - CPU_DIV : cpu_next;
		if (cpu_next >= CPU_DIV) begin
			cpu_edge <= 1;
			cpu_half <= ~cpu_half;
		end
	end
end
wire cpu_cen_p = cpu_edge &  cpu_half;
wire cpu_cen_n = cpu_edge & ~cpu_half;

wire [8:0] h;
wire [7:0] v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.v_first(spaceint ? 8'd8   : spcking2 ? 8'd16  : 8'd32),
	.v_last (spaceint ? 8'd247 : spcking2 ? 8'd239 : 8'd255),
	.v_sync (spaceint ? 8'd252 : spcking2 ? 8'd248 : 8'd8),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// A pause starts and ends at the same place in the picture, away from the
// interrupts. The program then doesn't lose or gain one.
always @(posedge clk) begin
	if (!rst_n) halted <= 0;
	else if (ce_pix && v == 8'd64 && h == 9'd0) halted <= pause;
end

// ---------------------------------------------------------------- CPU

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n;
wire        wait_n, int_n, nmi_n;
reg         rst_n = 0;
always @(posedge clk) rst_n <= ~reset;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(cpu_cen_p), .CEN_n(cpu_cen_n),
	.WAIT_n(wait_n), .INT_n(int_n), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(rfsh_n), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mem_wr = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n & m1_n;
reg  io_wr_old = 0;
always @(posedge clk) io_wr_old <= io_wr;
wire io_wr_new = io_wr & ~io_wr_old;

// Kamikaze uses 14 address lines.
wire vram_sel = spaceint ? (a[15:13] == 3'b010) : a[13];
wire ram_sel  = spaceint ? (a[15:10] == 6'b001000) : (a[13:10] == 4'b0111);
wire rom_sel  = spaceint ? (a[15:13] == 3'b000) : (!a[13] && !ram_sel);

// The video circuit has the screen memory in the last two of every 8 pixels.
// The CPU waits when it comes during the last six.
assign wait_n = ~(vram_sel & ~mreq_n & rfsh_n & (h[2] | h[1])) | spaceint | no_wait;

// Kamikaze: a short pulse at the start and in the middle of the screen, from
// both edges of the top line counter bit (300 ohm, 0.1 uF).
reg        v7_old = 0;
reg  [7:0] int_cnt = 0;
// Space Intruder: held from the start of the blank lines until it is taken.
reg        vb_old = 0, int_hold = 0;
always @(posedge clk) begin
	if (ce_pix) begin
		v7_old <= v[7];
		vb_old <= vb;
		if (v[7] != v7_old) int_cnt <= 8'd147;
		else if (int_cnt != 0) int_cnt <= int_cnt - 1'd1;
		if (vb && !vb_old && !halted) int_hold <= 1;
	end
	if (!iorq_n && !m1_n) int_hold <= 0;
	if (!rst_n) begin int_cnt <= 0; int_hold <= 0; end
end
assign int_n = spaceint ? ~int_hold : (int_cnt == 0);
assign nmi_n = ~(spaceint & coin);

// ---------------------------------------------------------------- program and work memory

wire [7:0] rom_q, ram_q, vram_q;
dpram #(13) rom
(
	.clk(clk),
	.a_addr(rom_addr[12:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[13]), .a_dout(),
	.b_addr(a[12:0]), .b_dout(rom_q)
);

dpram #(10) ram
(
	.clk(clk),
	.a_addr(a[9:0]), .a_din(cpu_do), .a_we(mem_wr & ram_sel), .a_dout(ram_q),
	.b_addr(10'd0), .b_dout()
);

// ---------------------------------------------------------------- ports

// Kamikaze: two 8255. Address line 2 selects the input chip, line 3 the output
// chip. The input chip is taken as always set to input.
wire       ppi_out_we = io_wr_new & ~spaceint & ~a[3];
// Port C is not used on the output chip. Space King 2 comes from the Space
// Invaders program and still kicks that board's watchdog there (OUT 6), with
// whatever is in the accumulator.
reg  [7:0] port_a, port_b, port_c;
always @(posedge clk) begin
	if (!rst_n) {port_a, port_b, port_c} <= 0;
	else if (ppi_out_we) case (a[1:0])
		2'd0: port_a <= cpu_do;
		2'd1: port_b <= cpu_do;
		2'd2: port_c <= cpu_do;
		2'd3: if (cpu_do[7]) {port_a, port_b, port_c} <= 0; else port_c[cpu_do[3:1]] <= cpu_do[0];
	endcase
	else if (io_wr_new && spaceint) case (a[7:0])
		8'd2: port_a <= cpu_do;       // sound
		8'd4: port_b <= cpu_do;       // sound, flip
		8'd3: port_c <= cpu_do;       // colour for the next writes
		default: ;
	endcase
end

reg [7:0] ppi_in, ppi_out;
always @(*) begin
	case (a[1:0])
		2'd0: begin ppi_in = in0;             ppi_out = port_a; end
		2'd1: begin ppi_in = in1;             ppi_out = port_b; end
		2'd2: begin ppi_in = {7'd0, vb};      ppi_out = port_c; end
		2'd3: begin ppi_in = 8'hFF;           ppi_out = 8'hFF;  end
	endcase
	if (a[2]) ppi_in  = 8'hFF;
	if (a[3]) ppi_out = 8'hFF;
end

always @(posedge clk) begin
	if (!iorq_n) begin
		if (!m1_n)         cpu_di <= 8'hFF;
		else if (spaceint) cpu_di <= (a[7:0] == 8'd0) ? in0 : (a[7:0] == 8'd1) ? in1 : 8'h00;
		else               cpu_di <= ppi_in & ppi_out;
	end
	else if (vram_sel) cpu_di <= vram_q;
	else if (ram_sel)  cpu_di <= ram_q;
	else if (rom_sel)  cpu_di <= rom_q;
	else               cpu_di <= 8'h00;
end

// ---------------------------------------------------------------- screen
// The flip line inverts the video address and turns the shift direction. A
// strap or the cabinet type keeps it low on an upright. Flip Screen in the OSD
// drives the same line.

wire flip_out = spaceint ? port_b[7] : port_b[5];
wire flip     = (flip_out & cocktail) ^ osd_flip;
wire red      = spaceint ? 1'b0 : spcking2 ? port_a[2] : port_b[0];

// Kamikaze shows lines 32-255. Turned, the adder brings line 32 to 255.
wire [7:0] vf = (v ^ {8{flip}}) + ((flip && !spcking2) ? 8'd32 : 8'd0);
wire [4:0] hf = h[7:3] ^ {5{flip}};
wire [12:0] vid_a = spaceint ? {hf, ~v ^ {8{flip}}} : {vf, hf};

wire [7:0] vid_q;
wire       vram_we = mem_wr & vram_sel;
dpram #(13) vram
(
	.clk(clk),
	.a_addr(a[12:0]), .a_din(cpu_do), .a_we(vram_we), .a_dout(vram_q),
	.b_addr(vid_a), .b_dout(vid_q)
);

wire [3:0] col_q;
dpram #(13, 4) colour_ram
(
	.clk(clk),
	.a_addr(a[12:0]), .a_din(port_c[3:0]), .a_we(vram_we & spaceint), .a_dout(),
	.b_addr(vid_a), .b_dout(col_q)
);

// Colour PROM. Kamikaze has the colours of the turned screen in the low half.
// Space King 2 has a table for each player. Its program only turns the screen
// for player 2, Flip Screen in the OSD needs the other two cases as well.
reg  [9:0] prom_a;
wire [7:0] prom_q;
wire       player2 = port_b[5];
always @(*) begin
	if (spaceint)      prom_a = {2'd0, vid_a[12:9], col_q};
	else if (spcking2) prom_a = {v[7:3], h[7:3]} ^ {10{flip ^ ~player2}};
	else               prom_a = {v[7:3], h[7:3]};
end
dpram #(10) prom
(
	.clk(clk),
	.a_addr(rom_addr[9:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[13]), .a_dout(),
	.b_addr(prom_a), .b_dout(prom_q)
);
wire upper = spaceint ? 1'b0 : spcking2 ? player2 : ~flip;

reg [7:0] shift;
reg [2:0] colour;                    // green, blue, red
reg       dir;
always @(posedge clk) if (ce_pix) begin
	if (h[2:0] == 3'd7) begin
		shift  <= vid_q;
		dir    <= flip;
		colour <= upper ? prom_q[6:4] : prom_q[2:0];
	end
	else shift <= dir ? {shift[6:0], 1'b0} : {1'b0, shift[7:1]};
end
wire       dot = dir ? shift[7] : shift[0];
wire [2:0] c   = red ? 3'b001 : colour;

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb | ~dot) ? 24'd0 : {{8{c[0]}}, {8{c[2]}}, {8{c[1]}}};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound
// In the Kamikaze games bit 0 of port B is the red screen, which stays on for
// seconds, so it can't also be the first of the four fleet notes. The manual
// gives port A bit 2 for it, but the programs pulse that for the explosion.

// The Kamikaze games have the sound board that Stern drew. The boards of Space
// King 2 and Space Intruder are not known: they keep the circuits with the part
// values of Space Invaders.

wire [15:0] audio_other, audio_stern;
assign audio = (spaceint | spcking2) ? audio_other : audio_stern;

sound_stern #(.DIV(PIX == 10 ? 256 : 51)) sound_stern
(
	.clk(clk), .reset(~rst_n), .pause(halted),
	.enable     (port_a[5]),
	.ufo        (port_a[0]),
	.fire       (port_a[1]),
	.explosion  (port_a[2]),
	.invader_hit(port_a[3]),
	.bonus      (port_a[4]),
	.fleet      ({port_b[3:1], 1'b0}),
	.ufo_hit    (port_b[4]),
	.audio(audio_stern)
);

sound #(.DIV(PIX == 10 ? 256 : 51)) sound      // 49.152 MHz / 256 = 192 kHz
(
	.clk(clk), .reset(~rst_n), .pause(halted),
	.enable     (spaceint ? port_b[1] : port_a[5]),
	.ufo        (spaceint ? port_a[3] : port_a[0]),
	.fire       (spaceint ? port_a[0] : port_a[1]),
	.explosion  (spaceint ? port_a[1] : port_a[2]),
	.invader_hit(spaceint ? port_b[2] : port_a[3]),
	.bonus      (~spaceint & port_a[4]),
	.fleet      (spaceint ? port_a[7:4] : {port_b[3:1], port_b[0] & spcking2}),
	.ufo_hit    (spaceint ? port_a[2] : port_b[4]),
	.audio(audio_other)
);

endmodule
