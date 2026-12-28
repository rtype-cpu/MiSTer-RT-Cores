//============================================================================
//  Nihon System boards: Gigas, Gigas Mark II, Omega, Perfect Billiard,
//  Free Kick, Counter Run
//
//  Z80 at 3 MHz (many boards with Sega's MC-8123 instead), one character
//  layer, 64 sprites, four SN76489A. Free Kick reads its sound data through an
//  8255. All chips run from one crystal, 12 or 18.432 MHz.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module gigas_board
(
	input             clk,          // 48 MHz, or 49.152 MHz for boards with 18.432 MHz crystal
	input             reset,
	input             pause,

	input       [1:0] layout,       // 0 Gigas and Omega, 1 Perfect Billiard, 2 Free Kick and Counter Run
	input             encrypted,    // MC-8123
	input             split_code,   // bootlegs with separate ROM space for opcodes
	input             oigas,        // protection of the Oigas bootleg
	input             two_chips,    // only sound chips 1 and 3 are fitted
	input      [14:0] irq_test,     // simulation only: CPU clocks between interrupts less one, 0 for the board's own

	input             rom_wr,
	input      [18:0] rom_addr,
	input       [7:0] rom_data,

	input       [7:0] in0, in1,     // active low
	input       [7:0] dial_0, dial_1,
	input       [7:0] dsw1, dsw2, dsw3,
	output            flip_x, flip_y,
	output      [1:0] coin_count,

	input       [3:0] h_adj, v_adj,
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output reg [15:0] audio         // unsigned, 0-32767
);

localparam [1:0] PBILLRD = 2'd1, FREEKICK = 2'd2;
wire fk = (layout == FREEKICK);

