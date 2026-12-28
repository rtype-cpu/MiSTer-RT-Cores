//============================================================================
//  Attack UFO board (Ryoto Electric, 1980)
//
//    Crystal 14.31818 MHz. Processor 6502 at 1/14 = 1.0227 MHz, dots at 4
//    times that. The video chip and the processor take turns on the bus, so
//    the processor never waits.
//
//    Only 14 address lines are used:
//      0000-0FFF  RAM (0200 character numbers, 0600 colours)
//      1000-10FF  6560: picture and sound
//      1400-17FF  6821: switches
//      1C00-1FFF  RAM (characters)
//      2000-3FFF  ROM, 8 x 2708 (characters and program)
//
//  The clock "clk" is 32.727 MHz: 8 per dot, 32 per processor cycle.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module attackufo_board
#(parameter [2:0] DOT_LAST = 3'd7)    // clocks per dot less one, the simulation takes 5 clocks
(
	input             clk,
	input             reset,
	input             pause,

	input             rom_wr,
	input      [12:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_a,       // switches and coin, low = on
	input       [7:0] in_b,       // controls, low = pressed

	input             flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,
	input             stretch,    // 0 in the core, see vic6560

	output            ce_pix,
	output      [3:0] color,
	output            border,
	output            hblank,
	output            vblank,
	output            hsync,
	output            vsync,

	output      [1:0] out_a,      // port A bits 5 and 4, use not known
	output signed [15:0] audio
);

reg [2:0] sub = 0;
always @(posedge clk) sub <= ce_pix ? 3'd0 : sub + 1'd1;
assign ce_pix = (sub == DOT_LAST);

wire [1:0] phase;
wire ce_cycle = ce_pix && (phase == 2'd3);
wire ce_cpu   = ce_cycle && !pause;

////////////////////   PROCESSOR   ////////////////////

wire [15:0] a16;
wire [13:0] a = a16[13:0];
wire  [7:0] cpu_do;
wire        cpu_we, cpu_sync;
reg   [7:0] cpu_di;

cpu6502 cpu
(
	.clk(clk), .ce(ce_cpu), .reset(reset), .irq_n(1'b1), .nmi_n(1'b1),
	.addr(a16), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .sync(cpu_sync)
);

wire cs_ram   = (a[13:12] == 2'b00);
wire cs_color = (a[13:10] == 4'b0001);
wire cs_vic   = (a[13:8]  == 6'b010000);
wire cs_pia   = (a[13:10] == 4'b0101);
wire cs_char  = (a[13:10] == 4'b0111);
wire wr       = ce_cpu && cpu_we;

////////////////////   MEMORY   ////////////////////

wire [13:0] va;
wire  [7:0] ram_do, char_do, rom_do, v_ram, v_char, v_rom, v_color;
wire  [7:0] vic_do;
reg   [7:0] pia_do;

dpram #(12) ram   (.clk(clk), .a_addr(a[11:0]), .a_din(cpu_do), .a_we(wr && cs_ram),   .a_dout(ram_do),  .b_addr(va[11:0]), .b_dout(v_ram));
dpram #(10) cram  (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(wr && cs_color), .a_dout(),        .b_addr(va[9:0]),  .b_dout(v_color));
dpram #(10) chram (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(wr && cs_char),  .a_dout(char_do), .b_addr(va[9:0]),  .b_dout(v_char));
dpram #(13) rom   (.clk(clk), .a_addr(rom_wr ? rom_addr : a[12:0]), .a_din(rom_data), .a_we(rom_wr), .a_dout(rom_do), .b_addr(va[12:0]), .b_dout(v_rom));

always_comb begin
	if      (a[13])   cpu_di = rom_do;
	else if (cs_ram)  cpu_di = ram_do;
	else if (cs_vic)  cpu_di = vic_do;
	else if (cs_pia)  cpu_di = pia_do;
	else if (cs_char) cpu_di = char_do;
	else              cpu_di = 8'h00;
end

wire [7:0] v_data = va[13] ? v_rom : (va[13:12] == 2'b00) ? v_ram : (va[13:10] == 4'b0111) ? v_char : 8'h00;

////////////////////   VIDEO AND SOUND   ////////////////////

wire [9:0] sound;

vic6560 vic
(
	.clk(clk), .ce_pix(ce_pix), .ce_cpu(ce_cpu), .reset(reset),
	.cs(cs_vic), .we(cpu_we), .a(a[3:0]), .din(cpu_do), .dout(vic_do),
	.vaddr(va), .vdata(v_data), .vcolor(v_color[3:0]),
	.flip(flip), .h_adj(h_adj), .v_adj(v_adj), .stretch(stretch),
	.color(color), .border(border), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .phase(phase),
	.sound(sound)
);

// The output of the chip rests at half the supply, a capacitor takes that
// away: high-pass at about 10 Hz, one step per processor cycle.
reg signed [30:0] dc = 0;
wire signed [16:0] raw = {2'b00, pause ? 10'd0 : sound, 5'd0};
wire signed [16:0] ac  = raw - $signed(dc[30:14]);
always @(posedge clk) if (ce_cycle) dc <= dc + ac;
assign audio = (ac > 17'sd32767) ? 16'sd32767 : (ac < -17'sd32768) ? -16'sd32768 : ac[15:0];

////////////////////   6821   ////////////////////

// The interrupt lines and C1/C2 are not used by the program and not built.
reg [7:0] or_a = 0, dd_a = 0, or_b = 0, dd_b = 0;
reg [5:0] cr_a = 0, cr_b = 0;

always_comb begin
	case (a[1:0])
		0: pia_do = cr_a[2] ? ((in_a & ~dd_a) | (or_a & dd_a)) : dd_a;
		1: pia_do = {2'b00, cr_a};
		2: pia_do = cr_b[2] ? ((in_b & ~dd_b) | (or_b & dd_b)) : dd_b;
		3: pia_do = {2'b00, cr_b};
	endcase
end

always @(posedge clk) begin
	if (wr && cs_pia) case (a[1:0])
		0: if (cr_a[2]) or_a <= cpu_do; else dd_a <= cpu_do;
		1: cr_a <= cpu_do[5:0];
		2: if (cr_b[2]) or_b <= cpu_do; else dd_b <= cpu_do;
		3: cr_b <= cpu_do[5:0];
	endcase
	if (reset) begin or_a <= 0; dd_a <= 0; cr_a <= 0; or_b <= 0; dd_b <= 0; cr_b <= 0; end
end
assign out_a = or_a[5:4] & dd_a[5:4];

endmodule
