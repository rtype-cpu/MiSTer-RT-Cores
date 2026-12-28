//============================================================================
//  Omori Electric (OEC) Space Guerrilla boards, 1979
//
//  Z80 at 2.5 MHz, a bitmap of 256 x 256 dots with one colour number for every
//  8 dots, and a shifter with an ALU between the processor and the bitmap.
//
//  clk is 40 MHz, twice the board's crystal: 8 times the dot clock, 16 times
//  the clock of the processor.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board #(parameter [2:0] STEP = 3'd1)     // 4: a simulation with a quarter of the clocks
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // only the clocks in which the processor moves, to be faster
	input             snd_clk,      // stands still when no sound is wanted
	input             replay,       // take the interrupt from nmi_in, at MAME's times
	input             nmi_in,
`endif
	input             reset,
	input             pause,        // added

	// 0000 program, 8 KB   2000 program at 3000, 4 KB   3000 the two mask PROMs, 64 bytes
	input             rom_wr,
	input      [13:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in9800,       // switches
	input       [7:0] in9801,       // coin, player 1 fire
	input       [7:0] in9802,       // player 2 fire, start buttons
	input       [7:0] in9805,       // player 1 left, right
	input       [7:0] in9806,       // player 2

	input             upright,      // added: do not turn the picture for player 2
	input             osd_flip,     // added: turn the picture
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

`ifndef VERILATOR
wire cpu_clk = clk;
wire snd_clk = clk;
`endif
reg [2:0] div = 0;
always @(posedge clk) div <= div + STEP;
assign ce_pix = (div == 3'd0 - STEP);

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

`ifdef VERILATOR
wire picture_end = replay ? nmi_in : ce_pix && h == 9'd319 && v == 9'd255;
`else
wire picture_end = ce_pix && h == 9'd319 && v == 9'd255;
`endif

// The processor has half the dot clock. The picture goes on in a pause. The
// processor and the sound stop and go on at the end of a picture only, for whole
// pictures, so the interrupts stay as many of its clocks apart as without a pause.
reg  held = 0;
wire hold = picture_end ? pause : held;
always @(posedge clk) held <= hold & rst_n;
reg half = 0;
always @(posedge clk) if (ce_pix) half <= ~half;
reg  run = 0;
always @(posedge clk) if (ce_pix && half) run <= ~hold;
wire cen_p = ce_pix &  half & run;
wire cen_n = ce_pix & ~half & run;

reg rst_n = 0;
always @(posedge clk) rst_n <= ~reset;

// ---------------------------------------------------------------- processor

wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        mreq_n, rd_n, wr_n;
reg         nmi = 0;