// ---------------------------------------------------------------- clocks
reg [3:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_pix = (div[2:0] == 3'd7);
wire ce_3m  = (div == 4'd15);
wire ce_cpu = ce_3m & ~paused;

wire [8:0] h, v;
wire t_hblank, t_vblank, t_hsync, t_vsync;
video_timing timing
(
	.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj),
	.h(h), .v(v), .hblank(t_hblank), .vblank(t_vblank), .hsync(t_hsync), .vsync(t_vsync)
);
wire [23:0] v_rgb;
always @(posedge clk) if (ce_pix) {rgb, hblank, vblank, hsync, vsync} <= {v_rgb, t_hblank, t_vblank, t_hsync, t_vsync};

// The game stops and goes on at the same point of the picture, so it doesn't
// notice a pause: no interrupt is lost or added, and all of them keep their
// distance to the picture.
reg paused = 0;
always @(posedge clk) begin
	if (ce_pix && (v == 9'd262) && (h == 9'd383)) paused <= pause;
	if (reset) paused <= 0;
end

// ---------------------------------------------------------------- CPU
wire [15:0] a;
wire  [7:0] cpu_do;
reg   [7:0] cpu_di;
wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n;
reg         int_n = 1, nmi_n = 1;

T80s cpu
(
	.RESET_n(~reset), .CLK(clk), .CEN(ce_cpu),
	.WAIT_n(1'b1), .INT_n(int_n), .NMI_n(nmi_n), .BUSRQ_n(1'b1),
	.M1_n(m1_n), .MREQ_n(mreq_n), .IORQ_n(iorq_n), .RD_n(rd_n), .WR_n(wr_n),
	.RFSH_n(rfsh_n), .HALT_n(), .BUSAK_n(), .OUT0(1'b0),
	.A(a), .DI(cpu_di), .DO(cpu_do),
	.REG(), .DIRSet(1'b0), .DIR(230'd0), .ISet_out()
);

wire mem_wr = ~mreq_n & ~wr_n;
wire io_rd  = ~iorq_n & ~rd_n & m1_n;
wire io_wr  = ~iorq_n & ~wr_n;
wire inta   = ~iorq_n & ~m1_n;

reg mem_wr_d, io_rd_d, io_wr_d;
always @(posedge clk) {mem_wr_d, io_rd_d, io_wr_d} <= {mem_wr, io_rd, io_wr};
wire mem_we = mem_wr & ~mem_wr_d;            // one clock at the start of the access
wire io_we  = io_wr & ~io_wr_d;
wire io_re  = io_rd & ~io_rd_d;

// The interrupt was measured on a board as 8.19 ms: 128 lines, not tied to the
// picture. It waits until the CPU takes it.
reg [14:0] irq_div = 0;
wire       irq_end = irq_div == ((irq_test != 0) ? irq_test : 15'd24575);
always @(posedge clk) begin
	if (ce_cpu) begin
		irq_div <= irq_end ? 15'd0 : irq_div + 1'd1;
		if (irq_end) int_n <= 0;
	end
	if (inta) int_n <= 1;
	if (reset) begin
		irq_div <= 0;
		int_n   <= 1;
	end
end

reg  [7:0] latch;                            // 74LS259
wire       nmi_en = latch[4];
wire       vblank_start = ce_pix && ~paused && (v == 9'd239) && (h == 9'd383);
always @(posedge clk) begin
	if (reset | ~nmi_en) nmi_n <= 1;
	else if (vblank_start) nmi_n <= 0;
end

assign flip_x     = ~latch[0];
assign flip_y     = (layout == PBILLRD) ? ~latch[1] : ~latch[0];
assign coin_count = latch[3:2];

// ---------------------------------------------------------------- address decoder
wire       hi     = (a[15:13] == 3'b111);    // E000-FFFF
wire       cs_rom = fk ? (a < 16'hD000) : (a < 16'hC000);
wire       cs_ram = (a[15:12] == (fk ? 4'hD : 4'hC));
wire [4:0] page   = a[15:11];
wire       cs_vid = (page == (fk ? 5'b11100 : 5'b11010));
wire       cs_spr = fk ? (a[15:10] == 6'b111010) : (page == 5'b11011);
wire       cs_sn  = (a[15:10] == 6'b111111);
wire       cs_out = fk ? (a[15:10] == 6'b111110) : (page == 5'b11100);
wire       cs_pp0 = fk && (a[15:10] == 6'b111011);
wire       cs_pp1 = fk && (page == 5'b11110);
wire       cs_bnk = (layout == PBILLRD) && (page == 5'b11110);

reg rom_bank;
always @(posedge clk) begin
	if (mem_we && cs_out) latch[a[2:0]] <= cpu_do[0];
	if (mem_we && cs_bnk) rom_bank <= cpu_do[0];
	if (reset) begin
		latch    <= 0;
		rom_bank <= 0;
	end
end

// ---------------------------------------------------------------- program ROM
// 00000 code or data, 10000 opcodes of the bootlegs with split ROMs
wire opcode = ~m1_n;
wire [15:0] rom_a = (layout == PBILLRD && a[15:14] == 2'b10) ? {1'b1, rom_bank, a[13:0]} : a;
wire  [7:0] rom_q, rom_dec, key_q;
wire [12:0] key_a;
rom #(17) prog   (.clk(clk), .addr({split_code & opcode, rom_a}), .q(rom_q), .we(rom_wr && rom_addr[18:17] == 2'b00), .wr_addr(rom_addr[16:0]), .d(rom_data));
rom #(13) key    (.clk(clk), .addr(key_a), .q(key_q), .we(rom_wr && rom_addr[18:13] == 6'b100000), .wr_addr(rom_addr[12:0]), .d(rom_data));
mc8123 mc8123    (.clk(clk), .addr(a), .opcode(opcode), .key_addr(key_a), .key_data(key_q), .rom_data(rom_q), .dout(rom_dec));

// ---------------------------------------------------------------- RAM
wire  [7:0] ram_q, vid_q, spr_q, vram_data, sram_data;
wire [10:0] vram_addr;
wire  [7:0] sram_addr;
dpram #(12, 8) ram  (.clk(clk), .a_addr(a[11:0]), .a_din(cpu_do), .a_we(mem_wr & cs_ram), .a_dout(ram_q), .b_addr(12'd0), .b_dout());
dpram #(11, 8) vram (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(mem_wr & cs_vid), .a_dout(vid_q), .b_addr(vram_addr), .b_dout(vram_data));
dpram #(11, 8) sram (.clk(clk), .a_addr(a[10:0]), .a_din(cpu_do), .a_we(mem_wr & cs_spr), .a_dout(spr_q), .b_addr({3'd0, sram_addr}), .b_dout(sram_data));

// ---------------------------------------------------------------- Free Kick: sound data and switches
wire [7:0] snd_lo, snd_hi, snd_q, pp0_q, pp1_q;
rom #(15) sound_data (.clk(clk), .addr({snd_hi[6:0], snd_lo}), .q(snd_q), .we(rom_wr && rom_addr[18:15] == 4'b0111), .wr_addr(rom_addr[14:0]), .d(rom_data));
ppi8255 ppi0 (.clk(clk), .reset(reset), .we(mem_we & cs_pp0), .addr(a[1:0]), .din(cpu_do), .dout(pp0_q),
	.pa_i(8'hFF), .pb_i(8'hFF), .pc_i(snd_q), .pa_o(snd_lo), .pb_o(snd_hi), .pc_o());
ppi8255 ppi1 (.clk(clk), .reset(reset), .we(mem_we & cs_pp1), .addr(a[1:0]), .din(cpu_do), .dout(pp1_q),
	.pa_i(dsw1), .pb_i(dsw2), .pc_i(dsw3), .pa_o(), .pb_o(), .pc_o());

// ---------------------------------------------------------------- I/O ports
reg       dial_sel;
reg [7:0] port_ff;
wire [7:0] dial = (fk ? latch[6] : dial_sel) ? dial_1 : dial_0;
always @(posedge clk) begin
	if (io_we && a[7:0] == 8'h00) dial_sel <= cpu_do[0];
	if (io_we && a[7:0] == 8'hFF) port_ff  <= cpu_do;
	if (reset) begin
		dial_sel <= 0;
		port_ff  <= 0;
	end
end

// Oigas has a microcontroller that was never dumped. The answers the game
// needs are the ones listed in MAME's driver.
reg  [2:0] mcu_cnt;
reg [15:0] mcu_in, mcu_out;
reg  [7:0] mcu_q;
wire [2:0] mcu_next = mcu_cnt + 1'd1;
reg [15:0] mcu_answer;
wire       mcu_start = (cpu_do > 8'hC0) && (cpu_do < 8'hE0);
always @(*) case (mcu_in)
	16'hC500:                                                   mcu_answer = 16'h17EF;
	16'hC520, 16'hC540:                                         mcu_answer = 16'h19C1;
	16'hC560:                                                   mcu_answer = 16'h1AFC;
	16'hC580, 16'hC5A0, 16'hC5C0:                               mcu_answer = 16'h1F28;
	16'hC680:                                                   mcu_answer = 16'h2E8A;
	16'hC5E0, 16'hC600, 16'hC620, 16'hC640, 16'hC660:           mcu_answer = 16'h25CC;
	16'hC6C0, 16'hC6E0:                                         mcu_answer = 16'h09D7;
	16'hC6A0:                                                   mcu_answer = 16'h3168;
	16'hC720:                                                   mcu_answer = 16'h2207;
	16'hC700:                                                   mcu_answer = 16'h0E34;
	16'hC710:                                                   mcu_answer = 16'h0FDD;
	16'hC4F0:                                                   mcu_answer = 16'h05B6;
	16'hC4E0:                                                   mcu_answer = 16'hAE1E;
	default:                                                    mcu_answer = mcu_out;
endcase
always @(posedge clk) begin
	if (io_we && a[7:0] == 8'h05) begin
		if (mcu_start) begin
			mcu_cnt <= 3'd1;
			mcu_in  <= {cpu_do, 8'h00};
		end
		else if (mcu_cnt == 3'd1) mcu_in <= {cpu_do, 8'h00};
		else if (mcu_cnt == 3'd2) mcu_in <= mcu_in | cpu_do;
	end
	if (io_re && a[7:0] == 8'h03) begin
		mcu_cnt <= (mcu_next == 3'd5) ? 3'd0 : mcu_next;
		case (mcu_next)
			3'd2: mcu_q <= ~mcu_in[15:8];
			3'd3: mcu_q <= ~mcu_in[7:0];
			3'd4: begin
				mcu_out <= mcu_answer;
				mcu_q   <= mcu_answer[15:8];
			end
			3'd5: mcu_q <= mcu_out[7:0];
			default: mcu_q <= 0;
		endcase
	end
	if (reset) begin
		mcu_cnt <= 0;
		mcu_in  <= 0;
		mcu_out <= 0;
	end
end

reg [7:0] io_q;
always @(*) begin
	io_q = 8'h00;
	if (fk) io_q = (a[7:0] == 8'hFF) ? port_ff : 8'h00;
	else if (layout != PBILLRD) case (a[7:0])
		8'h00: io_q = dial;
		8'h01: io_q = dsw3;                      // Omega only, 0 for the others
		8'h02: io_q = {7'd0, oigas};
		8'h03: io_q = oigas ? mcu_q : 8'h00;
		default: ;
	endcase
end

// ---------------------------------------------------------------- CPU read data
always @(posedge clk) begin
	cpu_di <= 8'h00;
	if (~iorq_n) cpu_di <= m1_n ? io_q : 8'hFF;
	else if (cs_rom) cpu_di <= encrypted ? rom_dec : rom_q;
	else if (cs_ram) cpu_di <= ram_q;
	else if (cs_vid) cpu_di <= vid_q;
	else if (cs_spr) cpu_di <= spr_q;
	else if (cs_pp0) cpu_di <= pp0_q;
	else if (cs_pp1) cpu_di <= pp1_q;
	else if (cs_out) begin
		if (!fk) cpu_di <= in0;
		else case (a[1:0])
			2'd0: cpu_di <= in0;
			2'd1: cpu_di <= in1;
			2'd2: cpu_di <= 8'h00;               // bit 0 has to be 0, otherwise the game resets
			2'd3: cpu_di <= dial;
		endcase
	end
	else if (hi & ~fk) case (page)
		5'b11101: cpu_di <= in1;
		5'b11110: cpu_di <= dsw1;
		5'b11111: cpu_di <= cs_sn ? 8'h00 : dsw2;
		default: ;
	endcase
end

// ---------------------------------------------------------------- picture
wire [13:0] tile_a, sprite_a;
wire [23:0] tile_q, sprite_q;
wire  [8:0] pal_a;
wire [11:0] pal_q;
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : gfx
	// 20000, 24000, 28000 characters; 2C000, 30000, 34000 sprites; 42000 colour PROMs
	rom #(14) tiles   (.clk(clk), .addr(tile_a),   .q(tile_q[g*8 +: 8]),   .we(rom_wr && rom_addr[18:14] == 5'd8  + g), .wr_addr(rom_addr[13:0]), .d(rom_data));
	rom #(14) sprites (.clk(clk), .addr(sprite_a), .q(sprite_q[g*8 +: 8]), .we(rom_wr && rom_addr[18:14] == 5'd11 + g), .wr_addr(rom_addr[13:0]), .d(rom_data));
	rom #(9, 4) proms (.clk(clk), .addr(pal_a),    .q(pal_q[(2-g)*4 +: 4]), .we(rom_wr && rom_addr[18:11] == 8'h84 && rom_addr[10:9] == g), .wr_addr(rom_addr[8:0]), .d(rom_data[3:0]));
end endgenerate

video video
(
	.clk(clk), .phase(div[2:0]), .h(h), .v(v), .layout(layout), .flip_x(flip_x), .flip_y(flip_y),
	.vram_addr(vram_addr), .vram_data(vram_data), .sram_addr(sram_addr), .sram_data(sram_data),
	.tile_addr(tile_a), .tile_data(tile_q), .sprite_addr(sprite_a), .sprite_data(sprite_q),
	.pal_addr(pal_a), .pal_data(pal_q), .rgb(v_rgb)
);

// ---------------------------------------------------------------- sound
wire [14:0] sn_q[4];
generate for (g = 0; g < 4; g = g + 1) begin : sn
	sn76489 chip
	(
		.clk(clk), .ce(ce_cpu), .reset(reset | ((g[0] == 1) & two_chips)),
		.we(mem_we & cs_sn & (a[1:0] == g)), .din(cpu_do), .dout(sn_q[g])
	);
end endgenerate

wire [16:0] sn_a = {2'b00, sn_q[0]} + (two_chips ? 17'd0 : {2'b00, sn_q[1]});
wire [16:0] sn_b = {2'b00, sn_q[2]} + (two_chips ? 17'd0 : {2'b00, sn_q[3]});
reg  [16:0] mix;
always @(posedge clk) begin
	mix   <= sn_a + sn_b;
	audio <= paused ? audio : mix[16] ? 16'h7FFF : {1'b0, mix[15:1]};
end

endmodule

// ROM that is filled while loading
module rom #(parameter AW = 14, DW = 8)
(
	input               clk,
	input      [AW-1:0] addr,
	output reg [DW-1:0] q,
	input               we,
	input      [AW-1:0] wr_addr,
	input      [DW-1:0] d
);

reg [DW-1:0] mem[0:(1<<AW)-1];
always @(posedge clk) begin
	if (we) mem[wr_addr] <= d;
	q <= mem[addr];
end

endmodule
