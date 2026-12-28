//============================================================================
//  Alpha Denshi sound board 59MC07
//
//  8085 at 3.072 MHz, 8155, MSM5232, AY-3-8910 and two 6-bit D/A outputs that
//  play speech. Memory map and mixing levels follow MAME's ad_sound.cpp
//  (BSD-3-Clause, Acho A. Tang, Nicola Salmoria).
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
wire               solo8, solo16, noise;
msm5232 msm
(
	.clk(clk), .cen(cen_msm), .rst(reset), .addr(a[3:0]), .din(dout), .we(wr_msm),
	.o2_1(o2a), .o4_1(o4a), .o8_1(o8a), .o16_1(o16a),
	.o2_2(o2b), .o4_2(o4b), .o8_2(o8b), .o16_2(o16b),
	.solo8(solo8), .solo16(solo16), .noise(noise)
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

// ---------------------------------------------------------------- cymbal, hi-hat, bongos
// The board makes them with analog circuits. The noise levels are MAME's. The
// bongos are plain decaying tones with guessed pitches (added: MAME needs
// recordings for them).
reg  [7:0] ioa_l, iob_l;
reg [11:0] cym, hat;
wire hit1 = ioa[7] & ~ioa_l[7], hit2 = ioa[3] & ~ioa_l[3], hit3 = iob[7] & ~iob_l[7];
wire [18:0] cym_d = cym * 7'd123, hat_d = hat * 7'd123;
always @(posedge clk) begin
	ioa_l <= ioa; iob_l <= iob;
	if (tick60 & ~pause) begin
		cym <= cym - cym_d[18:11] - |cym;
		hat <= hat - hat_d[18:11] - |hat;
	end
	if (iob[3] & ~iob_l[3]) cym <= 4095;
	if (iob[2] & ~iob_l[2]) hat <= 3276;
	if (iob != iob_l && !iob[6]) hat <= 0;
	if (reset) begin cym <= 0; hat <= 0; ioa_l <= 0; iob_l <= 0; end
end
reg [12:0] nvol;
wire [13:0] cym3 = cym * iob[1:0];                      // thirds
always @(posedge clk) nvol <= {1'b0, hat} + {1'b0, cym3[13:2]} + {3'b0, cym3[13:4]} + {5'b0, cym3[13:6]};

wire signed [15:0] bongo;
bongos bongos
(
	.clk(clk), .reset(reset), .pause(pause),
	.hit({hit3, hit2, hit1}), .vol1(ioa[5:4]), .vol2(ioa[1:0]), .vol3(iob[5:4]), .out(bongo)
);

// ---------------------------------------------------------------- mixer
// Levels in 1/32768 of full scale, one product for each clk.
reg  [3:0] ms;
reg signed [13:0] mx; reg [3:0] mv; reg [11:0] mk;
reg signed [18:0] mp; reg [11:0] mk1;
reg signed [31:0] mq;
reg signed [21:0] sum, mix;
reg  [2:0] mvld;
wire signed [13:0] sol8  = solo8  ? 14'sd1024 : -14'sd1024;
wire signed [13:0] sol16 = solo16 ? 14'sd1024 : -14'sd1024;
always @(posedge clk) begin
	ms <= ms + 1'd1;
	mvld <= {mvld[1:0], ms < 10};
	case (ms)
		0: begin mx <= o2a;   mv <= pa[7:4]; mk <= 1390; end    // 22k
		1: begin mx <= o4a;   mv <= pa[7:4]; mk <= 2039; end    // 15k
		2: begin mx <= o8a;   mv <= pa[7:4]; mk <= 3058; end    // 10k
		3: begin mx <= o16a;  mv <= pa[7:4]; mk <= 3058; end
		4: begin mx <= o2b;   mv <= pa[3:0]; mk <= 1390; end
		5: begin mx <= o4b;   mv <= pa[3:0]; mk <= 2039; end
		6: begin mx <= o8b;   mv <= pa[3:0]; mk <= 3058; end
		7: begin mx <= o16b;  mv <= pa[3:0]; mk <= 3058; end
		8: begin mx <= sol8;  mv <= pc[3:0]; mk <= 3058; end
		9: begin mx <= sol16; mv <= pc[5] ? pc[3:0] : 4'd0; mk <= 3058; end
		default: begin mx <= 0; mv <= 0; end
	endcase
	mp  <= mx * $signed({1'b0, mv}); mk1 <= mk;
	mq  <= mp * $signed({1'b0, mk1});
	if (mvld[2]) sum <= sum + {{6{mq[31]}}, mq[31:16]};
	if (ms == 15) begin
		mix <= sum + $signed({1'b0, ay_mix}) + $signed({1'b0, dac_mix}) + $signed({1'b0, noi_mix}) + {{6{bongo[15]}}, bongo};
		sum <= 0;
	end
end
reg [15:0] ay_mix, dac_mix, noi_mix;
wire [9:0] ay_s = ay_a + ay_b + ay_c;
wire [6:0] dac_s = dac1 + dac2;
wire [16:0] ay_p = {ay_s, 2'b00} * 5'd27;
wire [24:0] noi_p = nvol * 12'd2752;
always @(posedge clk) begin
	ay_mix  <= {3'd0, ay_p[16:4]};
	dac_mix <= dac_s * 9'd364;
	noi_mix <= noise ? {3'd0, noi_p[24:12]} : 16'd0;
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

//----------------------------------------------------------------------------
// Three decaying tones: x += k*y, y -= k*x, then both lose a little.
module bongos
(
	input              clk, reset, pause,
	input        [2:0] hit,
	input        [1:0] vol1, vol2, vol3,
	output reg signed [15:0] out
);
reg [9:0] div;
reg signed [19:0] x[0:2], y[0:2];
reg [1:0] n; reg [1:0] st;
reg [2:0] pend;
wire [1:0] vol = (n == 0) ? vol1 : (n == 1) ? vol2 : vol3;
// k = 2 pi f / 46875 * 65536 for 400, 280 and 190 Hz
wire signed [13:0] k = (n == 0) ? 14'sd3514 : (n == 1) ? 14'sd2460 : 14'sd1669;
wire signed [19:0] xn = x[n], yn = y[n];
wire signed [33:0] ky = yn * k, kx = xn * k;
wire signed [17:0] dx = ky[33:16], dy = kx[33:16];
reg signed [17:0] s;
always @(posedge clk) begin
	div  <= div + 1'd1;
	pend <= pend | hit;
	if (reset) begin
		x[0] <= 0; x[1] <= 0; x[2] <= 0; y[0] <= 0; y[1] <= 0; y[2] <= 0; pend <= 0; n <= 3; st <= 0; out <= 0; s <= 0;
	end
	else if (div == 0 && !pause) begin n <= 0; st <= 0; s <= 0; end
	else if (n != 3) begin
		st <= st + 1'd1;
		case (st)
			0: if (pend[n]) begin y[n] <= vol * 17'd36700; x[n] <= 0; pend[n] <= hit[n]; end
			1: x[n] <= xn + dx - (xn >>> 11);
			2: y[n] <= yn - dy - (yn >>> 11);
			3: begin s <= s + (xn >>> 4); n <= n + 1'd1; end
		endcase
	end
	else out <= s[15:0];
end
endmodule
