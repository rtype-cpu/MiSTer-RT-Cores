//============================================================================
//  Super Pinball Action (Tecmo, 1991), boards 9002-A and 9002-B
//
//  68000 at 12 MHz, dots at 11.328 MHz, Z80 and YM3812 at 4 MHz, MSM6295.
//  The clock is 45.312 MHz, four times the dots.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module spbactn_board
(
	input             clk,
	input             steady,      // the clock is steady
	input             reset,
	input             loading,     // ROMs may be written, the processors stay in reset
	input             pause,
	output reg        stopped = 0, // the game stands still

	input             rom_wr,
	input      [20:0] rom_addr,
	input       [7:0] rom_data,
	output            rom_wait,

	input       [7:0] dsw1, dsw2,
	input       [7:0] in0, in1, in_sys,

	input             flip,
	input             shake_on,
	input       [3:0] h_adj, v_adj,

	output            vbl_tick,
	output            ce_pix,
	output     [23:0] rgb,
	output            hblank, vblank, hsync, vsync,
	output            odd,
	output signed [15:0] audio,

	output     [12:0] SDRAM_A,
	output      [1:0] SDRAM_BA,
	inout      [15:0] SDRAM_DQ,
	output            SDRAM_DQML, SDRAM_DQMH,
	output            SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);

////////////////////   ROM IMAGE   ////////////////////

