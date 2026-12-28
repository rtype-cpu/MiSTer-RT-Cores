//============================================================================
//  Super Tank (Video Games GmbH, 1981)
//
//  TMS9980A, AY-3-8910, 256x256 bitmap in three planes, 8 colours.
//
//  clk is twice the 20.79 MHz crystal of the board.
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//============================================================================

module supertank #(
	parameter FAST = 0,      // tests only: 1 = simulation with half the clocks
	parameter MAME_INT = 0   // tests only: 1 = interrupt entry as long as in MAME
)
(
	input             clk,          // 41.58 MHz
	input             reset,
	input             pause_req,

	input       [7:0] joys,         // active low, as on the board
	input       [7:0] inputs_raw,       // active low, as on the board
	input       [7:0] dsw,          // 0 = switch on

	input       [1:0] vmode,        // 0: 55 Hz  1: 50 Hz  2: 60 Hz
	input             irq_vbl,      // 0: always 50 game ticks a second  1: one per picture
	input             flip,
	input signed [3:0] hpos,
	input signed [3:0] vpos,

	output            ce_pix,
	output reg  [2:0] rgb,
	output reg        hsync, vsync, hblank, vblank,
	output     [15:0] snd,

	input             dl_wr,
	input      [15:0] dl_addr,
	input       [7:0] dl_data,

	output     [13:0] dbg_addr,
	output            dbg_fetch,
	output     [15:0] dbg_pc, dbg_wp, dbg_st, dbg_ir,
	output            dbg_irq,
	output            dbg_ay_a, dbg_ay_d,
	output      [7:0] dbg_dout
);

// ---------------------------------------------------------------- clocks
wire [7:0] inputs;
coinwrap cw(.clk(clk),.in(inputs_raw),.out(inputs));
reg [3:0] div = 0;
always @(posedge clk) div <= div + (FAST ? 4'd2 : 4'd1);
assign ce_pix = (div[2:0] == 0);
reg  [8:0] h = 0, v = 0;     // picture position
wire [8:0] vtotal = (vmode == 1) ? 9'd315 : (vmode == 2) ? 9'd262 : 9'd286;

// A pause starts between two CPU clocks and ends at the same point of the
// picture, so that the game goes on exactly as it would have without it.
reg pause = 0; reg [8:0] pause_h, pause_v;
always @(posedge clk) if (div == (FAST ? 4'd14 : 4'd15)) begin
	if (!pause) begin
		if (pause_req) begin pause <= 1; pause_h <= h; pause_v <= v; end
	end
	else if (!pause_req && ((h == pause_h && v == pause_v) || pause_v >= vtotal)) pause <= 0;
end
wire   ce_cpu = (div[3:1] == 0) & (div[0] | (FAST != 0)) & ~pause;

