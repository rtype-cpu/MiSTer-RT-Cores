//============================================================================
//  The board: I.C.E. / The Game Room video board as used by LAI Games for
//  Chicken Farm
//
//    TMS34010 at 40 MHz (here 5.0176 instead of 5 million states a second)
//    512 KB of RAM, 1 MB of program ROM, drawing chip with 6 MB of picture
//    ROM, two pages of 512 x 256 dots with 15 bits, three M6295 at 2 MHz
//
//  Addresses of the TMS34010 count bits.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module board
(
	input             clk,          // 45.1584 MHz
	input             reset,
	input             pause,        // taken at one place of the picture, see below
	output reg        stopped,
	input             long_line, flip,
	input       [3:0] h_adj, v_adj,

	input      [15:0] in0, in1,     // as the program reads them; bit 0 of in1 comes from the ticket dispenser
	input             no_tickets,   // dispenser is empty
	input             notch,        // ticket notch switch by hand
	output reg  [7:0] control,      // ticket motor, lamps, coin counter

	// RAM and ROM in the SDRAM, words
	output reg        cpu_rd, cpu_wr,   // stay until cpu_ok
	output reg [22:0] cpu_addr,
	output reg [15:0] cpu_d,
	input      [15:0] cpu_q,
	input             cpu_ok,       // one clock

	output            gfx_rd,
	output     [18:0] gfx_addr,
	input             gfx_take, gfx_done,
	input             clk_mem,
	input             gfx_we,
	input       [4:0] gfx_wa,
	input      [15:0] gfx_wd,

	output reg        snd_rd,       // stays until snd_ok
	output reg [23:0] snd_addr,     // bytes
	input       [7:0] snd_q,
	input             snd_ok,

	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output reg signed [15:0] audio
);

import tms34010_pkg::*;

reg         clear = 1;                          // clearing the RAM, 512 KB
reg  [17:0] clear_a = 0;
wire        rst = reset | clear;

// ---- pause ----
// It starts just before the display interrupt and ends just after one, so the program gets one interrupt
// for the whole pause and goes on as if there had been none. Processor, sound chips, time of the
// drawing chip, ticket dispenser and coin pulse all stop together.
wire at_last, at_next;
always @(posedge clk) begin
	if (at_last & pause) stopped <= 1;
	if (at_next & ~pause) stopped <= 0;
	if (reset) stopped <= 0;
end

// ---- 2 MHz and 32 MHz ----
reg [13:0] acc2 = 0;
reg  [9:0] acc32 = 0;
reg        ce2 = 0, ce32 = 0;
always @(posedge clk) begin
	ce2 <= 0; ce32 <= 0;
	if (acc2 >= 14'd14112 - 14'd625) begin acc2 <= acc2 - (14'd14112 - 14'd625); ce2 <= 1; end
	else acc2 <= acc2 + 14'd625;
	if (acc32 >= 10'd882 - 10'd625) begin acc32 <= acc32 - (10'd882 - 10'd625); ce32 <= 1; end
	else acc32 <= acc32 + 10'd625;
end
wire ce2_p = ce2 & ~stopped;

// ---- processor ----
wire              req;
local_cycle_kind_t kind;
wire       [31:0] addr;
wire       [15:0] wdata;
reg        [15:0] rdata;
reg               ack;
wire       [13:0] srfaddr;
wire       [15:0] dpytap;
wire              org;
wire              irq;
wire              vclk_en;
wire              t_hs, t_vs, t_hb, t_vb, t_blank;
wire              held;
wire       [31:0] pc;               // for the simulation

