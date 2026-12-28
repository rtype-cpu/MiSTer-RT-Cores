//============================================================================
//  Omori Electric (OEC) Car Jamboree board, 1983
//
//  Z80 at 3.072 MHz for the game, Z80 at 1.536 MHz with two AY-3-8910 at
//  1.536 MHz for the sound, characters and sprites (video.sv).
//
//  clk is 24.576 MHz (4/3 of the board's 18.432 MHz crystal): 4 times the dot
//  clock, 8 times the clock of the main processor, 16 times the sound's.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,
`ifdef VERILATOR
	input             cpu_clk,      // only the clocks in which a processor moves, to be faster
	input             scpu_clk,
	input             di_clk,       // only the second clock after a processor has moved
	input             vid_clk,      // stands still while no picture is wanted
	output      [3:0] count_o,
	input             replay,       // take the interrupt from nmi_in, at MAME's times
	input             nmi_in,
`endif
	input             reset,
	input             pause,

	// 0000 program (32 KB)  8000 sound program (4 KB)  9000 pictures and colours, see video.sv
	input             rom_wr,
	input      [15:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] dsw,
	input       [7:0] in1,
	input       [7:0] in2,

	input             osd_flip,
	input       [3:0] h_adj,
	input       [3:0] v_adj,

	output            ce_pix,
	output     [23:0] rgb,
	output reg        hblank,
	output reg        vblank,
	output reg        hsync,
	output reg        vsync,

	output     [15:0] audio         // signed
);

// ---------------------------------------------------------------- clocks

