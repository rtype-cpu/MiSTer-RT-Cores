//============================================================================
//  Pinbo (Jaleco 1984) and Lasso (SNK 1982)
//
//  6502, one fixed layer of 8 x 8 tiles, 16 x 16 sprites, colour PROMs.
//  Pinbo: three planes, sound by a Z80 and two AY-3-8910.
//  Lasso: two planes, sound by a 6502 and two SN76489, and a third 6502 that
//  draws the rope into a bitmap of 256 x 256 dots.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,            // 48 MHz
	input             reset,
	input             pause,          // takes effect with the next vertical blanking
	input             lasso,          // the game is Lasso
	input             hold,           // for tests: the beam stands still, which makes a longer picture

	// 00000 main program, 08000 sound program, 0c000 program of the rope,
	// 10000 14000 18000 planes of the pictures, 1c000 colour PROMs
	input             rom_wr,
	input      [16:0] rom_addr,
	input       [7:0] rom_data,

	input       [5:0] p1, p2,         // right, left, up, down, button, button: active high, bit 0 first
	input       [1:0] coin,           // coin 1, coin 2: active high
	input       [1:0] start,          // start 1, start 2: active high
	input       [7:0] dsw1,           // as the program reads them at 1806
	input       [3:0] dsw2,           // and 1807
	input             flip,           // the whole picture, added
	input       [3:0] h_adj, v_adj,

	output            ce_pix,
	output reg [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg        paused = 0,
	output reg signed [15:0] audio
);

////////////////////   CLOCK ENABLES   ////////////////////

// A pause begins and ends with a vertical blanking: the game goes on as if nothing had been
wire vbl_tick;
always @(posedge clk) if (reset) paused <= 0; else if (vbl_tick) paused <= pause;
wire run = ~paused | reset;

// 6502: 18 MHz / 24, or 11.289 MHz / 16 (48 MHz / 68)
reg  [6:0] cpu_div = 0;
wire       cpu_tick = cpu_div == (lasso ? 7'd67 : 7'd63);
always @(posedge clk) if (run) cpu_div <= cpu_tick ? 7'd0 : cpu_div + 1'd1;
wire       ce_cpu = cpu_tick & run;

// Z80: 18 MHz / 6, AY: 18 MHz / 12
reg  [4:0] z80_div = 0;
always @(posedge clk) if (run) z80_div <= z80_div + 1'd1;
wire       cen_p  = run & z80_div[3:0] == 0;
wire       cen_n  = run & z80_div[3:0] == 8;
wire       ce_ay  = run & z80_div == 4;

// SN76489: 11.289 MHz / 4 (48 MHz / 17)
reg  [4:0] sn_div = 0;
reg  [3:0] sn_div16 = 0;
wire       ce_sn = run & sn_div == 5'd16;
wire       ce_sn16 = ce_sn & sn_div16 == 4'd15;
always @(posedge clk) if (run) begin
	sn_div <= sn_div == 5'd16 ? 5'd0 : sn_div + 1'd1;
	if (ce_sn) sn_div16 <= sn_div16 + 1'd1;
end

////////////////////   MAIN PROCESSOR   ////////////////////

wire [15:0] a;
wire  [7:0] dout;
wire        we;
reg   [7:0] din;
reg         irq = 0;
cpu6502 maincpu (.clk(clk), .ce(ce_cpu), .reset(reset), .irq_n(~irq), .nmi_n(coin == 0), .addr(a), .din(din), .dout(dout), .we(we), .sync());