// 000000 program, 040000 sound program, 050000 samples (128 K), 070000 foreground,
// 0F0000 background, 170000 sprites, 1F0000 end. Samples and pictures go to the
// SDRAM: 000000 foreground, 080000 background, 100000 sprites, 180000 samples.
wire        wr_main = rom_wr & (rom_addr[20:18] == 0);
wire        wr_snd  = rom_wr & (rom_addr[20:16] == 5'h04);
wire        wr_ext  = rom_wr & (rom_addr >= 21'h050000) & (rom_addr < 21'h1F0000);
wire [20:0] e = rom_addr - 21'h070000;

reg         m_wr = 0;
reg  [20:0] m_addr;
reg   [7:0] m_data;
wire        ready, m_gnt;
assign rom_wait = m_wr | ~ready;
always @(posedge clk) begin
	if (m_gnt) m_wr <= 0;
	if (wr_ext) begin
		m_wr   <= 1;
		m_data <= rom_data;
		if (rom_addr < 21'h070000) m_addr <= {4'b1100, ~rom_addr[16], rom_addr[15:0]};
		// one row of 16 dots together, first dot in the high half of the first byte
		else if (e[20:19] == 2'b01) begin
			m_addr <= {2'b01, e[17:5], e[3:1], e[4], e[0], ~e[18]};
			m_data <= {rom_data[0], rom_data[1], rom_data[2], rom_data[3], rom_data[4], rom_data[5], rom_data[6], rom_data[7]};
		end
		else m_addr <= {e[20:6], e[4:2], e[5], e[1:0]};
	end
end

////////////////////   SDRAM   ////////////////////

wire  [2:0] sphase;
wire [63:0] sq;
wire        sq_ok;
wire        step = (sphase == 3'd7);
wire        v_req, o_req;
wire [20:0] v_addr;
wire [17:3] o_addr;
reg   [5:0] rcnt = 0;
reg         r_due = 0, o_run = 0;
wire        o_sel = o_req & ~o_run;
wire        v_sel = v_req & ~o_sel & ~r_due & ~m_wr;
wire        l_sel = m_wr & ~o_sel & ~r_due;      // a due refresh goes before the loader
assign      m_gnt = step & ready & l_sel;
wire        v_gnt = step & ready & v_sel;
reg   [1:0] own1 = 0, own2 = 0;                  // 1 picture, 2 samples
always @(posedge clk) if (step) begin
	rcnt <= rcnt + 1'd1;
	if (rcnt == 6'd42) begin rcnt <= 0; r_due <= 1; end
	else if (~o_sel) r_due <= 0;
	own1 <= (ready & o_sel) ? 2'd2 : (ready & v_sel) ? 2'd1 : 2'd0;
	own2 <= own1;
end
wire v_ok = sq_ok & (own2 == 2'd1), o_ok = sq_ok & (own2 == 2'd2);
always @(posedge clk) begin
	if (step & ready & o_sel) o_run <= 1;
	if (o_ok | reset) o_run <= 0;
end

// The chip is also started again when the ROMs begin to come: they wait for it
reg load_old = 0;
always @(posedge clk) load_old <= loading;

sdram sdram
(
	.clk(clk), .steady(steady), .again(loading & ~load_old), .phase(sphase), .rd(o_sel | v_sel), .wr(l_sel), .refresh(r_due),
	.addr(o_sel ? {3'b110, o_addr, 3'd0} : m_wr ? m_addr : v_addr), .din(m_data), .q(sq), .q_ok(sq_ok), .ready(ready),
	.SDRAM_A(SDRAM_A), .SDRAM_BA(SDRAM_BA), .SDRAM_DQ(SDRAM_DQ), .SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nCS(SDRAM_nCS), .SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCAS(SDRAM_nCAS), .SDRAM_nWE(SDRAM_nWE), .SDRAM_CKE(SDRAM_CKE)
);

////////////////////   68000   ////////////////////

wire rst = reset | loading | ~ready;

// A pause lasts a whole number of pictures (262 x 720 x 4 clocks), so the game
// goes on at the same place of the picture and does not notice it.
localparam [19:0] PICTURE = 20'd754560;
reg [19:0] pcnt = 0;
always @(posedge clk) begin
	if (~stopped) begin pcnt <= 0; stopped <= pause; end
	else if (pcnt == PICTURE - 20'd1) begin pcnt <= 0; stopped <= pause; end
	else pcnt <= pcnt + 1'd1;
	if (rst) stopped <= 0;
end

// 24 MHz = 125 / 236 of the clock, taken in turns as the two halves of 12 MHz
reg  [7:0] frac = 0;
reg        half = 0, phi1 = 0, phi2 = 0;
always @(posedge clk) begin
	phi1 <= 0; phi2 <= 0;
	if (~stopped) begin
		if (frac >= 8'd111) begin
			frac <= frac - 8'd111;
			half <= ~half;
			phi1 <= ~half; phi2 <= half;
		end
		else frac <= frac + 8'd125;
	end
	if (reset | loading) begin frac <= 0; half <= 0; end
end

wire        asn, udsn, ldsn, rwn, fc0, fc1, fc2;
wire [23:1] a;
wire [15:0] dout;
reg  [15:0] din;
reg         irq = 0;
reg   [4:0] rcount = 0;
always @(posedge clk) if (rst) rcount <= 0; else if (phi1 && ~&rcount) rcount <= rcount + 1'd1;
wire        cpu_rst = ~&rcount;
wire        iack = fc0 & fc1 & fc2 & ~asn;

fx68k cpu
(
	.clk(clk), .HALTn(1'b1), .extReset(cpu_rst), .pwrUp(rst), .enPhi1(phi1), .enPhi2(phi2),
	.eRWn(rwn), .ASn(asn), .LDSn(ldsn), .UDSn(udsn), .E(), .VMAn(), .FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(),
	.oRESETn(), .oHALTEDn(), .DTACKn(asn), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(~irq), .IPL1n(~irq), .IPL2n(1'b1), .iEdb(din), .oEdb(dout), .eab(a)
);

wire       as = ~asn & ~iack;
wire       ds = as & ~(udsn & ldsn);
reg        ds_old = 0;
always @(posedge clk) ds_old <= ds;
wire       wr = ds & ~ds_old & ~rwn;             // one clock in each access
wire [1:0] we = {wr & ~udsn, wr & ~ldsn};
wire [3:0] sel = a[19:16];
wire       io  = (sel == 4'h9);

wire [15:0] prg_q, ram_q, spr_q, fg_q, bg_q, pal_q;
ram1 #(17) prg_hi (.clk(clk), .we(wr_main & ~rom_addr[0]), .waddr(rom_addr[17:1]), .din(rom_data), .addr(a[17:1]), .dout(prg_q[15:8]));
ram1 #(17) prg_lo (.clk(clk), .we(wr_main & rom_addr[0]),  .waddr(rom_addr[17:1]), .din(rom_data), .addr(a[17:1]), .dout(prg_q[7:0]));
ram1 #(13) ram_hi (.clk(clk), .we(we[1] & (sel == 4'h4)), .waddr(a[13:1]), .din(dout[15:8]), .addr(a[13:1]), .dout(ram_q[15:8]));
ram1 #(13) ram_lo (.clk(clk), .we(we[0] & (sel == 4'h4)), .waddr(a[13:1]), .din(dout[7:0]),  .addr(a[13:1]), .dout(ram_q[7:0]));

always @(posedge clk) begin
	din <= 16'h0000;
	case (sel)
		4'h0, 4'h1, 4'h2, 4'h3: din <= prg_q;
		4'h4: din <= ram_q;
		4'h5: din <= spr_q;
		4'h6: din <= fg_q;
		4'h7: din <= bg_q;
		4'h8: din <= pal_q;
		4'h9: case (a[7:4])
			4'h0: din <= {8'h00, in0};
			4'h1: din <= {8'h00, in1};
			4'h2: din <= {8'h00, in_sys};
			4'h3: din <= {8'h00, dsw2};
			4'h4: din <= {8'h00, dsw1};
			default: ;
		endcase
		default: ;
	endcase
end

// Interrupt 3 at the start of the blanking, off with a write to 90020. The
// screen moves with bits 2-0 of 90050, 4 is the middle; MAME leaves this out.
reg [2:0] shake = 3'd4;
always @(posedge clk) begin
	if (wr & io & (a[7:4] == 4'h2)) irq <= 0;
	if (vbl_tick & ~stopped) irq <= 1;
	if (we[0] & io & (a[7:4] == 4'h5)) shake <= dout[2:0];
	if (rst) begin irq <= 0; shake <= 3'd4; end
end

////////////////////   PICTURE, SOUND   ////////////////////

wire [11:0] c;
wire        late;
assign rgb = {c[11:8], c[11:8], c[7:4], c[7:4], c[3:0], c[3:0]};
video video
(
	.clk(clk), .reset(rst), .cpu_a(a[14:1]), .cpu_d(dout),
	.we_spr(we & {2{sel == 4'h5}}), .we_fg(we & {2{sel == 4'h6}}), .we_bg(we & {2{sel == 4'h7}}), .we_pal(we & {2{sel == 4'h8}}),
	.q_spr(spr_q), .q_fg(fg_q), .q_bg(bg_q), .q_pal(pal_q),
	.shake(shake_on ? {1'b0, shake} - 4'd4 : 4'd0), .flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.rom_req(v_req), .rom_addr(v_addr), .rom_gnt(v_gnt), .rom_step(step), .rom_q(sq), .rom_ok(v_ok),
	.vbl_tick(vbl_tick), .ce_pix(ce_pix), .rgb(c), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .odd(odd), .late(late)
);

wire latch_wr = we[0] & io & (a[7:4] == 4'h1);
sound sound
(
	.clk(clk), .reset(rst), .pause(stopped), .latch_wr(latch_wr), .latch_d(dout[7:0]),
	.prg_wr(wr_snd), .prg_addr(rom_addr[15:0]), .prg_data(rom_data),
	.rom_req(o_req), .rom_addr(o_addr), .rom_q(sq), .rom_ok(o_ok), .audio(audio)
);

endmodule
