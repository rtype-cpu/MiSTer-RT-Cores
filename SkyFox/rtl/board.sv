//============================================================================
//  Jaleco ER-8736 / ER-8737: Sky Fox, Exerizer (1987)
//
//  Two Z80, two YM2203. The main program knows no interrupts: it waits for the
//  vertical blanking by reading a port, and a coin is its NMI.
//
//  clk is 57.2727 MHz, 4 times the 14.31818 MHz crystal of the board. Its 8 MHz
//  crystal is made from that by counting 44 of 315.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             mcpu_clk,     // clk, only when the part has something to do
	input             scpu_clk,
	input             fm_clk,
	output            mcpu_go,
	output            scpu_go,
	output            fm_go,
`endif
	input             reset,
	input             pause,

	// 00000 main program (64 KB, 48 used)  10000 sound program (32 KB)
	// 18000 stars (32 KB)  80000 colour PROMs, red green blue. 20000-7FFFF go to the SDRAM
	input             rom_wr,
	input      [19:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_joy,       // E000, low = pressed
	input       [7:0] dsw0,         // E001
	input       [7:0] dsw1,         // E002, bit 0 is the blanking
	input       [7:0] dsw2,         // F001
	input             coin,

	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            spr_line,
	output            spr_rd,
	output     [18:3] spr_a,
	output      [2:0] spr_len,
	input             spr_taken,
	input             spr_burst,
	input      [15:0] spr_q,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output reg [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [4:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
wire [2:0] div = count[2:0];
assign ce_pix = (div == 3'd7);

wire [8:0] h;
wire [7:0] v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// Pause starts and ends at one point of the picture. So the processors stand still for
// whole pictures, and the game goes on exactly as without the pause.
reg halt = 0;
always @(posedge clk)
	if (reset) halt <= 0;
	else if (ce_pix && v == 8'd128 && h == 9'd64) halt <= pause;

reg  [8:0] acc = 0;
reg        half = 0, m_p = 0, m_n = 0, s_p = 0, s_n = 0, fm_cen = 0;
wire [8:0] acc_next = acc + 9'd44;
always @(posedge clk) begin
	m_p <= 0; m_n <= 0;
	if (!halt) begin
		if (acc_next >= 9'd315) begin
			acc  <= acc_next - 9'd315;
			half <= ~half;
			m_p  <= half;
			m_n  <= ~half;
		end
		else acc <= acc_next;
	end
	s_p    <= !halt && count == 5'd31;
	s_n    <= !halt && count == 5'd15;
	fm_cen <= !halt && count == 5'd31;
end

reg [9:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (s_p && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// The simulation runs these parts' clocks only when they have something to do
`ifndef VERILATOR
wire mcpu_clk = clk, scpu_clk = clk, fm_clk = clk;
`else
assign mcpu_go = m_p | m_n | ~rst_n;
assign scpu_go = s_p | s_n | ~rst_n;
assign fm_go   = fm_cen | ~rst_n;
`endif

// ---------------------------------------------------------------- main processor

