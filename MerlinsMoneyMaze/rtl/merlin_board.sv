//============================================================================
//  Merlin's Money Maze (Zilec-Zenitone, 1986)
//
//  A Konami GX555 main board (Ping Pong): Z80 at 3.072 MHz, SN76489A, one layer
//  of characters and 24 objects. A board of Zilec's own takes the place of the
//  program: 16 KB of ROM with the data lines the other way round, 2 KB of battery
//  RAM, the lines of the coin tubes and the outputs to the solenoids.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module merlin_board
#(
	parameter DOT = 8,                    // clocks for each dot
	parameter AS_MAME = 0                 // simulation: the guesses of MAME
)
(
	input             clk,                // DOT x 6.144 MHz
	input             reset,
	input             pause,

	input             rom_wr,             // 0000 program, 4000 characters, 6000 objects, 8000 colours and tables
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input      [10:0] nv_addr,            // battery RAM from and to the SD card
	input       [7:0] nv_din,
	input             nv_we,
	output      [7:0] nv_q,
	output reg        nv_changed,
	output            running,            // 0 once the machine stands in a pause

	input       [7:0] in0, in1, in2, in3, in4,   // as the program reads them, active low
	output reg  [7:0] coin_open,          // solenoids: coins may come in (bits 3-0: 100p, 50p, 20p, 10p)
	output reg  [7:0] pay,                // solenoids of the coin tubes (bits 3-0: 50p, 20p, 100p, 10p)

	input             turn,
	input       [3:0] h_adj, v_adj,
	output reg        ce_pix = 0,
	output      [7:0] prom_q,             // BBGGGRRR
	output            hblank, vblank, hsync, vsync,
	output            picture_end,        // start of line 240
	output            tick,               // the same, but not in a pause
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

// The processor clock is the lowest bit of the dot counter (H1), a memory slot is two of its clocks (H2)
reg [1:0] ph = 0;
reg       run = 1;
always @(posedge clk) if (ce_pix) ph <= ph + 1'd1;

// The machine stops and goes on only at the start of line 240, so it stands still
// for whole pictures and the game goes on exactly as without the pause.
assign tick = picture_end & run;
assign running = run;
always @(posedge clk) if (reset) run <= 1; else if (picture_end) run <= ~pause;
wire cen_p = ce_pix & run & ph[0];
wire cen_n = ce_pix & run & ~ph[0];

// Sound chip: 3.072 MHz / 16, in MAME 2.304 MHz / 16
reg [6:0] sdiv = 0;
reg       ce_psg = 0;
wire [6:0] snext = sdiv + ((AS_MAME != 0) ? 7'd3 : 7'd4);
always @(posedge clk) begin
	ce_psg <= 0;
	if (ce_pix && run) begin sdiv <= snext; ce_psg <= snext < sdiv; end
end

reg rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start, nmi_line;
video_timing #(AS_MAME) timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v),
	.line_start(line_start), .irq_line(picture_end), .nmi_line(nmi_line),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire  [7:0] dout;
wire        mreq_n, rd_n, wr_n, rfsh_n;
reg   [7:0] din;
reg         irq = 0, nmi = 0, irq_on = 0, nmi_on = 0;

// A15 = 1 is the main board: its memories belong to the processor in every other
// slot of two dots, and it waits for that slot.
wire main   = ~mreq_n & rfsh_n & a[15];
wire wait_n = (AS_MAME != 0) | ~main | ph[1];

T80pa cpu
(
	.RESET_n(rst_n), .CLK(clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(wait_n), .INT_n(~irq), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(mreq_n), .IORQ_n(), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(rfsh_n), .HALT_n(), .BUSAK_n(),
	.A(a), .DI(din), .DO(dout)
);

wire wr_now = ~mreq_n & ~wr_n;
reg  wr_old = 0;
always @(posedge clk) wr_old <= wr_now;
wire wr = wr_now & ~wr_old;

// Zilec's board: only the places are known that the program uses
wire s_rom  = a[15:14] == 2'b00;               // 0000-3FFF
wire s_nv   = a[15:11] == 5'b0101_0;           // 5000-57FF
wire s_out  = a[15:12] == 4'h6;                // 6000-6007
wire s_in4  = a[15:12] == 4'h7;                // 7000
// Main board: A14 is not looked at
wire s_vram = a[15] & a[13:11] == 3'b000;      // 8000-87FF
wire s_oram = a[15] & a[13:12] == 2'b01;       // 9000-97FF, again at 9800
wire s_io   = a[15] & a[13];                   // A000

wire [7:0] rom_q, ram_q, vram_q, oram_q;
always @(posedge clk)
	din <= s_rom  ? rom_q :
	       s_nv   ? ram_q :
	       s_in4  ? in4 :
	       s_vram ? vram_q :
	       s_oram ? oram_q :
	       (s_io && a[10:9] == 0) ? (a[8] ? (a[7] ? in3 : in2) : (a[7] ? in1 : in0)) : 8'hFF;

// the data lines of the program ROM are the other way round
wire [7:0] rev = {rom_data[0], rom_data[1], rom_data[2], rom_data[3], rom_data[4], rom_data[5], rom_data[6], rom_data[7]};
dpram #(14) prg_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rev), .a_we(rom_wr && rom_addr[15:14] == 0), .a_dout(), .b_addr(a[13:0]), .b_dout(rom_q));

tdpram #(11) nv_ram (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(wr & s_nv), .a_dout(ram_q), .b_addr(nv_addr), .b_din(nv_din), .b_we(nv_we), .b_dout(nv_q));
always @(posedge clk) nv_changed <= wr & s_nv & (a[10:8] != 3'd7) & (dout != ram_q);   // 5700-57FF is the stack

// The memories of the main board are cleared before the start
reg  [10:0] clr = 0;
always @(posedge clk) clr <= clr + 1'd1;
wire [10:0] m_a = reset ? clr : a[10:0];
wire  [7:0] m_d = reset ? 8'h00 : dout;
wire [10:0] pic_a;
wire  [7:0] pic_q, obj_q;
wire  [6:0] obj_a;
dpram #(11) vram (.clk(clk), .a_addr(m_a), .a_din(m_d), .a_we(reset | (wr & s_vram)), .a_dout(vram_q), .b_addr(pic_a), .b_dout(pic_q));
dpram #(11) oram (.clk(clk), .a_addr(m_a), .a_din(m_d), .a_we(reset | (wr & s_oram)), .a_dout(oram_q), .b_addr({4'd0, obj_a}), .b_dout(obj_q));

// Writes to A000: bit 2 INT on, bit 3 NMI on; A200 byte for the sound chip, A400 the chip takes it, A600 watchdog
reg  [7:0] snd = 0;
wire       w_snd = wr & s_io & a[10:9] == 2;
always @(posedge clk) begin
	if (wr & s_io & a[10:9] == 0) {nmi_on, irq_on} <= dout[3:2];
	if (wr & s_io & a[10:9] == 1) snd <= dout;
	if (!irq_on) irq <= 0; else if (picture_end && run) irq <= 1;
	if (!nmi_on) nmi <= 0; else if (nmi_line && run) nmi <= 1;
	if (wr & s_out) begin coin_open[a[2:0]] <= dout[0]; pay[a[2:0]] <= dout[1]; end
	if (reset) begin {nmi_on, irq_on, nmi, irq} <= 0; coin_open <= 0; pay <= 0; end
end

// ---------------------------------------------------------------- sound

wire [14:0] psg;
sn76489a sn (.clk(clk), .ce(ce_psg), .reset(~rst_n), .wr(w_snd), .din(snd), .out(psg));

// 1 kohm and 47 nF behind the chip: 3.4 kHz
reg  [22:0] low = 0;
wire signed [23:0] diff = $signed({1'b0, psg, 8'd0}) - $signed({1'b0, low});
wire signed [28:0] part = diff * 5'sd13;            // 13/128 at 192 kHz
wire signed [28:0] inc  = part >>> 7;
always @(posedge clk) begin
	if (ce_psg) low <= low + inc[22:0];
	audio <= {1'b0, (AS_MAME != 0) ? psg : low[22:8]};
end

// ---------------------------------------------------------------- picture

video #(AS_MAME) video
(
	.clk(clk), .ce_pix(ce_pix), .h(h), .v(v), .line_start(line_start), .turn(turn),
	.vram_a(pic_a), .vram_q(pic_q), .oram_a(obj_a), .oram_q(obj_q),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .prom_q(prom_q)
);

endmodule