reg [3:0] count = 0;
always @(posedge clk) count <= count + 1'd1;
assign ce_pix = &count[1:0];
`ifdef VERILATOR
assign count_o = count;
`else
wire cpu_clk = clk;
wire scpu_clk = clk;
wire di_clk = clk;
wire vid_clk = clk;
`endif

wire [8:0] h, v;
wire       hb, vb, hs, vs;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs)
);

// A pause starts and ends at one place of the picture, just before the vertical
// blanking, so that the game goes on as if there had been none.
reg  run = 1;
always @(posedge clk) if (&count && v == 9'd239 && h[8:2] == 7'd90) run <= ~pause;
wire scen_p = (count == 4'd15) & run;
`ifdef VERILATOR
// the same, but changing only with cpu_clk
reg [1:0] move = 0;
always @(posedge cpu_clk) move <= &count[1:0] ? count[3:2] + 1'd1 : count[3:2];
wire cen_p  = move[0] & run, cen_n = ~move[0] & run;
wire scen_pc = &move & run,  scen_nc = (move == 2'd1) & run;
`else
wire cen_p  = (count[2:0] == 3'd7) & run;
wire cen_n  = (count[2:0] == 3'd3) & run;
wire scen_pc = scen_p;
wire scen_nc = (count == 4'd7) & run;
`endif

reg [5:0] rst_cnt = 0;
reg       rst_n = 0;
always @(posedge clk) begin
	if (reset) rst_cnt <= 0;
	else if (&count && !(&rst_cnt)) rst_cnt <= rst_cnt + 1'd1;
	rst_n <= &rst_cnt;
end

// ---------------------------------------------------------------- main processor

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

// one clock per write
wire wr_level = ~mreq_n & ~wr_n;
reg  wr_old = 0;
always @(posedge clk) wr_old <= wr_level;
wire wr = wr_level & ~wr_old;

//   8000-87FF work RAM
//   8800 read: watchdog (not built)   8803 bit 0 vblank interrupt on
//   8805, 8806 bit 0 background colour, inverted    8807 bit 0 flip
//   9000-93FF characters   9400-97FF their attributes   9800-98FF sprites
//   A000 coins, player 1   A800 starts, player 2   B800 switches / sound command
wire sel_ram  = a[15:11] == 5'b10000;
wire sel_reg  = a[15:3]  == 13'h1100;
wire sel_char = a[15:10] == 6'b100100;
wire sel_attr = a[15:10] == 6'b100101;
wire sel_obj  = a[15:8]  == 8'h98;
wire sel_in1  = a == 16'hA000;
wire sel_in2  = a == 16'hA800;
wire sel_snd  = a == 16'hB800;

`ifdef VERILATOR
wire vbl_start = replay ? nmi_in : ce_pix && h == 9'd383 && v == 9'd239;
`else
wire vbl_start = ce_pix && h == 9'd383 && v == 9'd239;
`endif

// MAME takes all of 8805 as the background colour and does not know 8806. The
// program writes the inverted number to 8805 and the same shifted down by one
// to 8806, so each address holds one bit, as in the 74LS259 latch of Popper.
reg       nmi_on = 0;
reg       flip   = 0;
reg [1:0] bg_n   = 0;
reg [7:0] command = 0;
always @(posedge clk) begin
	if (vbl_start && nmi_on && run) nmi <= 1;
	if (wr && sel_reg) case (a[2:0])
		3'd3: begin nmi_on <= cpu_do[0]; nmi <= 0; end
		3'd5: bg_n[0] <= cpu_do[0];
		3'd6: bg_n[1] <= cpu_do[0];
		3'd7: flip <= cpu_do[0];
		default: ;
	endcase
	if (wr && sel_snd) command <= cpu_do;
	if (!rst_n) begin nmi_on <= 0; nmi <= 0; flip <= 0; bg_n <= 0; command <= 0; end
end

// ---------------------------------------------------------------- memories

wire [7:0] rom_q, ram_q, char_q, attr_q, obj_q;
wire [9:0] vid_vram_a;
wire [7:0] vid_char_q, vid_attr_q, vid_obj_q;
wire [6:0] vid_obj_a;

dpram #(15) rom
(
	.clk(clk),
	.a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & ~rom_addr[15]), .a_dout(),
	.b_addr(a[14:0]), .b_dout(rom_q)
);
dpram #(11) ram    (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(wr & sel_ram),  .a_dout(ram_q),  .b_addr(11'd0), .b_dout());
dpram #(10) vram   (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(wr & sel_char), .a_dout(char_q), .b_addr(vid_vram_a), .b_dout(vid_char_q));
dpram #(10) attr   (.clk(clk), .a_addr(a[9:0]),  .a_din(cpu_do), .a_we(wr & sel_attr), .a_dout(attr_q), .b_addr(vid_vram_a), .b_dout(vid_attr_q));
// The program keeps two equal sprite lists here, the first one is shown.
dpram #(8)  sprram (.clk(clk), .a_addr(a[7:0]),  .a_din(cpu_do), .a_we(wr & sel_obj),  .a_dout(obj_q),  .b_addr({1'b0, vid_obj_a}), .b_dout(vid_obj_q));

always @(posedge di_clk) begin
	if      (!a[15])   cpu_di <= rom_q;
	else if (sel_ram)  cpu_di <= ram_q;
	else if (sel_char) cpu_di <= char_q;
	else if (sel_attr) cpu_di <= attr_q;
	else if (sel_obj)  cpu_di <= obj_q;
	else if (sel_in1)  cpu_di <= in1;
	else if (sel_in2)  cpu_di <= in2;
	else if (sel_snd)  cpu_di <= dsw;
	else               cpu_di <= 8'h00;
end

// ---------------------------------------------------------------- picture

video video
(
	.clk(vid_clk), .ce_pix(ce_pix), .osd_flip(osd_flip), .h(h), .v(v),
	.flip(flip), .bg_pen(~bg_n),
	.rom_wr(rom_wr & rom_addr[15] & (rom_addr[14:12] != 3'd0)), .rom_addr(rom_addr[14:0] - 15'h1000), .rom_data(rom_data),
	.vram_a(vid_vram_a), .vram_q(vid_char_q), .attr_q(vid_attr_q),
	.obj_a(vid_obj_a), .obj_q(vid_obj_q),
	.rgb(rgb)
);

always @(posedge clk) if (ce_pix) begin
	hblank <= hb;
	vblank <= vb;
	hsync  <= hs;
	vsync  <= vs;
end

// ---------------------------------------------------------------- sound

//   0000-0FFF program (again at 1000)   2000-27FF work RAM
//   in 00 command   out 20/21 AY 1 address / data   in 24 AY 1   30/31/34 AY 2
wire [15:0] sa;
wire  [7:0] scpu_do, srom_q, sram_q, ay1_q, ay2_q;
reg   [7:0] scpu_di;
wire        smreq_n, siorq_n, srd_n, swr_n, sm1_n;

T80pa scpu
(
	.RESET_n(rst_n), .CLK(scpu_clk), .CEN_p(scen_pc), .CEN_n(scen_nc),
	.WAIT_n(1'b1), .INT_n(1'b1), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(sm1_n), .MREQ_n(smreq_n), .IORQ_n(siorq_n), .RD_n(srd_n), .WR_n(swr_n),
	.RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(sa), .DI(scpu_di), .DO(scpu_do),
	.REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o()
);

wire sram_we = ~smreq_n & ~swr_n & (sa[15:11] == 5'b00100);
wire sio_wr  = ~siorq_n & sm1_n & ~swr_n;
wire sio_rd  = ~siorq_n & sm1_n & ~srd_n;

dpram #(12) srom
(
	.clk(clk),
	.a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[15:12] == 4'd8)), .a_dout(),
	.b_addr(sa[11:0]), .b_dout(srom_q)
);
dpram #(11) sram (.clk(clk), .a_addr(sa[10:0]), .a_din(scpu_do), .a_we(sram_we), .a_dout(sram_q), .b_addr(11'd0), .b_dout());

always @(posedge di_clk) begin
	if (sio_rd) case (sa[7:0])
		8'h00:   scpu_di <= command;
		8'h24:   scpu_di <= ay1_q;
		8'h34:   scpu_di <= ay2_q;
		default: scpu_di <= 8'h00;
	endcase
	else if (sa[15:13] == 3'd0)     scpu_di <= srom_q;
	else if (sa[15:11] == 5'b00100) scpu_di <= sram_q;
	else                            scpu_di <= 8'h00;
end

reg sio_old = 0;
always @(posedge clk) sio_old <= sio_wr;
wire       ay1_wr = sio_wr & ~sio_old & (sa[7:1] == 7'h10);
wire       ay2_wr = sio_wr & ~sio_old & (sa[7:1] == 7'h18);
wire       ay1_rd = sio_rd & (sa[7:0] == 8'h24);
wire       ay2_rd = sio_rd & (sa[7:0] == 8'h34);
wire [9:0] ay1_sound, ay2_sound;

// COMP 5: volume and envelope steps of the AY-3-8910. It plays a period of 0 like 1,
// and a write to register 13 restarts the period of the envelope.
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay1
(
	.rst_n(rst_n), .clk(clk), .clk_en(scen_p),
	.bdir(ay1_wr), .bc1(ay1_rd | (ay1_wr & ~sa[0])), .din(scpu_do),
	.sel(1'b1), .dout(ay1_q), .sound(ay1_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay2
(
	.rst_n(rst_n), .clk(clk), .clk_en(scen_p),
	.bdir(ay2_wr), .bc1(ay2_rd | (ay2_wr & ~sa[0])), .din(scpu_do),
	.sel(1'b1), .dout(ay2_q), .sound(ay2_sound), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);

// The amplifier is coupled through capacitors, so the level is centred slowly (7.5 Hz).
wire signed [16:0] raw = $signed({2'b00, {1'b0, ay1_sound} + {1'b0, ay2_sound}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac  = raw - $signed(level[31:15]);
always @(posedge clk) if (scen_p) level <= level + ac;
assign audio = ~run ? 16'd0 : (ac > 17'sd32767) ? 16'h7FFF : (ac < -17'sd32768) ? 16'h8000 : ac[15:0];

endmodule