// The start of the blanking asks for an interrupt, the processor's answer ends it
always @(posedge clk) begin
	if (ce_cpu & ~we & a == 16'hfffe) irq <= 0;
	if (vbl_tick & ~pause) irq <= 1;
	if (reset) irq <= 0;
end

wire wr = we & ce_cpu;
wire at_ram  = a[15:10] == 6'b000000;                        // 0000-03ff
wire at_vram = a[15:10] == 6'b000001;                        // 0400-07ff
wire at_cram = a[15:10] == 6'b000010;                        // 0800-0bff
wire at_spr  = lasso ? a[15:7] == 9'b000011000 : a[15:8] == 8'h10;   // 0c00-0c7f or 1000-10ff
wire at_shr  = lasso & a[15:11] == 5'b00010;                 // 1000-17ff
wire at_io   = a[15:3] == 13'h0300;                          // 1800-1807
wire at_rom  = lasso ? a[15] : (a[15:13] == 1 || a[15:13] == 3 || a[15:13] == 4 || a[15:13] == 5 || a[15:13] == 7);

wire [14:0] main_a = lasso ? {1'b0, a[13:0]} :
	{a[15:13] == 1 ? 2'd0 : a[15:13] == 3 ? 2'd1 : a[15:13] == 4 ? 2'd2 : 2'd3, a[12:0]};
wire  [7:0] main_q, ram_q, vram_q, cram_q, spr_q, shr_q;
dpram #(15) main_rom (.clk(clk), .a_addr(rom_addr[14:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[16:15] == 0), .a_dout(), .b_addr(main_a), .b_dout(main_q));
dpram #(10) ram (.clk(clk), .a_addr(a[9:0]), .a_din(dout), .a_we(wr & at_ram), .a_dout(ram_q), .b_addr(10'd0), .b_dout());

always @(posedge clk) begin
	din <= 8'h00;
	if (at_ram)  din <= ram_q;
	if (at_vram) din <= vram_q;
	if (at_cram) din <= cram_q;
	if (at_spr)  din <= spr_q;
	if (at_shr)  din <= shr_q;
	if (at_rom)  din <= main_q;
	if (at_io) case (a[2:0])
		4: din <= {2'b00, p1};
		5: din <= {2'b00, p2};
		6: din <= dsw1;
		7: din <= {start[0], start[1], ~coin[0], ~coin[1], dsw2};
		default: ;
	endcase
end

reg  [7:0] latch = 0, back = 0, ctrl = 0;
reg        latch_full = 0;
wire       latch_rd;
always @(posedge clk) begin
	if (latch_rd) latch_full <= 0;
	if (wr & at_io) case (a[2:0])
		0: begin latch <= dout; latch_full <= 1; end
		1: back <= dout;
		2: ctrl <= dout;
		default: ;
	endcase
	if (reset) begin latch <= 0; latch_full <= 0; back <= 0; ctrl <= 0; end
end

////////////////////   ROPE PROCESSOR (LASSO)   ////////////////////

wire [15:0] ba;
wire  [7:0] bdout, blt_q, bshr_q, bbmp_q;
wire        bwe;
reg   [7:0] bdin;
cpu6502 ropecpu (.clk(clk), .ce(ce_cpu), .reset(reset | ~lasso), .irq_n(1'b1), .nmi_n(1'b1), .addr(ba), .din(bdin), .dout(bdout), .we(bwe), .sync());
wire at_bshr = ba[15:11] == 0;                               // 0000-07ff
wire at_bbmp = ba[15:13] == 3'b001;                          // 2000-3fff
always @(posedge clk) bdin <= ba[15] ? blt_q : at_bshr ? bshr_q : at_bbmp ? bbmp_q : 8'h00;

dpram  #(12) rope_rom (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[16:12] == 5'h0c), .a_dout(), .b_addr(ba[11:0]), .b_dout(blt_q));
dpram2 #(11) shared (.clk(clk), .a_addr(a[10:0]), .a_din(dout), .a_we(wr & at_shr), .a_dout(shr_q),
	.b_addr(ba[10:0]), .b_din(bdout), .b_we(bwe & ce_cpu & at_bshr), .b_dout(bshr_q));

////////////////////   PICTURE   ////////////////////

wire [3:0] sub;
wire [8:0] h, v;
video_timing timing
(
	.clk(clk), .lasso(lasso), .hold(hold), .h_adj(h_adj), .v_adj(v_adj), .ce_pix(ce_pix), .sub(sub), .h(h), .v(v),
	.hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .vbl_tick(vbl_tick)
);

wire       flip_x = ctrl[0] ^ flip, flip_y = ctrl[1] ^ flip;
wire [1:0] bank = lasso ? {1'b0, ctrl[2]} : ctrl[3:2];
wire [7:0] vx = h[7:0] ^ {8{flip_x}}, vy = v[7:0] ^ {8{flip_y}};

// Tiles. One dot is 8 clocks or more, so every dot is read anew.
wire [7:0] tile, attr;
dpram #(10) vram (.clk(clk), .a_addr(a[9:0]), .a_din(dout), .a_we(wr & at_vram), .a_dout(vram_q), .b_addr({vy[7:3], vx[7:3]}), .b_dout(tile));
dpram #(10) cram (.clk(clk), .a_addr(a[9:0]), .a_din(dout), .a_we(wr & at_cram), .a_dout(cram_q), .b_addr({vy[7:3], vx[7:3]}), .b_dout(attr));
wire [13:0] tile_a = {lasso ? bank : attr[5:4], 1'b0, tile, vy[2:0]};

// The planes: one side for loading and the tiles, the other for the sprites
wire  [7:0] spr_ram_a, spr_ram_q;
wire [13:0] spr_rom_a;
wire [23:0] tile_q, spr_rom_q;
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : plane
	dpram #(14) rom (.clk(clk), .a_addr(rom_wr ? rom_addr[13:0] : tile_a), .a_din(rom_data), .a_we(rom_wr & rom_addr[16] & rom_addr[15:14] == i),
		.a_dout(tile_q[8*(2-i) +: 8]), .b_addr(spr_rom_a), .b_dout(spr_rom_q[8*(2-i) +: 8]));
end endgenerate
wire [2:0] tile_bit = ~vx[2:0];
wire [2:0] tile_pen = {tile_q[{2'd2, tile_bit}], tile_q[{2'd1, tile_bit}], tile_q[{2'd0, tile_bit}]};

dpram #(8) sprite_ram (.clk(clk), .a_addr({a[7] & ~lasso, a[6:0]}), .a_din(dout), .a_we(wr & at_spr), .a_dout(spr_q), .b_addr(spr_ram_a), .b_dout(spr_ram_q));
wire [6:0] spr_pen;
sprites sprites
(
	.clk(clk), .lasso(lasso), .start(h == 0 && sub == 0), .v(v), .flip_x(flip_x), .flip_y(flip_y), .bank(bank),
	.ram_addr(spr_ram_a), .ram_q(spr_ram_q), .rom_addr(spr_rom_a), .rom_q(spr_rom_q),
	.rd_x(h[7:0]), .rd_clear(sub == 4 && !h[8]), .rd_pen(spr_pen)
);

// The rope lies over the tiles and under the sprites
wire [7:0] bmp_q;
dpram #(13) bitmap (.clk(clk), .a_addr(ba[12:0]), .a_din(bdout), .a_we(bwe & ce_cpu & at_bbmp), .a_dout(bbmp_q), .b_addr({vy, vx[7:3]}), .b_dout(bmp_q));
wire       rope = lasso & bmp_q[~vx[2:0]];

reg  [6:0] pen;                      // colour and dot, three planes
reg        solid;
always @(posedge clk) if (sub == 3) begin
	solid <= spr_pen[2:0] != 0 || rope || tile_pen != 0;
	pen   <= spr_pen[2:0] != 0 ? spr_pen : rope ? 7'b1111_110 : {attr[3:0], tile_pen};
end

// Pinbo: 4 bits of each colour. Lasso has two planes and one byte bbgggrrr.
wire [7:0] prom_a = lasso ? {2'b00, pen[6:1]} : {1'b0, pen};
wire [7:0] red_q, green_q, blue_q;
wire       prom_wr = rom_wr & rom_addr[16:14] == 7;
dpram #(8) red   (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(prom_wr & rom_addr[9:8] == 0), .a_dout(), .b_addr(prom_a), .b_dout(red_q));
dpram #(8) green (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(prom_wr & rom_addr[9:8] == 1), .a_dout(), .b_addr(prom_a), .b_dout(green_q));
dpram #(8) blue  (.clk(clk), .a_addr(rom_addr[7:0]), .a_din(rom_data), .a_we(prom_wr & rom_addr[9:8] == 2), .a_dout(), .b_addr(prom_a), .b_dout(blue_q));

function [7:0] three(input [2:0] b);
	three = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
// 2.2 k, 1 k, 470 and 220 ohm
function [7:0] four(input [3:0] b);
	four = (b[0] ? 8'h0e : 8'h00) + (b[1] ? 8'h1f : 8'h00) + (b[2] ? 8'h43 : 8'h00) + (b[3] ? 8'h8f : 8'h00);
endfunction
wire [7:0] one = solid ? red_q : back;
wire [23:0] rgb_lasso = {three(one[2:0]), three(one[5:3]), (one[6] ? 8'h52 : 8'h00) + (one[7] ? 8'had : 8'h00)};
wire [23:0] rgb_pinbo = solid ? {four(red_q[3:0]), four(green_q[3:0]), four(blue_q[3:0])} :
	{1'b0, back[2:0], 1'b0, back[2:0], 1'b0, back[5:3], 1'b0, back[5:3], back[7:6], 2'b00, back[7:6], 2'b00};
always @(posedge clk) if (ce_pix) rgb <= lasso ? rgb_lasso : rgb_pinbo;

////////////////////   SOUND PROCESSORS   ////////////////////

// Pinbo: Z80
wire [15:0] za;
wire  [7:0] zdout;
wire        z_m1_n, z_mreq_n, z_iorq_n, z_rd_n, z_wr_n;
reg   [7:0] zdin;
T80pa z80
(
	.RESET_n(~(reset | lasso)), .CLK(clk), .CEN_p(cen_p), .CEN_n(cen_n), .WAIT_n(1'b1), .INT_n(~latch_full), .NMI_n(1'b1), .BUSRQ_n(1'b1),
	.M1_n(z_m1_n), .MREQ_n(z_mreq_n), .IORQ_n(z_iorq_n), .RD_n(z_rd_n), .WR_n(z_wr_n), .A(za), .DI(zdin), .DO(zdout)
);
wire z_wr = ~z_iorq_n & ~z_wr_n;
wire z_rd = ~z_iorq_n & ~z_rd_n & z_m1_n;
reg  z_wr_old = 0, z_rd_old = 0;
always @(posedge clk) begin z_wr_old <= z_wr; z_rd_old <= z_rd; end
wire z_out = z_wr & ~z_wr_old;       // one clock

// Lasso: 6502
wire [15:0] sa;
wire  [7:0] sdout;
wire        swe;
reg   [7:0] sdin;
cpu6502 sndcpu (.clk(clk), .ce(ce_cpu), .reset(reset | ~lasso), .irq_n(~latch_full), .nmi_n(1'b1), .addr(sa), .din(sdin), .dout(sdout), .we(swe), .sync());

wire [7:0] snd_q, sram_q, ay1_q, ay2_q;
// 5000 6000 7000 and once more at f000
wire [1:0] sn_page = sa[13:12] - 2'd1;
dpram #(14) sound_rom (.clk(clk), .a_addr(rom_addr[13:0]), .a_din(rom_data), .a_we(rom_wr & rom_addr[16:14] == 2), .a_dout(),
	.b_addr(lasso ? {sn_page, sa[11:0]} : {1'b0, za[12:0]}), .b_dout(snd_q));
wire s_ram_we = lasso ? swe & ce_cpu & sa[15:9] == 0 : ~z_mreq_n & ~z_wr_n & za[15:12] == 4'hf;
dpram #(12) sound_ram (.clk(clk), .a_addr(lasso ? {3'd0, sa[8:0]} : za[11:0]), .a_din(lasso ? sdout : zdout), .a_we(s_ram_we), .a_dout(sram_q), .b_addr(12'd0), .b_dout());

reg  [1:0] sn_ready = 2'b11;
always @(posedge clk) begin
	zdin <= 8'h00;
	if (~z_iorq_n) case (za[7:0])
		8'h02: zdin <= ay1_q;
		8'h06: zdin <= ay2_q;
		8'h08: zdin <= latch;
		default: ;
	endcase
	else if (za[15:13] == 0)     zdin <= snd_q;
	else if (za[15:12] == 4'hf)  zdin <= sram_q;

	sdin <= 8'h00;
	if (sa[15:9] == 0)           sdin <= sram_q;
	else if (sa == 16'hb004)     sdin <= {6'd0, sn_ready};
	else if (sa == 16'hb005)     sdin <= latch;
	else if (sa[14:12] >= 5 && (!sa[15] || sa[14:12] == 7)) sdin <= snd_q;
end
// The end of the reading clears the request
assign latch_rd = lasso ? ce_cpu & ~swe & sa == 16'hb005 : z_rd_old & ~z_rd & za[7:0] == 8'h08;

////////////////////   SOUND CHIPS   ////////////////////

wire [3:0] lev[0:5];
wire       ay_wr1 = z_out & za[7:1] == 7'd0, ay_wr2 = z_out & za[7:1] == 7'd2;
ay8910 ay1 (.clk(clk), .ce(ce_ay), .reset(reset), .wr_addr(ay_wr1 & ~za[0]), .wr_data(ay_wr1 & za[0]), .din(zdout), .dout(ay1_q),
	.port_a(8'hff), .port_b(8'hff), .lev_a(lev[0]), .lev_b(lev[1]), .lev_c(lev[2]));
ay8910 ay2 (.clk(clk), .ce(ce_ay), .reset(reset), .wr_addr(ay_wr2 & ~za[0]), .wr_data(ay_wr2 & za[0]), .din(zdout), .dout(ay2_q),
	.port_a(8'hff), .port_b(8'hff), .lev_a(lev[3]), .lev_b(lev[4]), .lev_c(lev[5]));

// The volume of the AY-3-8910 with 1 kohm at each output
function [12:0] ay_vol(input [3:0] l);
	case (l)
		 0: ay_vol = 13'd0;     1: ay_vol = 13'd49;    2: ay_vol = 13'd71;    3: ay_vol = 13'd100;
		 4: ay_vol = 13'd146;   5: ay_vol = 13'd212;   6: ay_vol = 13'd292;   7: ay_vol = 13'd491;
		 8: ay_vol = 13'd612;   9: ay_vol = 13'd1019; 10: ay_vol = 13'd1420; 11: ay_vol = 13'd1894;
		12: ay_vol = 13'd2539; 13: ay_vol = 13'd3223; 14: ay_vol = 13'd4274; 15: ay_vol = 13'd5400;
	endcase
endfunction

// Lasso: b000 holds the byte, its lines are wired in reverse order. A 0 in bit 0 or 1 of b001 writes it to a chip.
// A chip is not ready for 32 of its clocks after that.
reg  [7:0] sn_data = 0;
reg  [5:0] sn_wait[0:1];
wire [1:0] sn_wr = (swe & ce_cpu & sa == 16'hb001) ? ~sdout[1:0] : 2'b00;
wire [7:0] sn_din = {sn_data[0], sn_data[1], sn_data[2], sn_data[3], sn_data[4], sn_data[5], sn_data[6], sn_data[7]};
wire [14:0] sn_out[0:1];
integer k;
always @(posedge clk) begin
	if (swe & ce_cpu & sa == 16'hb000) sn_data <= sdout;
	for (k = 0; k < 2; k = k + 1) begin
		if (ce_sn && sn_wait[k] != 0) sn_wait[k] <= sn_wait[k] - 1'd1;
		if (sn_wr[k]) sn_wait[k] <= 6'd32;
		if (reset) sn_wait[k] <= 0;
		sn_ready[k] <= sn_wait[k] == 0;
	end
end
sn76489 sn1 (.clk(clk), .ce(ce_sn16), .reset(reset), .wr(sn_wr[0]), .din(sn_din), .out(sn_out[0]));
sn76489 sn2 (.clk(clk), .ce(ce_sn16), .reset(reset), .wr(sn_wr[1]), .din(sn_din), .out(sn_out[1]));

// Six channels one after the other. The sum goes through a capacitor, which removes the constant part.
reg        [15:0] sum = 0, mix = 0;
reg signed [31:0] level = 0;         // 16 bits after the point, about 4 Hz
wire signed [16:0] ac = $signed({1'b0, mix}) - $signed({level[31], level[31:16]});
reg  [4:0] slow = 0;
always @(posedge clk) begin
	slow <= slow + 1'd1;
	if (slow < 5'd6) sum <= sum + {3'd0, ay_vol(lev[slow[2:0]])};
	if (slow == 5'd6) begin mix <= lasso ? ({1'b0, sn_out[0]} + {1'b0, sn_out[1]}) >> 1 : sum; sum <= 0; end
	if (slow == 5'd31) begin
		level <= level + {{15{ac[16]}}, ac};
		audio <= ac > 17'sd32767 ? 16'sd32767 : ac < -17'sd32768 ? 16'sh8000 : ac[15:0];
	end
end

endmodule
