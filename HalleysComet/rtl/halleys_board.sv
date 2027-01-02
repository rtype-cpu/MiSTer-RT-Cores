//============================================================================
//  Taito Halley's Comet (1986), the main board
//
//  68B09E at 1.664 MHz. Memory:
//    0000-0FFF  slots of the drawing circuit (blitter.sv)
//    1000-EFFF  program
//    F000-FFBF  RAM, the end of it is also the hardware's registers:
//      FF8A sound command     FF8B number of the slot that was hit
//      FF8E FF9A              Y and X of the far stars
//      FFA0                   brightness of the three guns, bar on and off
//      FFA1                   which layers come before the others
//      FFA2 FFA3              Y and X of the near stars and the background
//      FF90-FF97 controls and switches (90-93 also at 80-83)
//      FF98 ends the hit interrupt    FF9C ends the picture interrupt
//      FF9B ends the coin interrupt
//      FF9E bit 7             1: picture turned round (Flip Screen switch)
//    FFC0-FFDF  32 colours, IIRRGGBB
//    FFE0-FFFF  vectors, address bit 4 is an output of the board
//
//  The interrupts follow Taito's schematic of the CPU board (W51 00035A, sheet 2) and differ
//  from MAME, whose source says "fix this" there and raises FIRQ in lines 56 and 112. A flip-flop clocked by 64V raises FIRQ every 128 lines, and
//  the multiplexer IC25 puts 128V into the vector address, so the program can tell the two
//  apart. NMI comes from a coin flip-flop gated with 32V. The place of the six lines that
//  the 8 bit line counter does not name is inside a custom chip and not known.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module halleys_board
(
	input             clk,          // 39.936 MHz
	input             reset,        // at least 65536 clocks
	input             pause,

	// processor ROM outside, in place at latest 14 clocks after rom_rd
	output reg [15:0] rom_a,
	output reg        rom_rd,
	input       [7:0] rom_q,

	// sound ROM outside, 18 clocks
	output     [15:0] srom_a,
	output            srom_rd,
	input       [7:0] srom_q,

	// data ROMs
	input             gfx_wr,
	input      [16:0] dl_a,
	input       [7:0] dl_d,

	input      [15:0] hit_pc,       // where the program looks for hits
	input             plain_colour, // colours as in MAME, not through the board's colour PROMs
	input             hit_irq,      // 1: like the board, with an interrupt. 0: like MAME, straight from the list

	input       [7:0] in0, in1, in2,
	input       [7:0] dsw1, dsw2, dsw3, dsw4,

	input       [3:0] h_adj, v_adj,
	output            ce_pix,
	output reg [23:0] rgb,
	output reg        hblank, vblank, hsync, vsync,
	output     [15:0] audio
);

//////////////////////////////////// clocks ////////////////////////////////////

reg [2:0] pix_cnt = 0;
always @(posedge clk) pix_cnt <= pix_cnt + 1'd1;
assign ce_pix = (pix_cnt == 7);