wire [15:0] ma;
wire  [7:0] mdo;
reg   [7:0] mdi;
wire        m_mreq_n, m_rd_n, m_wr_n;
T80pa main_cpu
(
	.RESET_n(rst_n), .CLK(mcpu_clk), .CEN_p(m_p), .CEN_n(m_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(~coin), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(m_mreq_n), .IORQ_n(), .RD_n(m_rd_n), .WR_n(m_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

reg  mwr_old;
wire mwr   = ~m_mreq_n & ~m_wr_n;
wire bus_wr = mwr & ~mwr_old;
always @(posedge clk) mwr_old <= mwr;

wire sel_work = ma[15:12] == 4'hC;
wire sel_obj  = ma[15:12] == 4'hD;
wire sel_io   = ma[15:12] == 4'hE;

reg  [7:0] ctrl, sound_code;
wire       dma = bus_wr && sel_io && ma[3:0] == 4'hF;
always @(posedge clk) begin
	if (bus_wr && sel_io && ma[3:0] == 4'h8) ctrl <= mdo;
	if (bus_wr && sel_io && ma[3:0] == 4'h9) sound_code <= mdo;
	if (!rst_n) begin ctrl <= 0; sound_code <= 0; end
end

wire [7:0] rom0_q, rom1_q, work_q, obj_q, vid_ram_q;
wire [10:0] vid_ram_a;
dpram #(15) main_rom0
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:15] == 5'd0), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom0_q)
);
dpram #(14) main_rom1
(
	.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:14] == 6'd2), .a_dout(),
	.b_addr(ma[13:0]), .b_dout(rom1_q)
);
dpram #(12) work_ram
(
	.clk(clk), .a_addr(ma[11:0]), .a_din(mdo), .a_we(bus_wr & sel_work), .a_dout(work_q),
	.b_addr(12'd0), .b_dout()
);
dpram #(12) obj_ram
(
	.clk(clk), .a_addr(ma[11:0]), .a_din(mdo), .a_we(bus_wr & sel_obj), .a_dout(obj_q),
	.b_addr({1'b0, vid_ram_a}), .b_dout(vid_ram_q)
);

reg [7:0] port_q;
always @(posedge clk) begin
	case (ma[3:0])
		4'd0:    port_q <= in_joy;
		4'd1:    port_q <= dsw0;
		4'd2:    port_q <= {dsw1[7:1], vb};          // 1 in the blanking, see README
		default: port_q <= 8'h00;
	endcase
	mdi <= !ma[15] ? rom0_q : !ma[14] ? rom1_q : sel_work ? work_q : sel_obj ? obj_q :
	       sel_io ? port_q : (ma[3:0] == 4'd1) ? dsw2 : 8'h00;
end

// ---------------------------------------------------------------- picture

wire [14:0] star_a;
wire  [7:0] star_q, pen;
dpram #(15) star_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:15] == 5'd3), .a_dout(),
	.b_addr(star_a), .b_dout(star_q)
);

video video
(
	.clk(clk), .ce_pix(ce_pix), .div(div), .h(h), .v(v), .ctrl(ctrl), .dma(dma),
	.ram_a(vid_ram_a), .ram_q(vid_ram_q), .star_a(star_a), .star_q(star_q),
	.rom_rd(spr_rd), .rom_a(spr_a), .rom_len(spr_len), .rom_taken(spr_taken), .rom_burst(spr_burst), .rom_q(spr_q),
	.line(spr_line), .pen(pen), .late()
);

wire [3:0] c[0:2];
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : prom
	dpram #(8, 4) ram
	(
		.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data[3:0]), .a_we(rom_wr && rom_addr[19:8] == 12'h800 + g), .a_dout(),
		.b_addr(pen), .b_dout(c[g])
	);
end endgenerate

// 110, 220, 680 and 1200 ohm behind TTL outputs, black to white stretched to 0-255
function [7:0] level(input [3:0] n);
	case (n)
		4'd0:  level = 8'd0;    4'd1:  level = 8'd13;   4'd2:  level = 8'd22;   4'd3:  level = 8'd34;
		4'd4:  level = 8'd62;   4'd5:  level = 8'd76;   4'd6:  level = 8'd86;   4'd7:  level = 8'd100;
		4'd8:  level = 8'd122;  4'd9:  level = 8'd137;  4'd10: level = 8'd150;  4'd11: level = 8'd165;
		4'd12: level = 8'd207;  4'd13: level = 8'd225;  4'd14: level = 8'd237;  4'd15: level = 8'd255;
	endcase
endfunction

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : {level(c[0]), level(c[1]), level(c[2])};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

wire [15:0] sa;
wire  [7:0] sdo;
reg   [7:0] sdi;
wire        s_mreq_n, s_rd_n, s_wr_n;
T80pa sound_cpu
(
	.RESET_n(rst_n), .CLK(scpu_clk), .CEN_p(s_p), .CEN_n(s_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(s_mreq_n), .IORQ_n(), .RD_n(s_rd_n), .WR_n(s_wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(sdi), .DO(sdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire       swr = ~s_mreq_n & ~s_wr_n;
wire [7:0] srom_q, sram_q;
dpram #(15) sound_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[19:15] == 5'd2), .a_dout(),
	.b_addr(sa[14:0]), .b_dout(srom_q)
);
dpram #(11) sound_ram
(
	.clk(clk), .a_addr(sa[10:0]), .a_din(sdo), .a_we(swr && sa[15:12] == 4'h8), .a_dout(sram_q),
	.b_addr(11'd0), .b_dout()
);

wire               ym1_n = s_mreq_n | (sa[15:12] != 4'hA);
wire               ym2_n = s_mreq_n | (sa[15:12] != 4'hC);
wire         [7:0] ym1_q, ym2_q;
wire signed [15:0] fm1, fm2;
wire         [9:0] psg1, psg2;
jt03 ym1
(
	.rst(~rst_n), .clk(fm_clk), .cen(fm_cen), .din(sdo), .addr(sa[0]), .cs_n(ym1_n), .wr_n(s_wr_n), .dout(ym1_q), .irq_n(),
	.IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm1), .psg_snd(psg1), .snd(), .snd_sample(), .debug_view()
);
jt03 ym2
(
	.rst(~rst_n), .clk(fm_clk), .cen(fm_cen), .din(sdo), .addr(sa[0]), .cs_n(ym2_n), .wr_n(s_wr_n), .dout(ym2_q), .irq_n(),
	.IOA_in(8'hFF), .IOB_in(8'hFF), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(), .psg_B(), .psg_C(), .fm_snd(fm2), .psg_snd(psg2), .snd(), .snd_sample(), .debug_view()
);

always @(posedge clk)
	sdi <= !sa[15] ? srom_q : (sa[15:12] == 4'h8) ? sram_q : (sa[15:12] == 4'hA) ? ym1_q :
	       (sa[15:12] == 4'hB) ? sound_code : (sa[15:12] == 4'hC) ? ym2_q : 8'h00;

// The balance follows the schematics of related boards, Jaleco's Argus (1986) and Psychic 5 (1987), and differs from MAME.
// There the three square waves reach the mix through 1K each with 1K to ground, about 10 dB weaker against
// FM than in MAME. Sky Fox's own amplifier is not known. The amplifier is coupled through
// capacitors, so the level is centred slowly.
reg  signed [18:0] raw;
reg  signed [35:0] mean = 0;                                // about 9 Hz
wire signed [18:0] ac = raw - $signed(mean[33:15]);
wire signed [18:0] out = (ac >>> 1) + (ac >>> 2);           // x 0.75
always @(posedge clk) begin
	raw <= fm1 + fm2 + $signed(19'(psg1) * 19'd20) + $signed(19'(psg2) * 19'd20);
	if (!rst_n) mean <= {{2{raw[18]}}, raw, 15'd0};
	else if (fm_cen) mean <= mean + ac;
	audio <= halt ? 16'd0 : (out > 19'sd32767) ? 16'h7FFF : (out < -19'sd32768) ? 16'h8000 : out[15:0];
end

endmodule