// 2 MHz for the sound chip: 100 / 2079
localparam [11:0] AYINC = FAST ? 12'd200 : 12'd100;
reg [11:0] ayacc = 0; reg ce_ay = 0;
always @(posedge clk) begin
	ce_ay <= 0;
	if (!pause) begin
		if (ayacc >= 12'd2079 - AYINC) begin ayacc <= ayacc + AYINC - 12'd2079; ce_ay <= 1; end
		else ayacc <= ayacc + AYINC;
	end
end

// ---------------------------------------------------------------- download
// 0000 2D, 0800 3D, 1800 4D, 2800 8D, 3800 9D, 4800 colour PROM.
// The two halves of the 4 KB EPROMs are swapped, and the data lines are
// connected in reverse because TI counts bit 0 as the most significant.
wire [14:0] dl_o   = dl_addr[14:0] - 15'h0800;
wire [14:0] dl_rom = (dl_addr < 16'h0800) ? dl_addr[14:0] : ({dl_o[14:12], ~dl_o[11], dl_o[10:0]} + 15'h0800);
wire  [7:0] dl_rev = {dl_data[0],dl_data[1],dl_data[2],dl_data[3],dl_data[4],dl_data[5],dl_data[6],dl_data[7]};
reg   [2:0] pal[0:7];
always @(posedge clk)
	if (dl_wr && dl_addr[15:3] == 13'h0900) pal[dl_addr[2:0]] <= {dl_data[2], dl_data[5], dl_data[6]};

// ---------------------------------------------------------------- CPU
wire [13:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        cpu_we;
wire [10:0] cru_a; wire cru_o, cru_we;
reg         irq;
reg         wd_reset;
wire        rst = reset | wd_reset;

tms9980 #(.MAME_INT(MAME_INT)) cpu
(
	.clk(clk), .ce(ce_cpu), .reset(rst),
	.addr(a), .din(cpu_di), .dout(cpu_do), .we(cpu_we), .rd(),
	.cru_addr(cru_a), .cru_out(cru_o), .cru_we(cru_we), .cru_in(1'b0),
	.irq(irq), .irq_level(3'd4), .iaq(),
	.dbg_pc(dbg_pc), .dbg_wp(dbg_wp), .dbg_st(dbg_st), .dbg_ir(dbg_ir), .dbg_fetch(dbg_fetch)
);

// 74LS259 at CRU bits 400-407
reg [7:0] q;
always @(posedge clk)
	if (rst) q <= 0;
	else if (cru_we && cru_a[10:3] == 8'h80) q[cru_a[2:0]] <= cru_o;

wire [1:0] plane = q[1:0];
wire [1:0] bank  = {q[4], q[2]};

wire cs_fix = (a < 14'h0800);
wire cs_ram = (a[13:10] == 4'b0110);
wire cs_io  = (a[13:2]  == 12'h7BF);
wire cs_vid = a[13];
wire [13:0] a_bank = a - 14'h0800;
wire [14:0] rom_a  = cs_fix ? {1'b0,a} : {1'b0,bank,a_bank[11:0]} + 15'h0800;

wire [7:0] rom_q, ram_q, v0_q, v1_q, v2_q;
dpram #(15) rom (.clk(clk), .a_addr(reset ? dl_rom : rom_a), .a_din(dl_rev), .a_we(dl_wr & (dl_addr < 16'h4800)), .a_q(rom_q), .b_addr(15'd0), .b_q());
dpram #(10) ram (.clk(clk), .a_addr(a[9:0]), .a_din(cpu_do), .a_we(cpu_we & cs_ram), .a_q(ram_q), .b_addr(10'd0), .b_q());

always @(posedge clk)
	casez ({cs_vid, cs_io, cs_ram})
		3'b1??: case (plane) 0: cpu_di <= v0_q; 1: cpu_di <= v1_q; 2: cpu_di <= v2_q; 3: cpu_di <= 8'h00; endcase
		3'b01?: case (a[1:0]) 0: cpu_di <= joys; 1: cpu_di <= inputs; 2: cpu_di <= dsw; 3: cpu_di <= 8'hFF; endcase
		3'b001: cpu_di <= ram_q;
		default: cpu_di <= (a < 14'h1800) ? rom_q : 8'h00;
	endcase

// ---------------------------------------------------------------- sound
wire ay_a = cpu_we & cs_io & (a[1:0] == 2);
wire ay_d = cpu_we & cs_io & (a[1:0] == 3);
ay8910 psg (.clk(clk), .ce(ce_ay), .reset(rst), .wr_addr(ay_a), .wr_data(ay_d), .din(cpu_do), .snd(snd));

// ---------------------------------------------------------------- video
reg  [3:0] hp = 0, vp = 0;   // taken over between two pictures, so that no sync pulse is cut
wire [8:0] vs_beg = ((vmode == 1) ? 9'd280 : (vmode == 2) ? 9'd258 : 9'd268) - ((vmode == 2) ? 9'd0 : {{5{vp[3]}}, vp});
wire [8:0] hs_beg = 9'd276 - {{4{hp[3]}}, hp, 1'b0};

wire [7:0] vx = h[7:0] ^ {8{flip}};
wire [7:0] vy = v[7:0] ^ {8{flip}};
wire [12:0] va = {vy, vx[7:3]};
wire [7:0] d0, d1, d2;
wire vclr = (plane == 3);
wire [7:0] vdin = vclr ? 8'h00 : cpu_do;
wire vwe = cpu_we & cs_vid;
dpram #(13) vram0 (.clk(clk), .a_addr(a[12:0]), .a_din(vdin), .a_we(vwe & (vclr | plane == 0)), .a_q(v0_q), .b_addr(va), .b_q(d0));
dpram #(13) vram1 (.clk(clk), .a_addr(a[12:0]), .a_din(vdin), .a_we(vwe & (vclr | plane == 1)), .a_q(v1_q), .b_addr(va), .b_q(d1));
dpram #(13) vram2 (.clk(clk), .a_addr(a[12:0]), .a_din(vdin), .a_we(vwe & (vclr | plane == 2)), .a_q(v2_q), .b_addr(va), .b_q(d2));

wire [2:0] b   = ~vx[2:0];
wire [2:0] pix = {d0[b], d1[b], d2[b]};

always @(posedge clk) if (ce_pix) begin
	h <= h + 1'd1;
	if (h == 9'd329) begin
		h <= 0;
		v <= (v >= vtotal - 1'd1) ? 9'd0 : v + 1'd1;
		if (v >= vtotal - 1'd1) begin hp <= hpos; vp <= vpos; end
	end
	// everything one pixel late, together
	rgb    <= (h < 256 && v < 256) ? pal[pix] : 3'd0;
	hblank <= (h >= 256);
	vblank <= (v >= 256);
	hsync  <= (h >= hs_beg) && (h < hs_beg + 9'd24);
	if (h == hs_beg) vsync <= (v >= vs_beg) && (v < vs_beg + 9'd3);
end

// ---------------------------------------------------------------- interrupt
// The game runs from this. The original picture is 50 Hz, so for the faster
// pictures a separate counter keeps the original game speed.
wire vbl_start = ce_pix && (h == 0) && (v == 9'd256);
reg [19:0] tcnt = 0;
localparam [19:0] TICKS = FAST ? 20'd415799 : 20'd831599;
wire tick50 = (tcnt == TICKS);
always @(posedge clk)
	if (vmode == 1 && vbl_start) tcnt <= 0;
	else if (!pause) tcnt <= tick50 ? 20'd0 : tcnt + 1'd1;
wire irq_set = (irq_vbl || vmode == 1) ? (vbl_start & ~pause) : (tick50 & ~pause);

always @(posedge clk)
	if (rst || !q[7]) irq <= 0;
	else if (irq_set) irq <= 1;

// ---------------------------------------------------------------- watchdog
// Runs while output 6 is low; the interrupt routine sets it every time.
reg [26:0] wd; reg [7:0] wdr;
always @(posedge clk) begin
	wd_reset <= (wdr != 0);
	if (wdr != 0) wdr <= wdr - 1'd1;
	if (reset) begin wd <= 0; wdr <= 0; end
	else if (q[6] || wd_reset) wd <= 0;
	else if (!pause) begin
		wd <= wd + 1'd1;
		if (wd == 27'd124740000) wdr <= 8'hFF;
	end
end

assign dbg_addr = a;
assign dbg_irq  = irq_set;
assign dbg_ay_a = ay_a;
assign dbg_ay_d = ay_d;
assign dbg_dout = cpu_do;

endmodule
