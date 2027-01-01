//============================================================================
//  Cosmic Chasm: Z80 half of the audio board (sheets 1-4), with the audio
//  personality board (72-12054)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The Z80 has wait states for fetches (U61) and for 6000-7FFF (U62), from the schematics of
// the audio board; MAME does not model them.
//
// The channels A, B and C of each sound chip share one 1K resistor, from the schematics (R1
// and R2); this differs from MAME, which gives each channel its own.
//
// One channel is 1.9 times as loud as a square wave, from the resistors R4 to R9 in the
// schematics; this differs from MAME, where the square wave is the louder one.
module sound
(
	input             clk,            // 32 MHz
	input             reset,
	input             pause,
	input             as_mame,        // simulation: MAME's clocks, no wait states
	input             loud_sq,        // menu: square waves as loud as in MAME

	input             rom_wr,
	input      [11:0] rom_a,
	input       [7:0] rom_d,

	input       [7:0] cmd_lo, cmd_hi,
	input             cmd_full,       // command register full, also the NMI
	output reg        cmd_taken,      // one clock
	output reg  [7:0] stat_lo, stat_hi,
	output reg        stat_set,       // one clock
	input             stat_full,

	input       [2:0] coin,           // pressed: 1

	output reg signed [15:0] audio
);

// ------------------------------------------------------------ clocks: 14.31818 MHz / 4 and / 8
// halves of the processor clock, 7.15909 MHz out of 32 (MAME: 7.168458)
wire [31:0] inc = as_mame ? 32'd962129263 : 32'd960882614;
reg  [31:0] acc;
reg         half, ce_p, ce_n, ay_div, ce_ay;
always @(posedge clk) begin
	reg [32:0] s;
	s = {1'b0, acc} + {1'b0, inc};
	ce_p <= 0; ce_n <= 0; ce_ay <= 0;
	if (~pause) begin
		acc <= s[31:0];
		if (s[32]) begin
			half <= ~half;
			ce_p <= ~half; ce_n <= half;
			if (half) begin ay_div <= ~ay_div; ce_ay <= ay_div; end
		end
	end
	if (reset & pause) begin acc <= 0; half <= 0; ay_div <= 0; end
end

