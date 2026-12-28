// Excellent System ES-9209B board: Grand Cross and Power Flipper.
// 68000 at 16 MHz, three video chips, M6295 and ES-8712.
// The memory map comes from MAME's excellent/gcpinbal.cpp (BSD-3-Clause,
// David Graves, R. Belmont, David Haywood).
module board #(
	parameter int DIV = 7, HT = 448, VT = 268, LEAD = 2,
	parameter bit AS_MAME = 0          // simulation: MAME's timing and omissions
) (
	input  logic         clk,          // 50.11 MHz
	input  logic         clk2x,        // 100.23 MHz, same PLL
	input  logic         reset,
	input  logic         pause,
	output logic         paused,       // the game stands still, whole pictures long
	input  logic [15:0]  in0, in1, dsw,
	input  logic [3:0]   hpos,         // added: moves the picture, 2 dots a step, signed

	output logic         prg_req, output logic [17:0] prg_ra, input logic prg_ok, input logic [63:0] prg_rd,
	output logic         b0_req, b1_req, fg_req, b0_bank, b1_bank,
	output logic [15:0]  b0_ra, b1_ra, output logic [13:0] fg_ra,
	input  logic         b0_ok, b1_ok, fg_ok, input logic [63:0] tile_rd,
	output logic         sp_req, output logic [17:0] sp_ra, input logic sp_ok, input logic [63:0] sp_rd,
	output logic         snd_req, output logic [18:0] snd_ra, input logic snd_ok, input logic [63:0] snd_rd,

	// settings memory for the HPS (clk)
	input  logic [5:0]   nv_a, input logic nv_we, input logic [15:0] nv_d, output logic [15:0] nv_q,
	output logic         nv_changed,

	output logic         ce_pix, hb, vb, hs, vs,
	output logic [7:0]   r, g, b,
	output logic signed [15:0] audio,
	output logic [3:0]   late,
	output logic [15:0]  dbg_words,
	output logic [23:0]  dbg_addr,
	output logic         dbg_halted, dbg_wdog, dbg_we,
	output logic [15:0]  dbg_d
);
	// ------------------------------------------------------------- 68000
	// 16 MHz out of 100.227 MHz: a phase every 3 or 4 clocks. The board's program
	// ROMs never make the 68000 wait; when the cache does, phases of 2 clocks
	// follow until the lost time is made up.
	logic [11:0] pa; logic tick, ph2, pause_h, rst2 = 1, wd_rst;
	logic fast = 0; logic [17:0] owed; wire catch_up = owed >= 18'd352;
	wire [11:0] p_step = catch_up ? 12'd704 + 12'd352 : 12'd704;
	always_ff @(posedge clk2x) begin
		rst2 <= reset || wd_rst;
		tick <= 0; fast <= 0;
		if (AS_MAME) begin
			fast <= pa == 1 && catch_up;
			if (pa >= 2 || (pa == 1 && catch_up)) begin pa <= 0; tick <= 1; end else pa <= pa + 12'd1;
		end else if (pa + p_step >= 12'd2205) begin pa <= pa + p_step - 12'd2205; tick <= 1; end
		else pa <= pa + p_step;
		if (tick) ph2 <= ~ph2;
	end
	initial begin pa = 0; tick = 0; ph2 = 0; end
	logic rw, asn, lds_n, uds_n, fc0, fc1, fc2, dtack_n, halted_n;
	logic [15:0] di, dout;
	logic [23:1] eab;
	logic [2:0]  ipl;
	// A pause begins and ends with the vertical blanking interrupt, so the game
	// goes on as if the pictures in between had not been. The 68000 stops only
	// between bus cycles.
	logic pause_v = 0;
	assign paused = pause_v;
	always_ff @(posedge clk2x) if (rst2) pause_h <= 0; else if (tick && ph2) pause_h <= pause_v && asn;
	wire phi1 = tick && !ph2 && !pause_h, phi2 = tick && ph2 && !pause_h;
	wire iack = fc0 && fc1 && fc2 && !asn;
	fx68k cpu (.clk(clk2x), .HALTn(1'b1), .extReset(rst2), .pwrUp(rst2), .enPhi1(phi1), .enPhi2(phi2),
		.eRWn(rw), .ASn(asn), .LDSn(lds_n), .UDSn(uds_n), .E(), .VMAn(),
		.FC0(fc0), .FC1(fc1), .FC2(fc2), .BGn(), .oRESETn(), .oHALTEDn(halted_n),
		.DTACKn(dtack_n), .VPAn(~iack), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
		.IPL0n(~ipl[0]), .IPL1n(~ipl[1]), .IPL2n(~ipl[2]), .iEdb(di), .oEdb(dout), .eab);
	wire [23:0] a = {eab, 1'b0};
	// Phases a program read takes beyond the five of a read without waiting are
	// owed, 2205 parts each; every faster clock pays 352 back (MAME timing: a
	// clock a phase).
	logic [2:0] as_cnt;
	wire  late_phase = tick && !asn && !iack && rw && a[23:21] == 3'd0 && as_cnt == 3'd5;
	wire [17:0] pay = AS_MAME ? (fast ? 18'd735 : 18'd0) : catch_up ? 18'd352 : 18'd0;
	always_ff @(posedge clk2x) begin
		if (asn) as_cnt <= 0; else if (tick && as_cnt != 3'd5) as_cnt <= as_cnt + 3'd1;
		if (rst2) owed <= 0;
		else if (late_phase && !owed[17]) owed <= owed + 18'd2205 - pay;
		else owed <= owed - pay;
	end
	assign dbg_addr = a;
	assign dbg_halted = ~halted_n;

	// ------------------------------------------------------------- decode
	wire act = !asn && !iack && !(uds_n && lds_n);
	wire is_rom = a[23:21] == 3'd0;
	logic s_rom, s_b0, s_b1, s_fg, s_spr, s_pal, s_reg, s_in, s_ctl, s_oki, s_es, s_ram;
	always_ff @(posedge clk2x) begin                       // the address is out half a CPU clock before AS
		s_rom <= is_rom;
		s_b0  <= a[23:12] == 12'hC00;
		s_b1  <= a[23:12] == 12'hC01;
		s_fg  <= a[23:13] == 11'b1100_0000_001;
		s_spr <= a[23:13] == 11'b1100_1000_000;
		s_pal <= a[23:12] == 12'hD00;
		s_reg <= a[23:4] >= 20'hD8001 && a[23:3] <= 21'h1B000E;   // D80010-D80077
		s_in  <= a[23:3] == 21'h1B0010;                          // D80080-87
		s_ctl <= a[23:3] == 21'h1B0011;                          // D80088-8F
		s_oki <= a[23:2] == 22'h360028;                          // D800A0-A3
		s_es  <= a[23:4] == 20'hD800C;
		s_ram <= a[23:16] == 8'hFF;
	end

	// One access: the write strobe lasts a clock, a read is ready two later.
	logic [1:0] ph; logic done, wr_go, rom_hit;
	always_ff @(posedge clk2x) begin
		wr_go <= 0;
		if (!act) begin ph <= 0; done <= 0; end
		else if (!done) case (ph)
			0: begin wr_go <= !rw; ph <= 1; end
			1: ph <= 2;
			2: if (!is_rom || rom_hit || !rw) done <= 1;
			default: ;
		endcase
	end
	// The 68000 looks for DTACK before its data strobes come in a write.
	assign dtack_n = ~(done || (!asn && !iack && !rw));
	wire [1:0] we = {2{wr_go}} & {~uds_n, ~lds_n};
	assign dbg_we = wr_go; assign dbg_d = dout;

	// ------------------------------------------------------- program cache
	// 32 KB, one way; the next 8 bytes are fetched ahead.
	(* ramstyle = "M10K, no_rw_check" *) logic [63:0] c_mem [0:4095];
	(* ramstyle = "M10K, no_rw_check" *) logic [6:0]  c_tag [0:4095];
	logic [63:0] c_q; logic [6:0] c_tq;
	logic [17:0] c_want, c_rdq; logic c_ahead, c_rdq_ahead;
	logic [12:0] c_clr = 0;
	wire  [17:0] c_a  = a[20:3];
	wire  [17:0] c_rd = c_ahead ? c_want + 18'd1 : c_a;
	wire         c_wr = prg_req && prg_ok, c_twe = c_wr || !c_clr[12];
	wire  [11:0] c_wa = c_clr[12] ? prg_ra[11:0] : c_clr[11:0];
	wire  [6:0]  c_wtag = c_clr[12] ? {1'b0, prg_ra[17:12]} : 7'h7f;
	// A block RAM gives no promise for a line read in the clock it is written:
	// that read doesn't count, the next one is good.
	wire         c_same_now = c_twe && c_rd[11:0] == c_wa;
	logic        c_same = 0;
	always_ff @(posedge clk2x) begin
		c_q <= c_mem[c_rd[11:0]]; c_tq <= c_tag[c_rd[11:0]]; c_rdq <= c_rd; c_rdq_ahead <= c_ahead;
`ifdef RDW_TEST
		if (c_same_now) begin                                // simulation: what comes out then is anybody's guess
			c_tq <= $urandom_range(`RDW_TEST) == 0 ? c_wtag : 7'($urandom);
			c_q  <= {$urandom, $urandom} & prg_rd | {$urandom, $urandom} & c_mem[c_rd[11:0]];
		end
`endif
		if (c_wr) c_mem[prg_ra[11:0]] <= prg_rd;
		if (c_twe) c_tag[c_wa] <= c_wtag;
		c_same <= c_same_now;
	end
`ifdef RDW_BUG                                               // simulation: the fault as it was in the first builds
	wire c_match = c_tq == {1'b0, c_rdq[17:12]};
`else
	wire c_match = !c_same && c_tq == {1'b0, c_rdq[17:12]};
`endif
	assign rom_hit = c_clr[12] && !c_rdq_ahead && c_rdq == c_a && c_match;
	typedef enum logic [1:0] {CI, CF, CA, CB} cst_t; cst_t cst;
	always_ff @(posedge clk2x) begin
		if (rst2) begin cst <= CI; prg_req <= 0; c_ahead <= 0; c_clr <= 0; c_want <= 0; end
		else begin
			if (!c_clr[12]) c_clr <= c_clr + 13'd1;
			case (cst)
				CI: if (c_clr[12] && act && is_rom && rw && !c_rdq_ahead && c_rdq == c_a) begin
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
	wire [15:0] rom_w = c_q[{a[2:1], 4'b0000} +: 16];
`ifdef WORDCHECK
`include "word_check.svh"
`endif

	// ------------------------------------------------------------- memories
	logic [15:0] ram_q, b0_q, b1_q, fg_q, pal_q, b0_vd, b1_vd, fg_vd, pal_vd;
	logic [10:0] b0_va, b1_va, pal_va; logic [11:0] fg_va;
	logic [8:0]  sp_la; logic [63:0] sp_ld;
	ram16 #(15) u_ram (.a_clk(clk2x), .a_addr(a[15:1]), .a_we(we & {2{s_ram}}), .a_din(dout), .a_dout(ram_q), .b_clk(clk), .b_addr(15'd0), .b_dout());
	ram16 #(11) u_b0  (.a_clk(clk2x), .a_addr(a[11:1]), .a_we(we & {2{s_b0}}),  .a_din(dout), .a_dout(b0_q),  .b_clk(clk), .b_addr(b0_va), .b_dout(b0_vd));
	ram16 #(11) u_b1  (.a_clk(clk2x), .a_addr(a[11:1]), .a_we(we & {2{s_b1}}),  .a_din(dout), .a_dout(b1_q),  .b_clk(clk), .b_addr(b1_va), .b_dout(b1_vd));
	ram16 #(12) u_fg  (.a_clk(clk2x), .a_addr(a[12:1]), .a_we(we & {2{s_fg}}),  .a_din(dout), .a_dout(fg_q),  .b_clk(clk), .b_addr(fg_va), .b_dout(fg_vd));
	ram16 #(11) u_pal (.a_clk(clk2x), .a_addr(a[11:1]), .a_we(we & {2{s_pal}}), .a_din(dout), .a_dout(pal_q), .b_clk(clk), .b_addr(pal_va), .b_dout(pal_vd));
	// the sprite list, a byte a word, read by the video chip a record at a time
	logic [7:0] spr_q [0:7];
	genvar gi;
	generate for (gi = 0; gi < 8; gi = gi + 1) begin : spr
		ram8 #(9) u (.a_clk(clk2x), .a_addr(a[12:4]), .a_we(we[0] && s_spr && a[3:1] == 3'(gi)), .a_din(dout[7:0]), .a_dout(spr_q[gi]),
			.b_clk(clk), .b_addr(sp_la), .b_we(1'b0), .b_din(8'd0), .b_dout(sp_ld[8*gi +: 8]));
	end endgenerate

	// D80010-D80077
	logic [15:0] regs [0:51]; logic [5:0] ri; logic [15:0] reg_q;
	always_ff @(posedge clk2x) begin
		ri <= 6'(a[6:1] - 6'd8); reg_q <= regs[ri < 52 ? ri : 6'd0];
		if (rst2) for (int i = 0; i < 52; i++) regs[i] <= 0;
		else if (s_reg) begin
			if (we[1]) regs[ri][15:8] <= dout[15:8];
			if (we[0]) regs[ri][7:0]  <= dout[7:0];
		end
	end
	// D80088 coin lockouts and banks, D8008A settings memory, D8008E sample chip reset
	logic [7:0] ctl; logic [2:0] ee;
	always_ff @(posedge clk2x) begin
		if (rst2) begin ctl <= 0; ee <= 0; end
		else if (s_ctl && we[1]) case (a[2:1])
			2'd0: ctl <= dout[15:8];
			2'd1: ee  <= dout[10:8];
			default: ;
		endcase
	end

	// The watchdog (MB3773) wants a falling edge on ctl[7] now and then.
	logic [28:0] wd; logic ck_d;
	always_ff @(posedge clk2x) begin
		ck_d <= ctl[7]; wd_rst <= wd >= 29'd501136000;         // 5 s, as MAME
		if (rst2 || (ck_d && !ctl[7])) wd <= 0; else if (!pause_h) wd <= wd + 29'd1;
	end
	assign dbg_wdog = wd_rst;

	// ------------------------------------------------------- read data
	logic ee_do; logic [7:0] oki_q; logic [15:0] mux;
	always_comb begin
		mux = 16'h0000;
		if (s_rom) mux = rom_w;
		if (s_ram) mux = ram_q;
		if (s_b0)  mux = b0_q;
		if (s_b1)  mux = b1_q;
		if (s_fg)  mux = fg_q;
		if (s_spr) mux = {8'h00, spr_q[a[3:1]]};
		if (s_pal) mux = pal_q;
		if (s_reg && (a[6:4] <= 3'd2 || a[6:4] >= 3'd6)) mux = reg_q;
		if (s_in) case (a[2:1])
			2'd0: mux = dsw;
			2'd2: mux = in0;
			2'd3: mux = {in1[15:10], in1[9:8] | ~ctl[1:0], in1[7:6], ee_do, in1[4:0]};   // the coin lockouts close the slots
			default: ;
		endcase
		if (s_oki) mux = {oki_q, 8'h00};
	end
	always_ff @(posedge clk2x) if (act && rw && !done) di <= mux;

	// ------------------------------------------------------- interrupts
	// 1 vertical blanking, 3 end of a sample, 4 raster. D80021 bit 7 lets 1
	// through and bit 4 lets 4 through; MAME sends both always.
	logic vblank_ev, raster_ev, vd, rd, irq1, irq4, es_irq;
	wire en1 = regs[8][7] || AS_MAME, en4 = regs[8][4] || AS_MAME;
	always_ff @(posedge clk2x) begin
		vd <= vblank_ev; rd <= raster_ev;
		if (iack && a[3:1] == 3'd1) irq1 <= 0;
		if (iack && a[3:1] == 3'd4) irq4 <= 0;
		if (vblank_ev && !vd) begin pause_v <= pause; if (!pause) irq1 <= 1; end
		if (raster_ev && !rd && !pause_v) irq4 <= en4;
		if (!en4) irq4 <= 0;
		if (rst2) begin irq1 <= 0; irq4 <= 0; pause_v <= 0; end
		ipl <= irq4 ? 3'd4 : es_irq ? 3'd3 : (irq1 && en1) ? 3'd1 : 3'd0;
	end

	// ------------------------------------------------- settings memory
	eeprom u_ee (.clk, .reset, .cs(ee[0]), .sk(ee[1]), .di(ee[2]), .dout(ee_do), .changed(nv_changed),
		.hps_a(nv_a), .hps_we(nv_we), .hps_d(nv_d), .hps_q(nv_q));

	// ------------------------------------------------------------- sound
	// writes are held for two clocks, one of the slow clock
	logic [7:0] sd; logic [2:0] sa; logic [2:0] sw, sw_d;
	always_ff @(posedge clk2x) begin
		sw_d <= sw; sw <= 0;
		if (we[1] && s_oki) sw[0] <= 1;
		if (we[1] && s_es)  sw[1] <= 1;
		if (we[1] && s_ctl && a[2:1] == 2'd3) sw[2] <= 1;
		if (we[1]) begin sd <= dout[15:8]; sa <= a[3:1]; end
	end
	wire [2:0] sw2 = sw | sw_d;
	sound #(.AS_MAME(AS_MAME)) u_snd (.clk, .reset(reset || wd_rst), .pause(pause_v), .oki_we(sw2[0]), .es_we(sw2[1]), .es_rst(sw2[2]), .es_a(sa), .din(sd), .oki_q, .es_irq,
		.oki_bank(ctl[5]), .es_bank(ctl[4]), .rom_req(snd_req), .rom_addr(snd_ra), .rom_ok(snd_ok), .rom_data(snd_rd), .out(audio), .dbg_vck());

	// ------------------------------------------------------------- video
	video #(.DIV(DIV), .HT(HT), .VT(VT), .LEAD(LEAD), .AS_MAME(AS_MAME)) u_vid (.clk, .reset, .regs, .hpos, .gfx_bank(ctl[3:2]),
		.b0_va, .b0_vd, .b1_va, .b1_vd, .fg_va, .fg_vd, .sp_la, .sp_ld, .pal_va, .pal_vd,
		.b0_req, .b1_req, .fg_req, .b0_bank, .b1_bank, .b0_ra, .b1_ra, .fg_ra, .b0_ok, .b1_ok, .fg_ok, .tile_rd,
		.sp_req, .sp_ra, .sp_ok, .sp_rd, .vblank_ev, .raster_ev, .ce_pix, .hb, .vb, .hs, .vs, .r, .g, .b, .late, .dbg_words);
endmodule
