//============================================================================
//  Dai-Fugo (Seta Kikaku / Sega / Esco, 1983)
//
//  Z80, one layer of 34 x 28 tiles in 3 planes placed by a HD46505, AY-3-8910
//  whose port B reads the switches, 8741 for coins and keys (see iomcu.sv).
//  Everything comes from one crystal of 12 MHz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module daifugo_board
`ifdef VERILATOR
#(parameter K = 1)                    // clocks for each clock of the crystal
`else
#(parameter K = 4)
`endif
(
	input             clk,            // K x 12 MHz
`ifdef VERILATOR
	input             cpu_clk,        // has an edge only where the processor does something
	output            cpu_step,
	input             sim_irq,        // MAME's interrupt, in the place of the board's own
`endif
	input             reset,
	input             pause_in,
	output            stopped,        // the pause really is on: from the end of one picture to the end of another
	input             as_mame,        // simulation: interrupt from sim_irq

	// 0000 program, 7000 tiles (planes 0, 1, 2), D000 colour PROM, D020 table PROM
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in_dsw,         // port B of the sound chip
	input      [15:1] keys1, keys2,   // panels by number, active high
	input       [2:1] coin,           // active high
	output      [2:1] counter,

	input             turn,
	input       [3:0] h_adj, v_adj,
	input       [3:0] mark1, mark2,   // letter to mark for each player, 1 = A, 0 none
	output reg  [7:0] cards1, cards2, // letters in the picture, bit 0 = A

	output            ce_pix,
	output reg [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

// ---------------------------------------------------------------- clocks

localparam [3:0] DOT = 2 * K;         // 6 MHz
reg  [3:0] pdiv = 0;
reg        ce_dot = 0;
always @(posedge clk) begin pdiv <= (pdiv == DOT - 1) ? 4'd0 : pdiv + 1'd1; ce_dot <= (pdiv == DOT - 1); end
assign ce_pix = ce_dot;

// Pause begins and ends between two pictures, at the same place of the picture. The interrupt of the picture it begins with
// is kept, those until it ends are left out, so the game goes on as if there had been no pause.
wire       frame_end;
reg        pause = 0;
always @(posedge clk) if (reset) pause <= 0; else if (frame_end) pause <= pause_in;

assign stopped = pause;

// Processor: a quarter of the crystal, 3 MHz. Half a clock for each step.
localparam [3:0] CDIV = 2 * K;
reg  [3:0] cacc = 0;
reg        step = 0, half = 0;
always @(posedge clk) begin
	step <= 0;
	if (!pause) begin
		if (cacc >= CDIV - 1) begin cacc <= 0; step <= 1; half <= ~half; end
		else cacc <= cacc + 1'd1;
	end
end
wire cen_p = step &  half;
wire cen_n = step & ~half;

// Sound chip: an eighth, 1.5 MHz
reg  [4:0] adiv = 0;
always @(posedge clk) if (!pause) adiv <= (adiv == 8 * K - 1) ? 5'd0 : adiv + 1'd1;
wire ce_ay = !pause && adiv == 0;

reg  [7:0] mdi;
reg        irq = 0;
reg        rst_n = 0;
wire       bite;
always @(posedge clk) if (reset | bite) rst_n <= 0; else if (cen_n) rst_n <= 1;

// The simulation gives the processor its inputs half a cycle early, so that
// nothing of it has to be worked out in the clocks between
`ifdef VERILATOR
assign cpu_step = step | ~rst_n;
reg       c_p = 1, c_irq = 1;
reg [7:0] c_mdi = 0;
wire      c_n = ~c_p;
always @(posedge cpu_clk) begin
	if (step) c_p <= ~half;
	{c_mdi, c_irq} <= {mdi, ~(as_mame ? sim_irq : irq)};
end
`else
wire       cpu_clk = clk, c_p = cen_p, c_n = cen_n;
wire [7:0] c_mdi = mdi;
wire       c_irq = ~irq;
`endif

// ---------------------------------------------------------------- picture timing