tms34010_system #(.CLKS_PER_STATE(9), .CYCLE_ACCURATE(1'b1), .VCLK_CEN(1'b1)) cpu
(
	.clk(clk), .vclk_i(vclk_en), .rst(rst), .vclk_rst_i(rst),
	.video_hsync_n_i(1'b1), .video_vsync_n_i(1'b1),
	.run_emu_n_i(1'b1), .emua_n_o(),
	.hcs_n_i(1'b0), .host_req_i(1'b0), .host_we_i(1'b0), .host_reg_i(host_reg_sel_t'(0)), .host_be_i(2'b00), .host_wdata_i(16'd0),
	.host_rdata_o(), .host_ack_o(), .host_busy_o(), .hint_n_o(),
	.lint1_n_i(~irq), .lint2_n_i(1'b1), .dpyint_set_i(1'b0),
	.hold_req_i(stopped), .hold_ack_o(held),
	.video_hsync_o(t_hs), .video_vsync_o(t_vs), .video_hblank_o(t_hb), .video_vblank_o(t_vb), .video_blank_o(t_blank),
	.video_hsync_oe_o(), .video_vsync_oe_o(),
	.cycle_req_o(req), .cycle_kind_o(kind), .cycle_addr_o(addr), .cycle_wdata_o(wdata), .cycle_io_rdata_o(), .cycle_iaq_o(),
	.cycle_srfaddr_o(srfaddr), .cycle_dpytap_o(dpytap), .cycle_screen_org_o(org), .cycle_dram_row_o(),
	.cycle_rdata_i(rdata), .cycle_ack_i(ack),
	.state_o(), .pc_o(pc), .instr_word_o(), .illegal_opcode_o()
);

wire rd     = (kind == LOCAL_CYCLE_WORD_READ);
wire wr     = (kind == LOCAL_CYCLE_WORD_WRITE);
wire is_ram = (addr[31:22] == 10'h000);
wire is_rom = (addr[31:23] == 9'h1FF);
wire is_mem = (is_ram & (rd | wr)) | (is_rom & rd);
wire is_io  = (addr[31:23] == 9'h008);          // 04000000-047fffff
wire [2:0] io = addr[22:20];
wire first  = (addr[19:7] == 0);
wire go     = req & ~ack & ~cpu_rd & ~cpu_wr;   // first clock of a cycle
wire io_wr  = go & is_io & first & wr;
wire row_wr = go & (kind == LOCAL_CYCLE_SCREEN_REFRESH);

wire oki_a  = (addr[6:5] == 0);
wire wr_ok1 = io_wr & (io == 0) & oki_a & ~addr[4];
wire wr_ok2 = io_wr & (io == 0) & oki_a &  addr[4];
wire wr_ok3 = io_wr & (io == 1) & oki_a & ~addr[4];
wire wr_ctl = io_wr & (io == 1) & oki_a &  addr[4];
wire wr_blt = io_wr & (io == 7);
wire [7:0] oq1, oq2, oq3;

reg  notch_s;                                   // ticket passes the notch
always @(posedge clk) begin
	ack <= 0;
	if (go) begin
		rdata <= 0;
		if (is_mem) begin
			cpu_rd <= rd; cpu_wr <= wr; cpu_d <= wdata;
			cpu_addr <= is_ram ? {5'b10001, addr[21:4]} : {4'b0110, addr[22:4]};
		end else begin
			ack <= 1;
			if (is_io & first & rd) case (io)
				0: if (oki_a) rdata <= {8'h00, addr[4] ? oq2 : oq1};
				1: if (oki_a & ~addr[4]) rdata <= {8'h00, oq3};
				5: if (oki_a & addr[4]) rdata <= in0;
				6: if (oki_a & ~addr[4]) rdata <= {in1[15:1], ~(notch_s | notch)};
				default: ;
			endcase
		end
	end
	if (cpu_ok & (cpu_rd | cpu_wr)) begin cpu_rd <= 0; cpu_wr <= 0; ack <= 1; rdata <= cpu_q; end
	if (wr_ctl) control <= wdata[7:0];
	if (rst) begin ack <= 0; cpu_rd <= 0; control <= 0; end
	// The program reads some of its RAM before it writes it and stops when that is not 0 (in MAME too),
	// so the RAM is cleared before the processor starts.
	if (reset) begin cpu_wr <= 0; clear <= 1; clear_a <= 0; end
	else if (clear) begin
		cpu_wr <= ~cpu_ok; cpu_d <= 0; cpu_addr <= {5'b10001, clear_a};
		if (cpu_ok) begin clear_a <= clear_a + 1'd1; if (&clear_a) clear <= 0; end
	end
end

// ---- pictures ----
wire        page;
wire        vram_we;
wire [17:0] vram_wa, vram_ra;
wire [14:0] vram_wd, vram_q;
blitter blitter
(
	.clk(clk), .reset(rst), .ce32(ce32 & ~stopped), .wr(wr_blt), .reg_no(addr[6:4]), .din(wdata), .irq(irq), .page(page),
	.rom_rd(gfx_rd), .rom_addr(gfx_addr), .rom_take(gfx_take), .rom_done(gfx_done),
	.clk_mem(clk_mem), .buf_we(gfx_we), .buf_wa(gfx_wa), .buf_wd(gfx_wd),
	.vram_we(vram_we), .vram_wa(vram_wa), .vram_wd(vram_wd)
);
vram vram (.clk(clk), .we(vram_we), .wa(vram_wa), .wd(vram_wd), .ra(vram_ra), .q(vram_q));
video video
(
	.clk(clk), .reset(rst), .long_line(long_line), .flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.vclk_en(vclk_en), .at_last(at_last), .at_next(at_next), .t_hs(t_hs), .t_vs(t_vs), .t_hb(t_hb), .t_vb(t_vb), .t_blank(t_blank),
	.row_wr(row_wr), .srfaddr(srfaddr), .dpytap(dpytap), .screen_org(org), .held(stopped),
	.page(page), .vram_ra(vram_ra), .vram_q(vram_q),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync)
);

// ---- ticket dispenser: while the motor runs, a ticket passes every 0.4 s ----
reg [23:0] t_cnt = 0;
always @(posedge clk) begin
	if (~control[0]) t_cnt <= 0;                // the switch keeps its position
	else if (~stopped) begin
		t_cnt <= t_cnt + 1'd1;
		if (t_cnt == 0) notch_s <= 0;
		if (t_cnt == 24'd9031679) begin t_cnt <= 24'd1; notch_s <= ~notch_s & ~no_tickets; end
	end
	if (rst) begin t_cnt <= 0; notch_s <= 0; end
end

// ---- sound ----
wire [2:0] o_rd;
wire [17:0] o_addr [0:2];
wire signed [17:0] o_snd [0:2];
reg  [2:0] o_ok;
reg  [1:0] turn = 0;
okim6295 oki1 (.clk(clk), .reset(rst), .cen(ce2_p), .wr(wr_ok1), .din(wdata[7:0]), .dout(oq1), .rom_rd(o_rd[0]), .rom_addr(o_addr[0]), .rom_q(snd_q), .rom_ok(o_ok[0]), .snd(o_snd[0]));
okim6295 oki2 (.clk(clk), .reset(rst), .cen(ce2_p), .wr(wr_ok2), .din(wdata[7:0]), .dout(oq2), .rom_rd(o_rd[1]), .rom_addr(o_addr[1]), .rom_q(snd_q), .rom_ok(o_ok[1]), .snd(o_snd[1]));
okim6295 oki3 (.clk(clk), .reset(rst), .cen(ce2_p), .wr(wr_ok3), .din(wdata[7:0]), .dout(oq3), .rom_rd(o_rd[2]), .rom_addr(o_addr[2]), .rom_q(snd_q), .rom_ok(o_ok[2]), .snd(o_snd[2]));

// one ROM port for the three chips; bytes 700000, 780000 and 800000 up
wire [4:0] bank = 5'd14 + turn;
always @(posedge clk) begin
	o_ok <= 0;
	if (snd_rd) begin
		if (snd_ok) begin snd_rd <= 0; o_ok[turn] <= 1; end
	end else if (o_ok == 0) begin
		if (o_rd[turn]) begin snd_rd <= 1; snd_addr <= {bank, 1'b0, o_addr[turn]}; end
		else turn <= (turn == 2) ? 2'd0 : turn + 1'd1;
	end
	if (rst) begin snd_rd <= 0; o_ok <= 0; end
end

// each chip with 0.33 of the full level, as MAME mixes them
reg signed [19:0] mix;
reg signed [34:0] amp;
wire signed [18:0] lvl = amp[34:16];
always @(posedge clk) begin
	mix <= 20'(o_snd[0]) + 20'(o_snd[1]) + 20'(o_snd[2]);
	amp <= mix * 15'sd10813;
	audio <= stopped ? 16'sd0 : (lvl > 19'sd32767) ? 16'sh7FFF : (lvl < -19'sd32768) ? 16'sh8000 : 16'(lvl);
end

endmodule
