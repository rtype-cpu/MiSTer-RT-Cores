//============================================================================
//  Alpha Denshi sound board 59MC07
//
//  8085 at 3.072 MHz, 8155, MSM5232, AY-3-8910 and two 6-bit D/A outputs that
//  play speech. Memory map follows MAME's ad_sound.cpp (BSD-3-Clause, Acho A.
//  Tang, Nicola Salmoria). Mixing levels and filters follow the schematic
//  "SOUND BOARD NO.59 MC 07", Rev 1.1, 2008, see analog.sv. The balance of
//  music, drums and voices was set by trimmers; its starting point is MAME's.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module sound_board
(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,
	input             tick60,         // one pulse for each picture

	input       [7:0] cmd,
	input             cmd_we,
	input       [6:0] frq,            // FRQ pot, 0-100

	input             rom_wr,         // download, offsets of the whole image
	input      [17:0] rom_a,
	input       [7:0] rom_d,

	output            undoc,
	output     [15:0] dbg_addr,
	output      [7:0] dbg_data,
	output            dbg_wr, dbg_io,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks
// 6.144 MHz crystal: 3.072 MHz = 48 * 8 / 125
reg [6:0] acc;
reg       cen, ay_div, cen_ay;
wire [7:0] acc_n = {1'b0, acc} + 8'd8;
always @(posedge clk) begin
	cen <= 0; cen_ay <= 0;
	if (pause) ;
	else if (acc_n >= 125) begin
		acc <= acc_n[6:0] - 7'd125;
		cen <= 1;
		ay_div <= ~ay_div;
		cen_ay <= ay_div;
	end
	else acc <= acc_n[6:0];
	if (reset) begin acc <= 0; ay_div <= 0; end
end

// The MSM5232 clock comes from an oscillator set by the FRQ pot:
// 214 kHz + 59.3 kHz for each step. Phase step = frequency * 2^24 / 48 MHz.
reg [24:0] msm_acc;
reg        cen_msm;
reg [23:0] msm_inc;
always @(posedge clk) begin
	msm_inc <= 24'd74799 + frq * 15'd20727;
	if (pause) cen_msm <= 0;
	else {cen_msm, msm_acc[23:0]} <= {1'b0, msm_acc[23:0]} + {1'b0, msm_inc};
	msm_acc[24] <= 0;
end

// ---------------------------------------------------------------- processor
wire [15:0] a;
wire  [7:0] dout;
reg   [7:0] din;
wire        rd, wr, io, inta, to;
reg         trap, r75, intr;

i8085 cpu
(
	.clk(clk), .cen(cen), .rst(reset),
	.addr(a), .dout(dout), .din(din), .rd(rd), .wr(wr), .io(io),
	.trap(trap), .rst75(r75), .intr(intr), .inta(inta), .undoc(undoc)
);
assign dbg_addr = a; assign dbg_data = dout; assign dbg_wr = wr; assign dbg_io = io;

reg [7:0] rom[0:49151];
reg [7:0] rom_q;
wire [17:0] rom_off = rom_a - 18'h10000;
always @(posedge clk) begin
	if (rom_wr && rom_a >= 18'h10000 && rom_a < 18'h1C000) rom[rom_off[15:0]] <= rom_d;
	rom_q <= rom[a[15:14] == 3 ? 16'd0 : a];
end

wire cs_io  = ~io & (a[15:8] == 8'hC0);
wire cs_ram = ~io & (a[15:8] == 8'hE0);
wire [7:0] ram_q, io_q;
reg  [7:0] latch;
always @(posedge clk)
	din <= io ? ((a[7:3] == 5'b11100) ? io_q : 8'hFF)
	     : (a[15:14] != 3) ? rom_q
	     : cs_ram ? ram_q
	     : (cs_io && a[7:0] == 8'h00) ? latch : 8'hFF;

wire wr_c = wr & cs_io;
wire wr_msm = wr_c && a[7:4] == 4'h8 && a[3:0] < 14;
wire wr_ay  = wr_c && a[7:1] == 7'b1010_000;
wire wr_dac = wr_c && (a[7:0] == 8'hD0 || a[7:0] == 8'hE0);
wire wr_f   = wr_c && a[7:3] == 5'b1111_1;

// rd comes when the address has already moved on
reg io_l;
always @(posedge clk) io_l <= io & (a[7:0] == 8'hE0);
wire io_rd = rd & io_l;

wire [7:0] pa, pb;
wire [5:0] pc;
i8155 ppi
(
	.clk(clk), .cen(cen), .rst(reset),
	.addr(a[7:0]), .din(dout), .ram_we(wr & cs_ram), .io_we(wr & io & (a[7:3] == 5'b11100)),
	.io_rd(io_rd), .ram_q(ram_q), .io_q(io_q),
	.pa(pa), .pb(pb), .pc(pc), .to(to)
);

reg       to_l;
reg [5:0] dac, dac1, dac2;
always @(posedge clk) begin
	r75  <= 0;
	to_l <= to;
	if (to_l & ~to) trap <= 1;
	if (inta) intr <= 0;
	if (wr_f) case (a[2:0])
		0: trap  <= 0;
		1: r75   <= 1;
		2: intr  <= 1;
		7: latch <= 0;
		default:;
	endcase
	if (cmd_we) latch <= cmd;
	if (wr_dac) dac <= dout[5:0];
	if (pb[0]) dac1 <= dac;
	if (pb[1]) dac2 <= dac;
	if (reset) begin trap <= 0; intr <= 0; latch <= 0; dac <= 0; dac1 <= 0; dac2 <= 0; to_l <= 1; end
end

// ---------------------------------------------------------------- MSM5232
wire signed [13:0] o2a, o4a, o8a, o16a, o2b, o4b, o8b, o16b;
wire               solo8, solo16, noise, gate;
msm5232 msm
(
	.clk(clk), .cen(cen_msm), .rst(reset), .addr(a[3:0]), .din(dout), .we(wr_msm),
	.o2_1(o2a), .o4_1(o4a), .o8_1(o8a), .o16_1(o16a),
	.o2_2(o2b), .o4_2(o4b), .o8_2(o8b), .o16_2(o16b),
	.solo8(solo8), .solo16(solo16), .noise(noise), .gate(gate)
);

// ---------------------------------------------------------------- AY-3-8910
reg        ay_wr; reg [3:0] ay_reg; reg [7:0] ay_din;
wire [7:0] ay_a, ay_b, ay_c, ioa, iob;
always @(posedge clk) begin
	if (cen_ay) ay_wr <= 0;
	if (wr_ay) begin
		if (a[0]) ay_reg <= dout[3:0];
		else begin ay_din <= dout; ay_wr <= 1; end
	end
	if (reset) begin ay_wr <= 0; ay_reg <= 0; end
end
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay      // the AY-3-8910's own levels and envelope
(
	.rst_n(~reset), .clk(clk), .clk_en(cen_ay), .addr(ay_reg), .cs_n(1'b0), .wr_n(~ay_wr), .din(ay_din),
	.sel(1'b1), .dout(), .sound(), .A(ay_a), .B(ay_b), .C(ay_c), .sample(),
	.IOA_in(8'hFF), .IOA_out(ioa), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(iob), .IOB_oe()
);

// ---------------------------------------------------------------- bass, drums, D/A filters
wire signed [25:0] bass, drums;              // 2^-20 volt
wire signed [17:0] voice1, voice2;
analog59 analog
(
	.clk(clk), .reset(reset), .pause(pause),
	.gate(gate), .solo8(solo8), .solo16(solo16), .pc(pc), .bass_vol(weight(pc[3:0])), .bass(bass),
	.ioa(ioa), .iob(iob), .noise(noise), .drums(drums),
	.dac1(dac1), .dac2(dac2), .voice1(voice1), .voice2(voice2)
);

// 4066 switches with 82K, 39K, 22K and 10K
function [7:0] weight(input [3:0] v);
	case (v)
		0: weight = 0;     1: weight = 16;    2: weight = 34;    3: weight = 50;
		4: weight = 60;    5: weight = 76;    6: weight = 93;    7: weight = 109;
		8: weight = 131;   9: weight = 147;   10: weight = 165;  11: weight = 181;
		12: weight = 191;  13: weight = 207;  14: weight = 224;  default: weight = 240;
	endcase
endfunction

// ---------------------------------------------------------------- mixer
// Levels in 1/32768 of full scale, every 16 clk. The four outputs of a group
// meet through 22K, 15K, 10K and 10K and pass 0.1 uF: with the 7.5K pull-ups a
// high-pass at 306 Hz. The amplifier of group 2 has 39K where group 1 has 22K.
reg  [3:0] ms;
reg signed [13:0] mx; reg [11:0] mk;
reg signed [26:0] mp;
reg signed [27:0] acc1, acc2, grp1, grp2;
reg signed [37:0] low1, low2;
wire signed [28:0] high1 = grp1 - $signed(low1[37:10]), high2 = grp2 - $signed(low2[37:10]);
reg signed [47:0] hk1, hk2;
reg signed [37:0] gv1, gv2;
reg signed [47:0] gl1, gl2;
reg signed [38:0] bd;
reg signed [21:0] mix;
always @(posedge clk) begin
	ms <= ms + 1'd1;
	case (ms[2:0])
		0: begin mx <= o2a;  mk <= 1390; end    // 22k
		1: begin mx <= o4a;  mk <= 2039; end    // 15k
		2: begin mx <= o8a;  mk <= 3058; end    // 10k
		3: begin mx <= o16a; mk <= 3058; end
		4: begin mx <= o2b;  mk <= 1390; end
		5: begin mx <= o4b;  mk <= 2039; end
		6: begin mx <= o8b;  mk <= 3058; end
		7: begin mx <= o16b; mk <= 3058; end
	endcase
	mp <= mx * $signed({1'b0, mk});
	if (!ms[3] && ms >= 2 && ms < 6) acc1 <= acc1 + mp;
	if (ms >= 6 && ms < 10)          acc2 <= acc2 + mp;
	if (ms == 10) begin grp1 <= acc1; grp2 <= acc2; acc1 <= 0; acc2 <= 0; end
	hk1 <= high1 * 19'sd1344; hk2 <= high2 * 19'sd1344;            // 2 pi 306 Hz / 3 MHz in 2^-21
	gv1 <= high1 * $signed({1'b0, weight(pa[7:4])});
	gv2 <= high2 * $signed({1'b0, weight(pa[3:0])});
	gl1 <= gv1 * 10'sd192;                                         // 0.75
	gl2 <= gv2 * 10'sd340;                                         // 0.75 * 39 / 22
	bd  <= (27'(bass) + 27'(drums)) * 13'sd2400;                   // 2400 for 1 volt: a bass note starts as loud as in MAME
	if (ms == 15) begin
		low1 <= low1 + (hk1 >>> 11);
		low2 <= low2 + (hk2 >>> 11);
		mix  <= 22'(gl1 >>> 28) + 22'(gl2 >>> 28) + 22'(bd >>> 20) + $signed({1'b0, ay_mix}) + dac_mix;
	end
	if (reset) begin low1 <= 0; low2 <= 0; acc1 <= 0; acc2 <= 0; grp1 <= 0; grp2 <= 0; ms <= 0; end
end
reg [15:0] ay_mix;
reg signed [17:0] dac_mix;
reg signed [27:0] dac_p;
wire [9:0] ay_s = ay_a + ay_b + ay_c;
wire [16:0] ay_p = {ay_s, 2'b00} * 5'd27;
always @(posedge clk) begin
	ay_mix  <= {3'd0, ay_p[16:4]};
	dac_p   <= (19'(voice1) + 19'(voice2)) * 10'sd364;
	dac_mix <= 18'(dac_p >>> 10);
end

// the constant part is taken out, about 8 Hz
reg signed [33:0] dc;
reg  [6:0] dcdiv;
wire signed [21:0] ac = mix - $signed(dc[33:12]);
always @(posedge clk) begin
	dcdiv <= dcdiv + 1'd1;
	if (&dcdiv) dc <= dc + (ac >>> 1);
	audio <= (ac > 32767) ? 16'sh7FFF : (ac < -32768) ? 16'sh8000 : ac[15:0];
	if (reset) dc <= 0;
end

endmodule
