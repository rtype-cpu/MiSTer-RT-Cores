//============================================================================
//  Jantotsu (Sanritsu C2-00159, 1983)
//
//  Z80 at 4.608 MHz, a picture of 256 x 256 dots in four planes of 8 KB, two
//  SN76489A and speech from an MSM5205. Everything comes from one crystal of
//  18.432 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module jantotsu_board
`ifdef VERILATOR
#(parameter DOT = 3)                  // clocks for each dot, the crystal itself
`else
#(parameter DOT = 8)
`endif
(
	input             clk,            // DOT x 6.144 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the processor does something
	output            cpu_step,
`endif
	input             reset,
	input             pause,
	output reg        halt = 0,       // the game stands still
	input             as_mame,        // simulation: frame, interrupt and speech start of MAME
	input       [5:0] mame_late,      // simulation: cycles until that interrupt

	// 00000 program, 0C000 speech (43, 42, 41, 40), 14000 colour PROM
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_dsw1,        // port 0
	input       [7:0] in_dsw2,        // port 1, bits 7 and 6 go to the colour PROM
	input       [1:0] in_coin,        // port 4, bits 7 and 6, active low
	input       [5:0] in_key,         // port 4, the chosen row, active low
	output reg  [7:0] key_row,        // active low

	input             turn,
	input       [3:0] h_adj, v_adj,
	input       [3:0] mark1, mark2,   // letter to mark for each player, 15 none
	output            playing,        // a game with a player in it runs, not the demo

	output reg        ce_pix = 0,
	output reg  [7:0] prom_q,         // BBGGGRRR
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

// A pause begins and ends in the middle of a picture. So it lasts a whole number
// of pictures, and the processor goes on at the same place of the beam as if
// nothing had been
wire mid;
always @(posedge clk) if (reset) halt <= 0; else if (mid) halt <= pause;

reg  [2:0] pdiv = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 3'd0 : pdiv + 1'd1; ce_pix <= (pdiv == DOT - 1); end

// 9.216 MHz steps, half a clock of the Z80 each: 49.152 MHz x 3 / 16
localparam [5:0] CDIV = 2 * DOT;
reg  [4:0] cacc = 0;
reg        step = 0, half = 0;
wire [5:0] cnext = cacc + 5'd3;
always @(posedge clk) begin
	step <= 0;
	if (!halt) begin
		if (cnext >= CDIV) begin cacc <= cnext - CDIV; step <= 1; half <= ~half; end
		else cacc <= cnext[4:0];
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

// sound chips 3.072 MHz / 16, speech 384 kHz / 64
reg [12:0] sdiv = 0;
reg  [7:0] ndiv = 0;
always @(posedge clk) if (!halt) begin
	sdiv <= (sdiv == 1024 * DOT - 1) ? 13'd0 : sdiv + 1'd1;
	ndiv <= (ndiv == 32 * DOT - 1) ? 8'd0 : ndiv + 1'd1;
end
wire ce_psg = !halt && ndiv == 0;
wire vck    = !halt && sdiv == 0;

reg  [7:0] mdi;
reg        nmi = 0;
reg        rst_n = 0;
always @(posedge clk) if (reset) rst_n <= 0; else if (cen_n) rst_n <= 1;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_nmi = 1;
reg [7:0] c_mdi = 0;
wire      c_n = ~c_p;
always @(posedge cpu_clk) begin
	if (step) c_p <= ~half;
	{c_mdi, c_nmi} <= {mdi, ~nmi};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n;