// ------------------------------------------------------------ processor
wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n, wait_n, int_req;
T80pa z80
(
	.RESET_n(~reset), .CLK(clk), .CEN_p(ce_p), .CEN_n(ce_n), .WAIT_n(wait_n), .INT_n(~int_req), .NMI_n(~cmd_full),
	.BUSRQ_n(1'b1), .M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n), .RFSH_n(rfsh_n),
	.A(a), .DI(din), .DO(dout)
);
wire mem_rd = ~mreq_n & ~rd_n, mem_wr = ~mreq_n & ~wr_n;
wire io_wr  = ~iorq_n & ~wr_n, inta = ~iorq_n & ~m1_n;
reg  mr_d, mw_d, iw_d, ia_d, f_d;
always @(posedge clk) begin mr_d <= mem_rd; mw_d <= mem_wr; iw_d <= io_wr; ia_d <= inta; f_d <= mem_rd & ~m1_n; end
wire mem_rd_end = ~mem_rd & mr_d, mem_wr_stb = mem_wr & ~mw_d, io_wr_stb = io_wr & ~iw_d;
wire inta_end = ~inta & ia_d, fetch_end = ~(mem_rd & ~m1_n) & f_d;
reg [15:0] ad; always @(posedge clk) if (mem_rd) ad <= a;     // address of the read that ends

// One wait for an instruction fetch (U61), two for 6000-7FFF (U62)
reg [1:0] m1_w, io_w;
wire any_io = ~mreq_n & rfsh_n & (a[14:13] == 2'b11);
always @(posedge clk) begin
	if (m1_n)  m1_w <= 0; else if (ce_p & ~&m1_w) m1_w <= m1_w + 1'd1;
	if (~any_io) io_w <= 0; else if (ce_p & ~&io_w) io_w <= io_w + 1'd1;
end
assign wait_n = as_mame | ~((~m1_n & ~mreq_n & m1_w == 0) | (any_io & io_w < 2));

// ------------------------------------------------------------ memory
wire [7:0] rom_q, ram_q;
sdpram #(12) rom (.clk(clk), .wa(rom_a), .d(rom_d), .we(rom_wr), .ra(a[11:0]), .q(rom_q));
// 4000-43FF. 5000-53FF is on the personality board and left out in Cosmic Chasm, MAME has it: kept apart here
sdpram #(11) ram (.clk(clk), .wa({a[12], a[9:0]}), .d(dout), .we(mem_wr_stb & (a[14:13] == 2'b10)), .ra({a[12], a[9:0]}), .q(ram_q));

// ------------------------------------------------------------ registers, 6000-6FFF: A6, A5, A0
wire sel_wr = mem_wr_stb & (a[14:12] == 3'd6);
wire [2:0] r = {a[6:5], a[0]};
wire [2:0] rd_r = {ad[6:5], ad[0]};

reg  coin_flag, coin_d;
wire coin_any = |coin;
always @(posedge clk) begin
	cmd_taken <= 0; stat_set <= 0;
	coin_d <= coin_any;
	if (coin_any & ~coin_d) coin_flag <= 1;
	if (sel_wr) case (r)
		4: stat_lo <= dout;
		5: begin stat_hi <= dout; stat_set <= 1; end
		7: coin_flag <= 0;
		default: ;
	endcase
	if (mem_rd_end & (ad[14:12] == 3'd6) & (rd_r == 5)) cmd_taken <= 1;
	if (reset) begin coin_flag <= 0; stat_lo <= 0; stat_hi <= 0; end
end
wire [1:0] nc = as_mame ? 2'b00 : 2'b11;         // open inputs of U28

wire [7:0] ay_q[0:1], ctc_q, vec;
reg  [7:0] vec_q;                                // T80 takes the vector half a clock after IORQ has ended
reg        vec_h;
always @(posedge clk) begin
	if (inta) begin vec_q <= vec; vec_h <= 1; end
	else if (ce_n | reset) vec_h <= 0;
end
always @* begin
	din = 8'hFF;
	if (inta) din = vec;
	else if (vec_h) din = vec_q;
	else if (~iorq_n) din = a[7] ? 8'hFF : ctc_q;
	else case (a[14:12])
		0: din = rom_q;
		4, 5: din = ram_q;
		6: case (r)
			0: din = {cmd_full, stat_full, nc, coin_flag, ~coin};
			1: din = ay_q[0];
			3: din = ay_q[1];
			4: din = cmd_lo;
			5: din = cmd_hi;
			default: ;
		endcase
		default: ;
	endcase
end

// ------------------------------------------------------------ CTC
reg [7:0] opc;
reg       ed, reti;
always @(posedge clk) begin
	reti <= 0;
	if (mem_rd) opc <= din;
	if (fetch_end) begin ed <= opc == 8'hED; reti <= ed & (opc == 8'h4D); end
	if (reset) ed <= 0;
end
wire [3:0] zc;
z80ctc ctc
(
	.clk(clk), .ce(ce_p), .reset(reset), .cs_wr(io_wr_stb & ~a[7]), .addr(a[1:0]), .din(dout), .dout(ctc_q),
	.trg({1'b1, cmd_full, 1'b1, coin_flag}), .zc(zc), .int_req(int_req), .iei(1'b1), .ieo(), .serving(),
	.ack(inta_end), .reti(reti), .vector(vec)
);
reg sq1, sq2;                                     // U34
always @(posedge clk) begin
	if (zc[1]) sq1 <= ~sq1;
	if (zc[2]) sq2 <= ~sq2;
	if (reset) begin sq1 <= 0; sq2 <= 0; end
end

// ------------------------------------------------------------ two AY-3-8912
wire [9:0] ay_snd[0:1];                         // sum of the conductances, 255: one channel at full volume
wire [7:0] ay_a[0:1], ay_b[0:1], ay_c[0:1];
genvar i;
generate for (i = 0; i < 2; i = i + 1) begin : ay
	reg [3:0] ra;
	always @(posedge clk) if (reset) ra <= 0; else if (sel_wr & (r == {1'b0, i[0], 1'b0})) ra <= dout[3:0];
	jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .AY_LOAD_2K(2)) chip
	(
		.rst_n(~reset), .clk(clk), .clk_en(ce_ay), .addr(ra), .cs_n(1'b0), .wr_n(~(sel_wr & (r == {1'b0, i[0], 1'b1}))), .din(dout), .sel(1'b1),
		.dout(ay_q[i]), .sound(ay_snd[i]), .A(ay_a[i]), .B(ay_b[i]), .C(ay_c[i]), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
	);
end endgenerate

// ------------------------------------------------------------ mix
// Audio personality board: A, B and C of each AY are tied together on one resistor of 1K (R1, R2), so two or three
// channels do not add up in full: volts = 5 g / (g + 1.0004 mS), g from 0.19 mS (all off) up by 0.364 mS a channel.
// Then R4, R5 75K for each AY (0.98 V for one channel at full volume) and R7, R9 620K for each square wave (4.2 V):
// one channel is 1.9 times as loud as one square wave. C3-C6 take out the steady part.
(* romstyle = "logic" *) reg [10:0] tied[0:1023];
initial for (int n = 0; n < 1024; n++) tied[n] = 11'((2190 * n + (n + 836) / 2) / (n + 836));
reg  [10:0] ay_v[0:1];
always @(posedge clk) begin ay_v[0] <= tied[ay_snd[0]]; ay_v[1] <= tied[ay_snd[1]]; end

// MAME: a resistor for each channel, the square wave five times as loud as a channel. For the comparison only
function [12:0] one(input [7:0] g); one = 13'((32'd1001 * g) / (g + 32'd747)); endfunction
wire [12:0] mame = one(ay_a[0]) + one(ay_b[0]) + one(ay_c[0]) + one(ay_a[1]) + one(ay_b[1]) + one(ay_c[1]) + (sq1 ? 13'd1275 : 13'd0) + (sq2 ? 13'd1275 : 13'd0);

reg  signed [27:0] dc;
wire        [12:0] sum  = as_mame ? mame : {2'd0, ay_v[0]} + {2'd0, ay_v[1]} + (sq1 ? 13'd265 : 13'd0) + (sq2 ? 13'd265 : 13'd0);
// menu: MAME's balance, a square wave five times as loud as a channel; the whole then at half volume, for room
wire        [12:0] loud = {2'd0, ay_v[0]} + {2'd0, ay_v[1]} + (sq1 ? 13'd2560 : 13'd0) + (sq2 ? 13'd2560 : 13'd0);
wire signed [17:0] in18 = (loud_sq & ~as_mame) ? {2'b00, loud, 3'd0} : {1'b0, sum, 4'd0};
wire signed [17:0] hp   = in18 - 18'(dc >>> 10);
reg   [8:0] t;
always @(posedge clk) begin
	t <= t + 1'd1;
	if (&t) begin                                 // 62.5 kHz: 10 Hz
		dc <= dc + {{10{hp[17]}}, hp};
		audio <= hp > 18'sd32767 ? 16'sd32767 : hp < -18'sd32768 ? -16'sd32768 : hp[15:0];
	end
	if (reset) begin t <= 0; dc <= 0; audio <= 0; end
end
endmodule