wire       blit_full;
reg  [4:0] cnt = 0;                 // place in the processor's cycle, 24 clocks
// Pause begins and ends at one place in the picture, so the program goes on as if nothing had been
reg        paused = 0;
wire       run   = ~paused;
wire       step  = run && !(cnt == 5'd2 && blit_full);
wire       cen_Q = step && (cnt == 5'd17);
wire       cen_E = step && (cnt == 5'd23);
always @(posedge clk) if (step) cnt <= (cnt == 5'd23) ? 5'd0 : cnt + 1'd1;

wire [8:0] h, v;
wire       t_hb, t_vb, t_hs, t_vs;
video_timing timing (.clk(clk), .ce_pix(ce_pix), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .hblank(t_hb), .vblank(t_vb), .hsync(t_hs), .vsync(t_vs));

wire line = ce_pix && (h == 9'd319);  // last pixel: v is still the old line
wire at_border = line && (v == 9'd261);  // line 0 begins
wire at_late   = line && (v == 9'd5);
wire at_half   = line && (v == 9'd127);
always @(posedge clk) if (reset) paused <= 0; else if (line && v == 9'd200) paused <= pause;

////////////////////////////////// processor ///////////////////////////////////

wire [15:0] cpu_a;
wire  [7:0] cpu_do;
wire        cpu_rnw;
reg   [7:0] cpu_di;
reg         firq_n = 1, irq_n = 1, nmi_n = 1;
reg         rst_n = 0;
always @(posedge clk) rst_n <= ~reset;

mc6809i cpu
(
	.D(cpu_di), .DOut(cpu_do), .ADDR(cpu_a), .RnW(cpu_rnw), .clk(clk), .cen_E(cen_E | ~rst_n), .cen_Q(cen_Q | ~rst_n),
	.BS(), .BA(), .nIRQ(irq_n), .nFIRQ(firq_n), .nNMI(nmi_n), .AVMA(), .BUSY(), .LIC(),
	.nHALT(1'b1), .nRESET(rst_n), .nDMABREQ(1'b1), .RegData()
);

// The bus, taken early in the cycle and then steady to its end
reg [15:0] a;
reg  [7:0] d;
reg        rnw = 1;
reg        vec_a4 = 1;
always @(posedge clk) begin
	rom_rd <= 0;
	if (step && cnt == 5'd5) begin
		a      <= cpu_a;
		d      <= cpu_do;
		rnw    <= cpu_rnw;
		rom_rd <= cpu_rnw;
		// the hit interrupt (FFF8) always has its vector in the lower half
		rom_a  <= (&cpu_a[15:5]) ? {cpu_a[15:5], (cpu_a[3:1] == 3'd4) ? 1'b0 : cpu_a[4] ^ ~vec_a4, cpu_a[3:0]} : cpu_a;
	end
	if (!rst_n) rnw <= 1;
end

wire wr     = cen_E && !rnw && rst_n;
wire is_slot = (a[15:12] == 4'h0);
wire is_ram  = (a[15:12] == 4'hF) && (a[11:6] != 6'h3F);
wire is_reg  = (a[15:6] == 10'h3FE);     // FF80-FFBF
wire is_pal  = (a[15:5] == 11'h7FE);     // FFC0-FFDF

wire [7:0] ram_q, slot_q;
sdpram #(12, 8) ram (.clk(clk), .we(wr && is_ram), .wa(a[11:0]), .wd(d), .ra(a[11:0]), .rd(ram_q));

reg [7:0] scroll_y0 = 0, scroll_x0 = 0, scroll_y1 = 0, scroll_x1 = 0, second_hit = 0;
// The data bus of the video board must be upside down: only so the program's values give
// the picture of the filmed cabinets. The schematic draws the driver IC3 as not inverting.
reg [7:0] bg_ctrl = 0, priority_ctrl = '1;
reg       flipped = 0;
wire      sound_wr = wr && (a == 16'hFF8A);
always @(posedge clk) begin
	if (wr) case (a)
		16'hFF8E: scroll_y0 <= d;
		16'hFF9A: scroll_x0 <= d;
		16'hFFA0: bg_ctrl       <= ~d;
		16'hFFA1: priority_ctrl <= ~d;
		16'hFFA2: scroll_y1 <= d;
		16'hFFA3: scroll_x1 <= d;
		16'hFF9E: flipped   <= d[7];
		16'hFF67: second_hit <= d;
		default:;
	endcase
	if (!rst_n) begin {scroll_y0, scroll_x0, scroll_y1, scroll_x1} <= '1; flipped <= 0; second_hit <= 0; bg_ctrl <= 0; end
end

//////////////////////////////////// colours ///////////////////////////////////

reg  [7:0] pal[0:31];
reg  [7:0] pal_show[0:31];               // as they were when the picture was put together
wire [4:0] cpal_a;
wire       composing;
integer k;
always @(posedge clk) begin
	if (wr && is_pal) pal[a[4:0]] <= d;
	if (!composing) for (k = 0; k < 32; k = k + 1) pal_show[k] <= pal[k];
end

///////////////////////////////////// hits /////////////////////////////////////

wire       hit;
wire [7:0] hit_id;
reg  [7:0] hits[0:255];
reg  [7:0] h_first = 0, h_end = 0, h_last_q, h_first_q;
wire       h_any = (h_first != h_end);
wire [7:0] h_top = h_end - 1'd1;
reg [15:0] last_rom = 0;
// "LDA <66" at hit_pc - 2: the read comes after the two bytes of the instruction
wire       hit_read = !hit_irq && (a == 16'hFF66) && rnw && (last_rom == hit_pc - 1'd1);

always @(posedge clk) begin
	if (hit) hits[h_end] <= hit_id;
	h_last_q  <= hits[h_top];
	h_first_q <= hits[h_first];
end
always @(posedge clk) begin
	if (hit) h_end <= h_end + 1'd1;
	else if (cen_E && hit_read && h_any) h_end <= h_top;
	if (cen_E && rnw && a[15:12] != 4'h0 && a[15:12] != 4'hF) last_rom <= a;
	if (wr && a == 16'hFF98 && hit_irq && h_any) h_first <= h_first + 1'd1;
	// The program keeps two hits. The board draws slowly enough for it to follow,
	// here the next one waits until there is room.
	irq_n <= !(hit_irq && h_any && second_hit == 0);
	if ((at_border && run) || !rst_n) begin h_first <= 0; h_end <= 0; end
end

////////////////////////////////// interrupts //////////////////////////////////

reg border = 0;
reg coin_seen = 0, coin_old = 0;
wire coin_any = in0[7] | in0[6] | ~in0[5] | ~in0[4];   // either coin, service, tilt
always @(posedge clk) begin
	if (run) begin
		if (at_border) begin firq_n <= 0; border <= 1; end
		if (at_half)   begin firq_n <= 0; border <= 0; end
	end
	coin_old <= coin_any;
	if (coin_any && !coin_old) coin_seen <= 1;
	if (wr && a == 16'hFF9B) coin_seen <= 0;
	if (run) nmi_n <= !(coin_seen && !v[5]);
	if (wr && a == 16'hFF9C) firq_n <= 1;
	vec_a4 <= border ^ flipped;
	if (!rst_n) begin firq_n <= 1; nmi_n <= 1; border <= 0; coin_seen <= 0; end
end

///////////////////////////////////// reads ////////////////////////////////////

// Start and coin buttons, and the switch for one or two coin slots
wire [7:0] coin_port = {5'd0, in0[6], in0[7], dsw4[5]};

always @(posedge clk) begin
	cpu_di <= rom_q;
	if (is_slot) cpu_di <= (a[1:0] == 0 && !a[3]) ? 8'h01 : slot_q;   // start and byte 4: not busy
	if (is_ram)  cpu_di <= ram_q;
	if (is_reg) case (a[5:0])
		6'h00, 6'h10: cpu_di <= in0;
		6'h01, 6'h11: cpu_di <= in1;
		6'h02, 6'h12: cpu_di <= in2;
		6'h03, 6'h13: cpu_di <= 8'h00;
		6'h14: cpu_di <= coin_port;
		6'h15: cpu_di <= dsw1;
		6'h16: cpu_di <= dsw2;
		6'h17: cpu_di <= dsw3;
		6'h0B: cpu_di <= (hit_irq && h_any) ? h_first_q : ram_q;
		default:;
	endcase
	if (hit_read) cpu_di <= h_any ? h_last_q : 8'h00;
	if (is_pal)   cpu_di <= pal[a[4:0]];
end

//////////////////////////////////// picture ///////////////////////////////////

wire       flip = flipped;
wire [7:0] show_d;
wire [7:0] cpal_d = pal_show[cpal_a];
blitter blitter
(
	.clk(clk), .reset(~rst_n),
	.cpu_a(a[11:0]), .cpu_d(d), .cpu_we(wr && is_slot), .cpu_q(slot_q), .full(blit_full),
	.rom_wr(gfx_wr), .rom_wa(dl_a), .rom_wd(dl_d),
	.cpal_a(cpal_a), .cpal_d(cpal_d),
	.hit(hit), .hit_id(hit_id),
	.compose(at_border & run), .compose_now(late), .composing(composing), .flip(flip),
	.scroll_yh(scroll_y0), .scroll_x(scroll_x0), .scroll_yl(scroll_y1), .scroll_r(scroll_x1),
	.bg_ctrl(bg_ctrl), .priority_ctrl(priority_ctrl),
	.show_y(flip ? ~v[7:0] : v[7:0]), .show_x(flip ? ~h[7:0] : h[7:0]), .show_d(show_d),
	.busy()
);
reg late = 0;
always @(posedge clk) begin
	if (at_late)   late <= 1;
	if (at_border) late <= 0;
end

// The colours follow the schematic (W51 00036A, sheet 3) with its three 6330 PROMs and their
// resistors, which MAME does not model. The PROMs (a26-13, all the same) turn colour, brightness and a level bit of each gun into 8
// open collector lines with 1.8k, 820, 510, 360, 240, 180, 160 and 30 ohms, 180 ohms to +5 V.
// These are the voltages that come out, 255 is the highest. The level bits are in FFA0 and
// dim the picture, one gun each.
function [7:0] gun(input level, input [1:0] c, input [1:0] i);
	if (plain_colour) gun = {c, i, c, i};
	else case ({level, c, i})
		5'h04: gun = 8'd50;  5'h05: gun = 8'd63;  5'h06: gun = 8'd77;  5'h07: gun = 8'd90;
		5'h08: gun = 8'd107; 5'h09: gun = 8'd126; 5'h0A: gun = 8'd142; 5'h0B: gun = 8'd162;
		5'h0C: gun = 8'd182; 5'h0D: gun = 8'd205; 5'h0E: gun = 8'd230; 5'h0F: gun = 8'd255;
		5'h14: gun = 8'd30;  5'h15: gun = 8'd37;  5'h16: gun = 8'd46;  5'h17: gun = 8'd7;
		5'h18: gun = 8'd63;  5'h19: gun = 8'd72;  5'h1A: gun = 8'd5;   5'h1B: gun = 8'd90;
		5'h1C: gun = 8'd102; 5'h1D: gun = 8'd115; 5'h1E: gun = 8'd126; 5'h1F: gun = 8'd135;
		default: gun = 8'd0;
	endcase
endfunction
reg [2:0] level = 0;                     // red, green, blue, as they were when the picture was put together
reg       comp_old = 0;
always @(posedge clk) begin
	comp_old <= composing;
	if (composing && !comp_old) level <= bg_ctrl[5:3];
end
always @(posedge clk) if (ce_pix) begin
	{hblank, vblank, hsync, vsync} <= {t_hb, t_vb, t_hs, t_vs};
	rgb <= {gun(level[2], show_d[5:4], show_d[7:6]), gun(level[1], show_d[3:2], show_d[7:6]), gun(level[0], show_d[1:0], show_d[7:6])};
end

sound_board sound (.clk(clk), .reset(reset), .run(run), .rom_a(srom_a), .rom_rd(srom_rd), .rom_q(srom_q), .command_wr(sound_wr), .command(d), .audio(audio));

endmodule