wire [7:0] c_mdi = mdi;
wire       c_nmi = ~nmi;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start;
jantotsu_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .as_mame(as_mame), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start), .mid(mid),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
wire picture_end = line_start & (v == 9'd239) & ~halt;

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m1_n, mreq_n, iorq_n, wr_n, rd_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(c_nmi), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n;
reg  mwr_old = 0, iow_old = 0;
always @(posedge clk) {mwr_old, iow_old} <= {mwr_now, iow_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;

wire sel_ram  = ma[15:11] == 5'b1100_0;      // C000-C7FF
wire sel_vram = ma[15:13] == 3'b111;         // E000-FFFF, one plane of four

wire [7:0] rom_q, ram_q, vram_q[0:3];
reg  [1:0] plane;
reg        nmi_on, show;
reg  [5:0] nmi_wait = 0;

always @(posedge clk) begin
	if (!iorq_n) case (ma[2:0])
		0:       mdi <= in_dsw1;
		// Bits 7 and 6 come from the board itself: the program only accepts its interrupt with 10
		1:       mdi <= {2'b10, in_dsw2[5:0]};
		4:       mdi <= {in_coin, in_key};
		default: mdi <= 8'hFF;
	endcase
	else mdi <= sel_vram ? vram_q[plane] : sel_ram ? ram_q : (ma[15:14] != 2'b11) ? rom_q : 8'hFF;
end

dpram #(16) main_rom
(
	.clk(clk), .a_addr(rom_addr[15:0]), .a_din(rom_data), .a_we(rom_wr && !rom_addr[16] && rom_addr[15:14] != 2'b11), .a_dout(),
	.b_addr(ma), .b_dout(rom_q)
);

// The memories are cleared before the start, as MAME has them
reg  [12:0] clr = 0;
always @(posedge clk) if (!reset) clr <= 0; else clr <= clr + 1'd1;
wire [12:0] ram_a = reset ? clr : ma[12:0];
wire  [7:0] ram_d = reset ? 8'h00 : mdo;

dpram #(11) ram (.clk(clk), .a_addr(ram_a[10:0]), .a_din(ram_d), .a_we(reset | (mwr & sel_ram)), .a_dout(ram_q), .b_addr(11'd0), .b_dout());

wire [12:0] pic_a;
wire  [7:0] pic_q[0:3];
generate
	genvar p;
	for (p = 0; p < 4; p = p + 1) begin : planes
		dpram #(13) vram
		(
			.clk(clk), .a_addr(ram_a), .a_din(ram_d), .a_we(reset | (mwr & sel_vram & (plane == p))), .a_dout(vram_q[p]),
			.b_addr(pic_a), .b_dout(pic_q[p])
		);
	end
endgenerate

// Port 7: 7-6 plane, 1 picture on, 0 interrupt on. The program takes bit 0
// away at the start of its interrupt and sets it again at the end.
wire w_psg1 = iow & (ma[2:0] == 3'd0);
wire w_psg2 = iow & (ma[2:0] == 3'd1);
wire w_page = iow & (ma[2:0] == 3'd2);
wire w_talk = iow & (ma[2:0] == 3'd3);
wire w_row  = iow & (ma[2:0] == 3'd4);
wire w_mode = iow & (ma[2:0] == 3'd7);
always @(posedge clk) begin
	if (w_row)  key_row <= mdo;
	if (w_mode) {plane, show, nmi_on} <= {mdo[7:6], mdo[1:0]};
	if (as_mame) begin
		if (picture_end) nmi_wait <= mame_late;
		else if (cen_p && nmi_wait) nmi_wait <= nmi_wait - 1'd1;
		nmi <= nmi_wait == 1;
	end
	else if (!nmi_on) nmi <= 0;
	else if (picture_end) nmi <= 1;
	if (reset) begin plane <= 0; show <= 0; nmi_on <= 0; nmi <= 0; key_row <= 8'hFF; end
end

// The program's own note that somebody has paid: C001 bit 7. For the marker only
reg paid = 0;
always @(posedge clk) if (reset) paid <= 0; else if (mwr && ma == 16'hC001) paid <= mdo[7];
assign playing = paid;

// ---------------------------------------------------------------- sound

wire [14:0] psg1, psg2;
sn76489a sn1 (.clk(clk), .ce(ce_psg), .reset(~rst_n), .wr(w_psg1), .din(mdo), .out(psg1));
sn76489a sn2 (.clk(clk), .ce(ce_psg), .reset(~rst_n), .wr(w_psg2), .din(mdo), .out(psg2));

// Speech: port 2 sets the page and stops, port 3 starts. A byte of 70 ends it.
reg  [16:0] pos = 0;
reg         low = 0, stop = 1, talk = 0;
reg   [3:0] nib;
reg         sample = 0;
wire  [7:0] speech_q;
dpram #(15) speech_rom
(
	.clk(clk), .a_addr(sa_load), .a_din(rom_data), .a_we(rom_wr && !rom_addr[16] ? rom_addr[15:14] == 2'b11 : rom_wr && rom_addr[16:14] == 3'b100), .a_dout(),
	.b_addr({pos[15:14], pos[12:0]}), .b_dout(speech_q)
);
wire [14:0] sa_load = {rom_addr[16], rom_addr[13:0]};
always @(posedge clk) begin
	sample <= 0;
	if (vck && talk) begin
		if (pos[16] || (!low && speech_q == 8'h70)) begin talk <= 0; stop <= 1; end
		else begin
			nib    <= low ? speech_q[3:0] : speech_q[7:4];
			sample <= 1;
			low    <= ~low;
			if (low) pos <= pos + 1'd1;
		end
	end
	if (w_page) begin pos <= {1'b0, mdo, 8'h00}; low <= 0; talk <= as_mame; stop <= ~as_mame; end
	if (w_talk && !as_mame) begin talk <= 1; stop <= 0; end
	if (!rst_n) begin talk <= 0; stop <= 1; end
end
wire signed [11:0] voice;
msm5205 msm (.clk(clk), .sample(sample), .hold(stop), .din(nib), .out(voice));

// Weights as in MAME; the chip gives out the upper ten of its twelve bits
reg signed [17:0] mix;
always @(posedge clk) begin
	mix   <= $signed({3'd0, psg1[14:1]}) + $signed({3'd0, psg2[14:1]}) + $signed({voice[11:2], 5'd0});
	audio <= mix > 32767 ? 16'sd32767 : mix < -32768 ? -16'sd32768 : mix[15:0];
end

// ---------------------------------------------------------------- picture

// Read during eight dots, shown in the next eight
assign pic_a = {v[7:0] ^ {8{turn}}, h[7:3] ^ {5{turn}}};
function [7:0] mirror(input [7:0] b);
	mirror = {b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7]};
endfunction

reg [7:0] sh[0:3];
reg       lit = 0;                             // picture on, changes with the dots
reg [7:0] px, py;                              // place of the dot in the picture memory
integer i;
always @(posedge clk) if (ce_pix) begin
	for (i = 0; i < 4; i = i + 1)
		if (h[2:0] == 7) sh[i] <= turn ? mirror(pic_q[i]) : pic_q[i];
		else             sh[i] <= {sh[i][6:0], 1'b0};
	lit <= show;
	px <= (h[7:0] - 8'd7) ^ {8{turn}};
	py <= v[7:0] ^ {8{turn}};
end
wire [3:0] dot = {sh[3][7], sh[2][7], sh[1][7], sh[0][7]};
`include "marker.vh"

// The switches choose one of the four colour sets of the PROM
reg [7:0] prom[0:31];
always @(posedge clk) begin
	if (rom_wr && rom_addr[16:5] == 12'hA00) prom[rom_addr[4:0]] <= rom_data;
	prom_q <= lit ? prom[{in_dsw2[7], in_dsw2[6] | mdot[3], mdot[2:0]}] : 8'h00;
end

endmodule