T80pa cpu
(
	.RESET_n(rst_n), .CLK(cpu_clk), .CEN_p(cen_p), .CEN_n(cen_n),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(~nmi), .BUSRQ_n(1'b1),
	.M1_n(), .MREQ_n(mreq_n), .IORQ_n(), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

// One interrupt per picture, at its end, that nothing can switch off. A pause
// begins before it and ends with it.
reg [3:0] nmi_cnt = 0;
always @(posedge clk) begin
	if (picture_end & ~hold) begin nmi <= 1; nmi_cnt <= 4'd15; end
	else if (cen_p) begin
		if (nmi_cnt != 0) nmi_cnt <= nmi_cnt - 1'd1;
		else nmi <= 0;
	end
	if (!rst_n) begin nmi <= 0; nmi_cnt <= 0; end
end

// one clock per write and per read
wire wr_level = ~mreq_n & ~wr_n;
wire rd_level = ~mreq_n & ~rd_n;
reg  wr_old = 0, rd_old = 0;
always @(posedge clk) begin wr_old <= wr_level; rd_old <= rd_level; end
wire wr = wr_level & ~wr_old;
wire rd = rd_level & ~rd_old;

//   0000-1FFF, 3000-3FFF program     7000-77FF work RAM
//   9400-9407 write: registers       9800-9806 read: switches and controls
//   A000-BFFF write: colour numbers. The addresses with A5-A7 = 0 belong to dots
//             outside of the picture and are registers instead:
//             A000-A31F palette, A400 colour for drawing
//   C000-DFFF bitmap, written through the shifter
wire sel_rom  = (a[15:13] == 3'b000) || (a[15:12] == 4'h3);
wire sel_ram  = a[15:11] == 5'b01110;
wire sel_reg  = a[15:3]  == 13'h1280;
wire sel_in   = a[15:3]  == 13'h1300;
wire sel_col  = a[15:13] == 3'b101;
wire sel_edge = sel_col && a[7:5] == 3'd0;
wire sel_pal  = sel_edge && a[12:10] == 3'd0;
wire sel_clat = sel_edge && a[12:10] == 3'd1;
wire sel_bmp  = a[15:13] == 3'b110;

// ---------------------------------------------------------------- registers

reg [2:0] shift = 0;
reg [7:0] gfxctrl = 0;      // 0-3 function of the ALU, 6 palette can be loaded
reg [7:0] outputs = 0;      // 0-1 start lamps, 2 high score signal, 3 turn the picture, 7 unknown
reg [7:0] sound1 = 0, sound2 = 0, sound3 = 0;
reg [4:0] clatch = 0;
reg [7:0] platch = 0;
always @(posedge clk) begin
	if (wr && sel_reg) case (a[2:0])
		3'd0: shift   <= cpu_do[7:5];
		3'd1: gfxctrl <= cpu_do;
		3'd2: outputs <= cpu_do;
		3'd5: sound1  <= cpu_do;
		3'd6: sound2  <= cpu_do;
		3'd7: sound3  <= cpu_do;
		default: ;
	endcase
	if (wr && sel_clat) clatch <= cpu_do[4:0];
	if (wr && sel_pal)  platch <= cpu_do;
	if (!rst_n) begin
		shift <= 0; gfxctrl <= 0; outputs <= 0; sound1 <= 0; sound2 <= 0; sound3 <= 0; clatch <= 0; platch <= 0;
	end
end

// The palette is an 82S09, 64 x 9 bits. A read stores the latch, with A8 as
// the ninth bit, in the cell of A0-A4 and A9.
reg [8:0] palette[0:63];
`ifdef VERILATOR
initial for (int i = 0; i < 64; i++) palette[i] = 0;
`endif
always @(posedge clk) if (rd && sel_pal && gfxctrl[6]) palette[{a[9], a[4:0]}] <= {platch, a[8]};

// ---------------------------------------------------------------- shifter and ALU

// The masks for the left and the right byte come from two equal PROMs. A4 of
// them is taken to be low, the upper half holds only FF.
reg [7:0] mask_l[0:15], mask_r[0:15];
always @(posedge clk) if (rom_wr && rom_addr[13:6] == 8'hC0 && !rom_addr[4]) begin
	if (!rom_addr[5]) mask_l[rom_addr[3:0]] <= rom_data;
	else              mask_r[rom_addr[3:0]] <= rom_data;
end

// Logic functions of the 74181 (M high). The bitmap gets the inverted result.
function [15:0] f181(input [3:0] s, input [15:0] x, y);
	f181 = ~(~(x | (y & {16{s[0]}}) | (~y & {16{s[1]}})) ^ ~((x & ~y & {16{s[2]}}) | (x & y & {16{s[3]}})));
endfunction

reg   [2:0] step = 0;
reg  [12:0] o;
reg   [7:0] data, old_l;
reg  [15:0] mix;
wire [12:0] o2    = o + 13'h100;
wire [15:0] sdata = {data, 8'd0} >> shift;
wire [15:0] mask  = {mask_l[{1'b0, shift}], mask_r[{1'b1, shift}]};
wire  [7:0] bmp_q, bmp_vq;
wire [15:0] old   = {old_l, bmp_q};
wire        draws = gfxctrl[3:1] == 3'd0;      // functions 0 and 1 also set the colour

reg [12:0] mem_a;
always @(*) case (step)
	3'd0:       mem_a = a[12:0];
	3'd1, 3'd4: mem_a = o;
	default:    mem_a = o2;
endcase

always @(posedge clk) begin
	case (step)
		3'd0: if (wr && sel_bmp) begin o <= a[12:0]; data <= cpu_do; step <= 3'd1; end
		3'd1: step <= 3'd2;
		3'd2: begin old_l <= bmp_q; step <= 3'd3; end
		3'd3: begin mix <= (old & ~mask) | (~f181(gfxctrl[3:0], sdata, old) & mask); step <= 3'd4; end
		3'd4: step <= 3'd5;
		default: step <= 3'd0;
	endcase
	if (!rst_n) step <= 3'd0;
end

wire       bmp_we = step == 3'd4 || step == 3'd5;
wire       right  = step[0];
wire       col_we = (bmp_we && draws && (right ? |sdata[7:0] : |sdata[15:8])) || (step == 3'd0 && wr && sel_col && !sel_edge);

// ---------------------------------------------------------------- memories

wire [7:0] rom_q, ram_q;
wire [4:0] col_vq;
reg [12:0] vid_a;

dpram #(14) rom
(
	.clk(clk),
	.a_addr(rom_addr), .a_din(rom_data), .a_we(rom_wr), .a_dout(),
	.b_addr({a[13] , a[13] ? 1'b0 : a[12], a[11:0]}), .b_dout(rom_q)
);
dpram #(11) ram    (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(wr & sel_ram), .a_dout(ram_q), .b_addr(11'd0), .b_dout());
dpram #(13) bitmap (.clk(clk), .a_addr(mem_a), .a_din(right ? mix[7:0] : mix[15:8]), .a_we(bmp_we), .a_dout(bmp_q), .b_addr(vid_a), .b_dout(bmp_vq));
dpram #(13, 5) colours (.clk(clk), .a_addr(mem_a), .a_din(step == 3'd0 ? cpu_do[4:0] : clatch), .a_we(col_we), .a_dout(), .b_addr(vid_a), .b_dout(col_vq));

always @(posedge clk) begin
	if      (sel_rom) cpu_di <= rom_q;
	else if (sel_ram) cpu_di <= ram_q;
	else if (sel_bmp) cpu_di <= bmp_q;
	else if (sel_in) case (a[2:0])
		3'd0:    cpu_di <= in9800;
		3'd1:    cpu_di <= in9801;
		3'd2:    cpu_di <= in9802;
		3'd5:    cpu_di <= in9805;
		3'd6:    cpu_di <= in9806;
		default: cpu_di <= 8'h00;
	endcase
	else cpu_di <= 8'h00;
end

// ---------------------------------------------------------------- picture

// The program turns the picture for player 2, there is no switch for it.
wire flip = (outputs[3] & ~upright) ^ osd_flip;

// The byte for the next 8 dots is read before they begin.
wire       last_cell = h[8:3] == 6'd39;
wire [4:0] next_x = last_cell ? 5'd0 : h[7:3] + 1'd1;
wire [7:0] next_y = last_cell ? v[7:0] + 1'd1 : v[7:0];
always @(*) vid_a = flip ? {~next_x, ~next_y + 8'd32} : {next_x, next_y};

reg [7:0] dots;
reg [4:0] colour;
always @(posedge clk) if (ce_pix && h[2:0] == 3'd7) begin
	dots   <= bmp_vq;
	colour <= col_vq;
end
wire       dot = dots[flip ? h[2:0] : ~h[2:0]];
wire [8:0] pen = palette[{dot, colour}];

function [7:0] level(input [2:0] n); level = {n, n, n[2:1]}; endfunction

always @(posedge clk) if (ce_pix) begin
	rgb    <= (hb | vb) ? 24'd0 : {level(pen[2:0]), level(pen[8:6]), level(pen[5:3])};
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

sound #(STEP) sound
(
	.clk(snd_clk), .reset(~rst_n), .pause(held),
	.sound1(sound1), .sound2(sound2), .sound3(sound3),
	.audio(audio)
);

endmodule