wire [8:0] h, v;
wire       line_start;
daifugo_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .line_start(line_start),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);
assign frame_end = line_start & (v == 9'd223);
wire picture_end = frame_end & ~pause;

// ---------------------------------------------------------------- processor

wire [15:0] ma;
wire  [7:0] mdo;
wire        m1_n, mreq_n, iorq_n, wr_n, rd_n;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(c_p), .CEN_n(c_n),
	.WAIT_n(1'b1), .INT_n(c_irq), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(ma), .DI(c_mdi), .DO(mdo),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire mwr_now = ~mreq_n & ~wr_n;
wire iow_now = ~iorq_n & ~wr_n;
wire ack     = ~iorq_n & ~m1_n;
reg  mwr_old = 0, iow_old = 0;
always @(posedge clk) {mwr_old, iow_old} <= {mwr_now, iow_now};
wire mwr = mwr_now & ~mwr_old;
wire iow = iow_now & ~iow_old;

always @(posedge clk) if (!rst_n | ack) irq <= 0; else if (picture_end) irq <= 1;

// The program of an unattended board starts again when port 24 isn't written for a long time. How long is not known
reg [23:0] dog = 0;
assign bite = dog == 24'd9000000;                             // 3 s, as in MAME
always @(posedge clk) if (reset | bite | (iow && ma[7:0] == 8'h24)) dog <= 0; else if (cen_p) dog <= dog + 1'd1;

wire [7:0] rom_q, ram_q, code_q, attr_q, ay_q, mcu_q;

// 8464-867F. Nothing is known about what answers here. The program wants B6 at 8465, 84 at 8469, 00 at 8471 and bytes at
// 8630-867F whose sum is 4D, or it stops or misbehaves on purpose. 8464 is read but not used. Same values as in MAME.
reg [7:0] lock_q;
always @(*) case (ma[10:0])
	11'h465: lock_q = 8'hB6;
	11'h469: lock_q = 8'h84;
	11'h630: lock_q = 8'h4D;
	default: lock_q = 8'h00;
endcase
wire sel_mcu = ma[15:1] == 15'h4000;

always @(posedge clk) begin
	if (!iorq_n) mdi <= !m1_n ? 8'hFF : ma[7:0] == 8'h40 ? ay_q : 8'h00;
	else case (ma[15:11])
		5'h10:   mdi <= sel_mcu ? mcu_q : lock_q;
		5'h11:   mdi <= ram_q;
		5'h14:   mdi <= ma[10] ? 8'h00 : code_q;
		5'h16:   mdi <= ma[10] ? 8'h00 : attr_q;
		default: mdi <= ma[15] ? 8'h00 : rom_q;
	endcase
end

dpram #(15) main_rom
(
	.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr < 17'h7000), .a_dout(),
	.b_addr(ma[14:0]), .b_dout(rom_q)
);

// The memories are cleared before the start, as MAME has them
reg  [10:0] clr = 0;
always @(posedge clk) clr <= reset ? clr + 1'd1 : 11'd0;
wire [10:0] ram_a = reset ? clr : ma[10:0];
wire  [7:0] ram_d = reset ? 8'h00 : mdo;
reg   [9:0] pic_a;
wire  [7:0] pic_code, pic_attr;
dpram #(11) ram      (.clk(clk), .a_addr(ram_a),      .a_din(ram_d), .a_we(reset | (mwr && ma[15:11] == 5'h11)), .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(10) code_ram (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr && ma[15:10] == 6'h28)), .a_dout(code_q), .b_addr(pic_a), .b_dout(pic_code));
dpram #(10) attr_ram (.clk(clk), .a_addr(ram_a[9:0]), .a_din(ram_d), .a_we(reset | (mwr && ma[15:10] == 6'h2C)), .a_dout(attr_q), .b_addr(pic_a), .b_dout(pic_attr));

iomcu iomcu
(
	.clk(clk), .reset(~rst_n), .ce(cen_p), .wr(mwr & sel_mcu), .a0(ma[0]), .din(mdo), .dout(mcu_q),
	.keys1(keys1), .keys2(keys2), .coin(coin), .counter(counter)
);

// ---------------------------------------------------------------- picture controller

// Only the start of the picture memory is used of the HD46505; its other registers are always written with the same values
reg [4:0] cr = 0;
reg [9:0] first = 0;
always @(posedge clk) begin
	if (iow && ma[7:0] == 8'h00) cr <= mdo[4:0];
	if (iow && ma[7:0] == 8'h01) begin
		if (cr == 5'd12) first[9:8] <= mdo[1:0];
		if (cr == 5'd13) first[7:0] <= mdo;
	end
	if (!rst_n) begin cr <= 0; first <= 0; end
end

// ---------------------------------------------------------------- sound

// 40 chooses the register when written and reads it, 41 writes it
wire iow40 = iow && ma[7:1] == 7'h20;
reg  [3:0] ay_a = 0;
always @(posedge clk) if (!rst_n) ay_a <= 0; else if (iow40 & ~ma[0]) ay_a <= mdo[3:0];
wire [7:0] chan_a, chan_b, chan_c, port_a;
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) psg     // levels and 16 envelope steps of the AY-3-8910, 1 kOhm load as in MAME
(
	.rst_n(rst_n), .clk(clk), .clk_en(ce_ay), .addr(ay_a), .cs_n(1'b0), .wr_n(~(iow40 & ma[0])), .din(mdo),
	.sel(1'b1), .dout(ay_q), .sound(), .A(chan_a), .B(chan_b), .C(chan_c), .sample(),
	.IOA_in(port_a), .IOA_out(port_a), .IOA_oe(), .IOB_in(in_dsw), .IOB_out(), .IOB_oe()
);
wire       flip = port_a[7];
wire [9:0] tones = chan_a + chan_b + chan_c;

// The chip's outputs are never negative: a slow high pass takes the middle away, as the capacitor of an amplifier does
reg  signed [27:0] mean = 0;
reg          [7:0] hp = 0;
wire signed [15:0] tone = {1'b0, tones, 5'd0};
wire signed [16:0] diff = tone - $signed(mean[27:12]);
always @(posedge clk) begin
	if (ce_ay) begin
		hp <= hp + 1'd1;
		if (hp == 0) mean <= mean + diff;
	end
	audio <= pause ? 16'sd0 : diff[15:0];
	if (!rst_n) mean <= 0;
end

// ---------------------------------------------------------------- picture

// Read during eight dots, shown in the next eight. The flip switch counts the memory backwards from 3FF minus the start
wire       around = flip ^ turn;
wire [5:0] col = turn ? 6'd33 - h[8:3] : h[8:3];
wire [4:0] row = turn ? 5'd27 - v[7:3] : v[7:3];
wire [9:0] place = first + {row, 5'd0} + {4'd0, row, 1'b0} + {4'd0, col};
always @(posedge clk) pic_a <= flip ? ~place : place;

wire [12:0] gfx_a = {pic_attr[6:5], pic_code, v[2:0] ^ {3{around}}};
wire [16:0] tile_wr = rom_addr - 17'h7000;
wire  [7:0] gfx_q[0:2];
generate
	genvar p;
	for (p = 0; p < 3; p = p + 1) begin : planes
		dpram #(13) tiles
		(
			.clk(clk), .a_addr(tile_wr[12:0]), .a_din(rom_data), .a_we(rom_wr && tile_wr[16:13] == p), .a_dout(),
			.b_addr(gfx_a), .b_dout(gfx_q[p])
		);
	end
endgenerate
function [7:0] mirror(input [7:0] b);
	mirror = {b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7]};
endfunction

// Letters below the cards: tiles 11 to 18 of set 0 in the last column, 111 to 118 (upside down) in the first one
wire [5:0] real_col = around ? 6'd33 - h[8:3] : h[8:3];
wire [3:0] letter = (pic_code >= 8'h11 && pic_code <= 8'h18) ? pic_code[3:0] : 4'd0;
wire       is1 = real_col == 6'd33 && pic_attr == 8'h80 && letter != 0;
wire       is2 = real_col == 6'd0  && pic_attr == 8'hA0 && letter != 0;
reg  [7:0] found1 = 0, found2 = 0;
wire       in_picture = h < 9'd272 && v < 9'd224;

reg [7:0] sh[0:2];
reg [4:0] set;
reg       there, marked;
integer i;
always @(posedge clk) if (ce_pix) begin
	for (i = 0; i < 3; i = i + 1)
		if (h[2:0] == 7) sh[i] <= around ? mirror(gfx_q[i]) : gfx_q[i];
		else             sh[i] <= {sh[i][6:0], 1'b0};
	if (h[2:0] == 7) begin
		set    <= pic_attr[4:0];
		there  <= pic_attr[7];                                    // the other 1024 tiles have no ROM on this board
		marked <= (is1 && letter == mark1) || (is2 && letter == mark2);
		if (in_picture && is1) found1[letter[2:0] - 3'd1] <= 1;
		if (in_picture && is2) found2[letter[2:0] - 3'd1] <= 1;
	end
	if (frame_end) begin cards1 <= found1; cards2 <= found2; found1 <= 0; found2 <= 0; end
end
wire [2:0] dot = {sh[2][7], sh[1][7], sh[0][7]} & {3{there}};

// The table PROM (6K) gives one of 16 colours to each dot of the 32 sets, the PROM 7L their red, green and blue
reg [3:0] tab[0:255];
reg [7:0] pal[0:15];
reg [3:0] entry;
reg [7:0] colour;
reg       m1, m2;
wire [16:0] prom_wr = rom_addr - 17'hD020;
always @(posedge clk) begin
	if (rom_wr && rom_addr[16:4] == 13'hD00) pal[rom_addr[3:0]] <= rom_data;
	if (rom_wr && prom_wr[16:8] == 0) tab[prom_wr[7:0]] <= rom_data[3:0];
end
// Resistors 1 k, 470 and 220 Ohm as in MAME, a guess there too
function [7:0] level(input [2:0] b);
	level = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
`ifdef VERILATOR
always @(*) begin entry = tab[{set, dot}]; colour = pal[entry]; m1 = marked; m2 = m1; end   // a dot has two clocks only there
`else
always @(posedge clk) begin
	entry  <= tab[{set, dot}];
	colour <= pal[entry];
	{m2, m1} <= {m1, marked};
end
`endif
always @(posedge clk) rgb <= {level(colour[2:0]), level(colour[5:3]), level({colour[7:6], 1'b0})} ^ {24{m2}};

endmodule
