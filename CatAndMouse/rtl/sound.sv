//============================================================================
//  Zaccaria 1B11107 sound board: 6802, 6821, two AY-3-8910
//
//  No circuit diagram is known. The connections are MAME's, found by following
//  the sound program and by comparison with the later 1B11142 board.
//
//  clk is 57.27 MHz, 16 times the crystal of the 6802.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound
(
	input             clk,
	input             reset,
	input             pause,

	input             board_reset,  // sound line 16
	input       [7:0] cmd,          // sound lines 1-8

	input             rom_wr,
	input      [13:0] rom_addr,     // 0000 1F (C000), 1000 1D (E000), 2000 1E (F000)
	input       [7:0] rom_data,

	output     [15:0] audio
);

reg [5:0] div = 0;
always @(posedge clk) if (!pause) div <= div + 6'd1;
wire ce_e  = (div == 6'd63) && !pause;                    // 894.9 kHz
wire ce_ay = (div[4:0] == 5'd31) && !pause;               // 1.79 MHz

wire rst = reset | board_reset;

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire        rw, vma;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        irqa, irqb;
cpu6800 cpu
(
	.clk(clk), .ce(ce_e), .reset_n(~rst), .irq_n(~irqb), .nmi_n(~irqa),
	.addr(a), .rw(rw), .vma(vma), .dout(cpu_do), .din(cpu_di), .sync()
);

wire ram_sel = (a[15:7] == 9'd0);
wire pia_sel = (a[15:13] == 3'b010) && (a[3:2] == 2'b11);
wire rom_sel = (a[15:14] == 2'b11) && (a[15:12] != 4'hD);

wire [7:0] ram_q, rom_q, pia_q;
dpram #(7) ram
(
	.clk(clk), .a_addr(a[6:0]), .a_din(cpu_do), .a_we(ce_e & vma & ~rw & ram_sel), .a_dout(ram_q),
	.b_addr(7'd0), .b_dout()
);
// C -> 0, E -> 1, F -> 2
wire [1:0] rom_n = {a[13] & a[12], a[13] & ~a[12]};
dpram #(14) rom
(
	.clk(clk), .a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(),
	.b_addr({rom_n, a[11:0]}), .b_dout(rom_q)
);
always @(posedge clk) cpu_di <= ram_sel ? ram_q : pia_sel ? pia_q : rom_sel ? rom_q : 8'hFF;

// ---------------------------------------------------------------- port

// The clock of the processor divided by 2048: 437 Hz
reg [10:0] tb = 0;
always @(posedge clk) if (ce_e) tb <= tb + 11'd1;

wire [7:0] pa_o, pb_o, ay1_q, ay2_q;
wire [7:0] pa_i = ((pb_o[1:0] == 2'b01) ? ay1_q : 8'hFF) & ((pb_o[3:2] == 2'b01) ? ay2_q : 8'hFF);
pia6821 pia
(
	.clk(clk), .reset(rst), .cs(ce_e & vma & pia_sel), .rw(rw), .rs(a[1:0]), .din(cpu_do), .dout(pia_q),
	.pa_i(pa_i), .pa_o(pa_o), .pb_i(8'hFF), .pb_o(pb_o), .ca1(cmd[5]), .cb1(tb[10]), .irqa(irqa), .irqb(irqb)
);

// ---------------------------------------------------------------- tone chips

wire [7:0] la1, lb1, lc1, la2, lb2, lc2, gain_sel;
// The real chip plays a tone period of 0 like 1.
jt49_bus #(.MUTE_NULL_PERIOD(0)) ay1
(
	.rst_n(~rst), .clk(clk), .clk_en(ce_ay), .bdir(pb_o[1]), .bc1(pb_o[0]), .din(pa_o),
	.sel(1'b1), .dout(ay1_q), .sound(), .A(la1), .B(lb1), .C(lc1), .sample(),
	.IOA_in(8'hFF), .IOA_out(gain_sel), .IOA_oe(), .IOB_in({2'b11, cmd[5:0]}), .IOB_out(), .IOB_oe()
);
jt49_bus #(.MUTE_NULL_PERIOD(0)) ay2
(
	.rst_n(~rst), .clk(clk), .clk_en(ce_ay), .bdir(pb_o[3]), .bc1(pb_o[2]), .din(pa_o),
	.sel(1'b1), .dout(ay2_q), .sound(), .A(la2), .B(lb2), .C(lc2), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

wire [7:0] a1, b1, c1, a2, b2, c2;
ay_level l1(.clk(clk), .in(la1), .out(a1));
ay_level l2(.clk(clk), .in(lb1), .out(b1));
ay_level l3(.clk(clk), .in(lc1), .out(c1));
ay_level l4(.clk(clk), .in(la2), .out(a2));
ay_level l5(.clk(clk), .in(lb2), .out(b2));
ay_level l6(.clk(clk), .in(lc2), .out(c2));

// Three lines of the first chip choose the volume of channel B of the second
// one ("tromba" on the 1B11142): 4.7k against 8.2k, 820, 3.3k, 150, 5.6k, 390,
// 1.5k or 47 ohms, times 1.5. In 1/256.
reg [7:0] gain;
always @(posedge clk) case (gain_sel[2:0])
	3'd0: gain <= 8'd244; 3'd1: gain <= 8'd57; 3'd2: gain <= 8'd158; 3'd3: gain <= 8'd12;
	3'd4: gain <= 8'd209; 3'd5: gain <= 8'd29; 3'd6: gain <= 8'd93;  3'd7: gain <= 8'd4;
endcase
reg [15:0] b2g;
always @(posedge clk) b2g <= b2 * gain;

reg [10:0] mix;
always @(posedge clk) mix <= {3'd0, a1} + b1 + c1 + a2 + b2g[15:8] + c2;

// The amplifier is coupled through capacitors: a 7 Hz high pass centres the level.
wire signed [17:0] raw = {2'b00, mix, 5'd0};
reg  signed [32:0] level = 0;
wire signed [17:0] ac  = raw - $signed(level[32:15]);
always @(posedge clk) if (ce_ay) level <= level + ac;
wire        over = (ac[17:15] != 3'b000) && (ac[17:15] != 3'b111);
assign audio = pause ? 16'd0 : over ? {ac[17], {15{~ac[17]}}} : ac[15:0];

endmodule
