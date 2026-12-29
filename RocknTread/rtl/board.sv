// Jaleco Rock'n Tread board (Rock'n Tread 1 and 2, Rock'n 3 and 4):
// 68000 at 12 MHz, system controller, video chips and YMZ280B.
// The memory map comes from MAME's jaleco/tetrisp2.cpp (BSD-3-Clause,
// Luca Elia and others).
module board (
	input  logic         clk,             // 48 MHz
	input  logic         reset,
	input  logic         pause,
	input  logic         first,           // Rock'n Tread 1: text and background at 400000

	input  logic [15:0]  in_players, in_system, dsw,
	input  logic [2:0]   prot,            // sound board number read back at A44000
	input  logic         flip_osd,
	input  logic [3:0]   layer_off,
	input  logic signed [4:0] hpos,
	input  logic [1:0]   shorter,

	// graphics and program ROM, 8 bytes at a time, byte 0 in bits 7-0
	output logic         prg_req, output logic [16:0] prg_ra, input logic prg_ok, input logic [63:0] prg_rd,
	output logic         fg_req,  output logic [16:0] fg_ra, input logic fg_ok,
	output logic         bg_req,  output logic [17:0] bg_ra, input logic bg_ok,
	output logic         ro_req,  output logic [17:0] ro_ra, input logic ro_ok,
	input  logic [63:0]  tile_rd,
	output logic         sp_req,  output logic [18:0] sp_ra, input logic sp_ok, input logic [63:0] sp_rd,
	// samples: byte address / 8 in the sample image
	output logic         snd_req, output logic [26:3] snd_ra, input logic snd_ok, input logic [63:0] snd_rd,

	// settings memory for the HPS
	input  logic [13:1]  nv_a, input logic nv_we, input logic [15:0] nv_d, output logic [15:0] nv_q,
	output logic         nv_dirty,        // a game write

	output logic         ce_pix, hb, vb, hs, vs,
	output logic [7:0]   r, g, b,
	output logic signed [15:0] left, right,
	output logic [3:0]   late,
	output logic [15:0]  dbg_words,
	output logic [23:0]  dbg_addr,
	output logic         dbg_halted
);
	// ------------------------------------------------------------- 68000
	// 12 MHz: a CPU clock is four of ours, half of it for each phase.
	logic [1:0] pc;
	logic pause_h;                          // the 68000, its timer and the sound chip stand still, see crtc.sv
	always_ff @(posedge clk) if (!pause_h) pc <= pc + 2'd1;
	wire phi1 = (pc == 0) && !pause_h, phi2 = (pc == 2) && !pause_h;
	logic rw, asn, lds_n, uds_n, fc0, fc1, fc2, dtack_n, halted_n;
	logic [15:0] di, dout;
	logic [23:1] eab;
	logic [2:0]  ipl;
	wire iack = fc0 && fc1 && fc2 && !asn;
	fx68k cpu (.clk, .HALTn(1'b1), .extReset(reset), .pwrUp(reset), .enPhi1(phi1), .enPhi2(phi2),
		.eRWn(rw), .ASn(asn), .LDSn(lds_n), .UDSn(uds_n), .E(), .VMAn(),
		.FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(), .oRESETn(), .oHALTEDn(halted_n),
		.DTACKn(dtack_n), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
		.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(di), .oEdb(dout), .eab);
	wire [23:0] a = {eab, 1'b0};
	assign dbg_addr = a;
	assign dbg_halted = ~halted_n;

	// ------------------------------------------------------------- decode
	wire act   = !asn && !iack && !(uds_n && lds_n);
	wire s_rom = a[23:20] == 4'h0;
	wire s_ram = a[23:16] == 8'h10;                        // sprite list, spare, work RAM
	wire s_pri = a[23:18] == 6'b0010_00;
	wire s_pal = a[23:17] == 7'b0011_000;
	wire s_lin = a[23:16] == 8'h50;
	wire s_rot = a[23:16] == 8'h60;
	wire s_vid = a[23:16] == (first ? 8'h40 : 8'h80);
	wire s_fg  = s_vid && a[15:14] == 2'b00;
	wire s_bg  = s_vid && a[15:14] == 2'b01;
	wire s_xr  = s_vid && a[15:13] == 3'b100;
	wire s_nv  = a[23:14] == {8'h90, 2'b00};
	wire s_vol = a[23:4] == 20'hA3000;
	wire s_ymz = a[23:4] == 20'hA4000;
	wire s_bnk = a[23:4] == 20'hA4400;
	wire s_scr = a[23:8] == 16'hB400;
	wire s_rrg = a[23:8] == 16'hB600;
	wire s_sys = a[23:8] == 16'hBA00;
	wire s_in  = a[23:4] == 20'hBE000;

	// One access: the write strobe lasts a clock, a read is ready two later.
	// The 68000 looks for DTACK before a write is done (its data strobes come a
	// clock later than for a read), so writes are acknowledged from AS on.
	logic [1:0] ph; logic done;
	logic wr_go, rd_go;
	logic ymz_busy, rom_hit;
	wire hold = (s_rom && !rom_hit) || (s_ymz && ymz_busy);
	always_ff @(posedge clk) begin
		wr_go <= 0; rd_go <= 0;
		if (!act) begin ph <= 0; done <= 0; end
		else if (!done) case (ph)
			0: if (!(s_ymz && ymz_busy)) begin wr_go <= !rw; rd_go <= rw; ph <= 1; end
			1: ph <= 2;
			2: if (!hold || !rw) done <= 1;
			default: ;
		endcase
	end
	assign dtack_n = ~(done || (!asn && !iack && !rw && !s_ymz));
	wire [1:0] we2 = {2{wr_go}} & {~uds_n, ~lds_n};

	// ------------------------------------------------------- program cache
	// 16 KB, one way; the next word group is fetched ahead.
	logic [63:0] c_mem [0:2047]; logic [6:0] c_tag [0:2047];
	logic [63:0] c_q; logic [6:0] c_tq;
	logic [16:0] c_want, c_fill; logic c_ahead, c_try;
	logic [11:0] c_clr;
	wire  [16:0] c_a = a[19:3];
	wire  [16:0] c_rd = c_ahead ? c_want + 17'd1 : c_a;
	logic [16:0] c_rdq; logic c_rdq_ahead, c_rdq_ok;       // not ok: read in the clock of a write
	always_ff @(posedge clk) begin
		c_q <= c_mem[c_rd[10:0]]; c_tq <= c_tag[c_rd[10:0]]; c_rdq <= c_rd; c_rdq_ahead <= c_ahead;
		c_rdq_ok <= c_clr[11] && !(prg_req && prg_ok);
		if (!c_clr[11]) c_tag[c_clr[10:0]] <= 7'h7f;
		else if (prg_req && prg_ok) begin c_mem[prg_ra[10:0]] <= prg_rd; c_tag[prg_ra[10:0]] <= {1'b0, prg_ra[16:11]}; end
	end
	wire c_match = c_tq == {1'b0, c_rdq[16:11]};
	assign rom_hit = act && s_rom && c_rdq_ok && !c_rdq_ahead && c_rdq == c_a && c_match;
	typedef enum logic [1:0] {CI, CF, CA, CB} cst_t; cst_t cst;
	always_ff @(posedge clk) begin
		if (reset) begin cst <= CI; prg_req <= 0; c_ahead <= 0; c_clr <= 0; end
		else begin
			if (!c_clr[11]) c_clr <= c_clr + 12'd1;
			case (cst)
				CI: if (c_rdq_ok && act && s_rom && rw && !c_rdq_ahead && c_rdq == c_a) begin
					if (!c_match) begin prg_req <= 1; prg_ra <= c_a; c_want <= c_a; cst <= CF; end
					else if (done && c_want != c_a) begin c_want <= c_a; c_ahead <= 1; cst <= CA; end
				end
				CF: if (prg_ok) begin prg_req <= 0; cst <= CB; end
				CA: cst <= c_rdq_ahead ? CB : CA;
				CB: begin
					c_ahead <= 0;
					if (c_ahead && c_rdq_ahead && !c_match) begin prg_req <= 1; prg_ra <= c_rdq; cst <= CF; end
					else if (!c_rdq_ahead) cst <= CI;
				end
			endcase
		end
	end
	wire [15:0] rom_w = c_q[16*a[2:1] +: 16];

	// ------------------------------------------------------------- memories
	logic [15:0] ram_q, pal_q, pax_q, lin_q, rot_q, fg_q, bg_q, xr_q; logic [7:0] pri_q;
	logic [15:0] nv_w;
	logic [12:0] fg_va, bg_va, obj_va, pri_va; logic [14:0] rot_va, pal_va;
	logic [15:0] fg_vd, bg_vd, obj_vd, rot_vd, pal_vd; logic [7:0] pri_vd;
	ram16 #(15) u_ram (.clk, .a_addr(a[15:1]), .a_we(we2 & {2{s_ram}}), .a_din(dout), .a_dout(ram_q), .b_addr({2'b00, obj_va}), .b_dout(obj_vd));
	ram16 #(15) u_pal (.clk, .a_addr(a[16:2]), .a_we(we2 & {2{s_pal && !a[1]}}), .a_din(dout), .a_dout(pal_q), .b_addr(pal_va), .b_dout(pal_vd));
	ram16 #(15) u_pax (.clk, .a_addr(a[16:2]), .a_we(we2 & {2{s_pal &&  a[1]}}), .a_din(dout), .a_dout(pax_q), .b_addr(15'd0), .b_dout());
	ram16 #(15) u_lin (.clk, .a_addr(a[15:1]), .a_we(we2 & {2{s_lin}}), .a_din(dout), .a_dout(lin_q), .b_addr(15'd0), .b_dout());
	ram16 #(15) u_rot (.clk, .a_addr(a[15:1]), .a_we(we2 & {2{s_rot}}), .a_din(dout), .a_dout(rot_q), .b_addr(rot_va), .b_dout(rot_vd));
	ram16 #(13) u_fg  (.clk, .a_addr(a[13:1]), .a_we(we2 & {2{s_fg}}),  .a_din(dout), .a_dout(fg_q),  .b_addr(fg_va),  .b_dout(fg_vd));
	ram16 #(13) u_bg  (.clk, .a_addr(a[13:1]), .a_we(we2 & {2{s_bg}}),  .a_din(dout), .a_dout(bg_q),  .b_addr(bg_va),  .b_dout(bg_vd));
	ram16 #(12) u_xr  (.clk, .a_addr(a[12:1]), .a_we(we2 & {2{s_xr}}),  .a_din(dout), .a_dout(xr_q),  .b_addr(12'd0),  .b_dout());
	// one byte a word; it is taken from whichever half is written
	ram8_tdp #(13) u_pri (.clk, .a_addr(a[13:1]), .a_we(s_pri && |we2), .a_din(we2[0] ? dout[7:0] : dout[15:8]), .a_dout(pri_q),
		.b_addr(pri_va), .b_we(1'b0), .b_din(8'd0), .b_dout(pri_vd));
		ram8_tdp #(13) u_nvh (.clk, .a_addr(a[13:1]), .a_we(s_nv && we2[1]), .a_din(dout[15:8]), .a_dout(nv_w[15:8]),
		.b_addr(nv_a), .b_we(nv_we), .b_din(nv_d[15:8]), .b_dout(nv_q[15:8]));
	ram8_tdp #(13) u_nvl (.clk, .a_addr(a[13:1]), .a_we(s_nv && we2[0]), .a_din(dout[7:0]), .a_dout(nv_w[7:0]),
		.b_addr(nv_a), .b_we(nv_we), .b_din(nv_d[7:0]), .b_dout(nv_q[7:0]));
	assign nv_dirty = s_nv && |we2;

	// ------------------------------------------------------- read data
	logic [7:0] ymz_q; logic [15:0] bank; logic pal_odd;
	logic [15:0] mux;
	always_comb begin
		// Addresses with nothing there read 0, as in MAME. The games do read some: Rock'n Tread's I/O check takes a text
		// from 1280D0, which only ends at a 0, and Rock'n Tread 2 looks for a link board at A60000 (switch 1-1).
		mux = 0;
		if (s_rom) mux = {rom_w[7:0], rom_w[15:8]};
		if (s_ram) mux = ram_q;
		if (s_pri) mux = {8'hff, pri_q};
		if (s_pal) mux = a[1] ? pax_q : pal_q;
		if (s_lin) mux = lin_q;
		if (s_rot) mux = rot_q;
		if (s_fg)  mux = fg_q;
		if (s_bg)  mux = bg_q;
		if (s_xr)  mux = xr_q;
		if (s_nv)  mux = nv_w;
		if (s_vol) mux = 16'hffff;
		if (s_ymz) mux = {8'hff, ymz_q};
		if (s_bnk) mux = {bank[15:12], 1'b0, prot, bank[7:0]};
		if (s_in) case (a[3:1])
			3'd1: mux = in_players;
			3'd2: mux = in_system;
			3'd4: mux = dsw;
			default: ;
		endcase
	end
	always_ff @(posedge clk) if (act && rw && !done) di <= mux;

	// ------------------------------------------------------- interrupts
	// 1 every second frame, 2 vertical blank, 4 the controller's timer
	logic vblank_ev, field_ev;
	logic irq1, irq2, irq4, tim_on;
	logic [11:0] tim_iv, tim_n; logic [14:0] tim_d;       // 0.5 ms steps, as MAME
	wire sys_we = wr_go && s_sys && !a[7:6];
	always_ff @(posedge clk) begin
		if (reset) begin irq1 <= 0; irq2 <= 0; irq4 <= 0; tim_on <= 0; tim_iv <= 1; tim_n <= 1; tim_d <= 0; end
		else begin
			if (vblank_ev) irq2 <= 1;
			if (field_ev)  irq1 <= 1;
			if (tim_on && !pause_h) begin
				if (tim_d == 15'd23999) begin
					tim_d <= 0;
					if (tim_n <= 1) begin tim_n <= tim_iv; irq4 <= 1; end else tim_n <= tim_n - 12'd1;
				end else tim_d <= tim_d + 15'd1;
			end
			if (sys_we) case (a[5:1])
				5'h00: begin tim_on <= dout[3]; tim_n <= tim_iv; tim_d <= 0; if (!dout[3]) irq4 <= 0; end
				5'h0c: begin tim_iv <= 12'd0 - dout[11:0]; tim_n <= 12'd0 - dout[11:0]; tim_d <= 0; if (!tim_on) irq4 <= 0; end
				5'h0d: irq4 <= 0;
				5'h0f: begin irq1 <= 0; irq2 <= 0; end
				5'h16: irq1 <= 0;
				5'h17: irq2 <= 0;
				default: ;
			endcase
		end
	end
	always_ff @(posedge clk) ipl <= irq4 ? 3'd4 : irq2 ? 3'd2 : irq1 ? 3'd1 : 3'd0;

	// ------------------------------------------------------------- sound
	// The low 4 MB of the chip's 16 MB are fixed, the other three 4 MB
	// blocks come from the bank register.
	always_ff @(posedge clk) if (reset) bank <= 0; else if (wr_go && s_bnk) begin
		if (!uds_n) bank[15:8] <= dout[15:8];
		if (!lds_n) bank[7:0]  <= dout[7:0];
	end
	logic [23:3] ya; logic [4:0] blk;
	wire  [3:0] bk = first ? {1'b0, bank[4:2]} : bank[5:2];
	always_comb begin
		blk = 5'(bk) * 5'd3 + 5'(ya[23:22]);               // block 1-24
		if (!first) case (bk)
			4'd7: blk = 5'd1;
			4'd8: blk = ya[23:22] == 1 ? 5'd1 : ya[23:22] == 2 ? 5'd6 : 5'd15;
			default: if (bk > 8) blk = 5'(ya[23:22]);
		endcase
		if (ya[23:22] == 0) blk = 0;
	end
	assign snd_ra = {blk, ya[21:3]};
	ymz280b u_ymz (.clk, .reset, .hold(pause_h), .cs((wr_go || rd_go) && s_ymz && !lds_n), .we(!rw), .a0(a[1]), .din(dout[7:0]), .dout(ymz_q),
		.busy(ymz_busy), .mem_req(snd_req), .mem_addr(ya), .mem_ok(snd_ok), .mem_data(snd_rd), .left, .right, .irq());

	// ------------------------------------------------------------- video
	video u_vid (.clk, .reset, .crtc_we(sys_we), .scr_we(wr_go && s_scr && !a[7:6]), .rot_we(wr_go && s_rrg && !a[7:6]),
		.reg_a(a[5:1]), .reg_d(dout), .flip_osd, .layer_off, .pause, .hpos, .shorter,
		.fg_va, .fg_vd, .bg_va, .bg_vd, .rot_va, .rot_vd, .obj_va, .obj_vd, .pri_va, .pri_vd, .pal_va, .pal_vd,
		.fg_req, .fg_ra, .fg_ok, .bg_req, .bg_ra, .bg_ok, .ro_req, .ro_ra, .ro_ok, .tile_rd, .sp_req, .sp_ra, .sp_ok, .sp_rd,
		.vblank_ev, .field_ev, .held(pause_h), .ce_pix, .hb, .vb, .hs, .vs, .r, .g, .b, .late, .dbg_words);
endmodule
