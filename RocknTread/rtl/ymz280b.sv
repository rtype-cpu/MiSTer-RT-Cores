// Yamaha YMZ280B: eight voices of 4-bit ADPCM, 8-bit or 16-bit PCM.
// Written from the behaviour documented in MAME's ymz280b.cpp (BSD-3-Clause,
// Aaron Giles) and the chip's register list.
//
// The voices are worked one after the other on each output tick, which runs
// at twice clock/384 (88.2 kHz from 16.9344 MHz). Samples come through a
// 64-bit read port; every voice keeps the word it is playing from.
module ymz280b #(
	parameter int CLK_HZ = 48_000_000,
	parameter int OUT_HZ = 88_200
) (
	input  logic         clk,
	input  logic         reset,
	input  logic         hold,           // added: no output ticks, every voice stays where it is

	input  logic         cs,             // one clock per access
	input  logic         we,
	input  logic         a0,
	input  logic [7:0]   din,
	output logic [7:0]   dout,           // valid the clock after cs
	output logic         busy,           // a memory read-back is on its way

	output logic         mem_req,        // held until mem_ok
	output logic [23:3]  mem_addr,
	input  logic         mem_ok,
	input  logic [63:0]  mem_data,

	output logic signed [15:0] left, right,
	output logic         irq
);
	// ---------------------------------------------------------- registers
	logic [7:0]  sel;
	logic [7:0]  status, irq_mask;
	logic        irq_en, kon_en, ext_en;
	logic [23:0] ext_addr; logic [15:0] ext_hi;
	logic [7:0]  ext_latch;
	assign irq = irq_en && |(status & irq_mask);

	// per voice: settings
	logic [8:0]  fnum [0:7];
	logic [1:0]  mode [0:7];
	logic [7:0]  lvl  [0:7];
	logic [3:0]  pan  [0:7];
	logic [23:0] a_st [0:7], a_ls [0:7], a_le [0:7], a_en [0:7];
	logic [7:0]  loop, kon, play, fresh;   // fresh: key on seen, voice not restarted yet
	// per voice: state, in half bytes for the address
	logic [24:0] pos  [0:7];
	logic signed [15:0] sig [0:7], lsig [0:7], prv [0:7], cur [0:7];
	logic [14:0] stp  [0:7], lstp [0:7];
	logic [7:0]  looped;
	logic [9:0]  frac [0:7];
	logic [63:0] word [0:7]; logic [20:0] wtag [0:7]; logic [7:0] wok;
	logic [7:0]  tail;                     // fading out after the end

	wire [2:0] rv = sel[4:2];
	wire       wr = cs && we && a0;

	always_ff @(posedge clk) begin
		if (cs && !we) dout <= a0 ? status : (ext_en ? ext_latch : 8'hff);
	end

	// ---------------------------------------------------------- output tick
	logic [26:0] acc; logic tick_p;
	wire [27:0] acc_n = {1'b0, acc} + 28'(OUT_HZ);
	always_ff @(posedge clk) begin
		if (hold) tick_p <= 0;
		else if (acc_n >= 28'(CLK_HZ)) begin acc <= 27'(acc_n - 28'(CLK_HZ)); tick_p <= 1; end
		else begin acc <= acc_n[26:0]; tick_p <= 0; end
	end

	// ---------------------------------------------------------- the voices
	typedef enum logic [3:0] {WAIT, CHK, FET, DEC, ST1, ST2, NEXT, ITP, MUL, MIX, OUT, EXT} st_t;
	st_t st;
	logic [1:0] pend;
	logic [2:0] v;
	logic signed [26:0] ml, mr;
	logic signed [16:0] diff;
	logic signed [26:0] itp;
	logic signed [15:0] smp;
	logic signed [24:0] pl, pr;
	logic [7:0]  vl, vr;
	logic [15:0] raw;                       // the bytes at pos
	logic [18:0] sd; logic [23:0] ss;
	logic signed [15:0] nsig; logic [14:0] nstp;
	logic        ext_pend, idle_v;

	wire [23:0] ba  = pos[v][24:1];
	wire [20:0] tag = ba[23:3];
	wire        hit = wok[v] && wtag[v] == tag;
	wire [7:0]  byt = word[v][8*ba[2:0] +: 8];
	wire [7:0]  byt1 = word[v][8*(ba[2:0] | 3'd1) +: 8];
	wire [3:0]  nib = pos[v][0] ? byt[3:0] : byt[7:4];
	function automatic logic [9:0] scale(input logic [2:0] n);
		case (n) 3'd4: scale = 10'h133; 3'd5: scale = 10'h199; 3'd6: scale = 10'h200; 3'd7: scale = 10'h266; default: scale = 10'h0e6; endcase
	endfunction
	function automatic logic signed [15:0] clip16(input logic signed [26:0] x);
		clip16 = (x > 27'sd32767) ? 16'sh7fff : (x < -27'sd32768) ? 16'sh8000 : x[15:0];
	endfunction
	wire signed [19:0] nsum = nib_r[3] ? 20'(sig[v]) - $signed({4'b0, sd[18:3]}) : 20'(sig[v]) + $signed({4'b0, sd[18:3]});
	logic [3:0] nib_r;
	// level * k / 7 without a divider: exact for every product up to 255 * 7
	function automatic logic [7:0] sev(input logic [7:0] l, input logic [2:0] k);
		logic [10:0] p; logic [24:0] q;
		p = l * k; q = p * 14'd9363; sev = 8'(q >> 16);
	endfunction
	wire [24:0] pnx = pos[v] + (mode[v] == 1 ? 25'd1 : mode[v] == 2 ? 25'd2 : 25'd4);
	wire        at_loop = (pnx == {a_ls[v], 1'b0}) && !looped[v];
	wire        wrap = loop[v] && kon[v] && (pnx >= {a_le[v], 1'b0});
	wire [24:0] pn2 = wrap ? {a_ls[v], 1'b0} : pnx;
	wire        done = (pn2 >= {a_en[v], 1'b0});

	always_ff @(posedge clk) begin
		if (reset) begin
			sel <= 0; status <= 0; irq_mask <= 0; irq_en <= 0; kon_en <= 0; ext_en <= 0;
			loop <= 0; kon <= 0; play <= 0; fresh <= 0; tail <= 0; wok <= 0; looped <= 0;
			st <= WAIT; pend <= 0; mem_req <= 0; left <= 0; right <= 0; ext_pend <= 0; v <= 0;
			for (int i = 0; i < 8; i++) begin
				fnum[i] <= 0; mode[i] <= 0; lvl[i] <= 0; pan[i] <= 0; a_st[i] <= 0; a_ls[i] <= 0; a_le[i] <= 0; a_en[i] <= 0;
				prv[i] <= 0; cur[i] <= 0; frac[i] <= 10'd512; pos[i] <= 0; sig[i] <= 0; stp[i] <= 15'h7f; lsig[i] <= 0; lstp[i] <= 15'h7f;
			end
		end else begin
			if (tick_p && pend != 3) pend <= pend + 2'd1;

			case (st)
				WAIT: if (ext_pend) begin mem_req <= 1; mem_addr <= ext_addr[23:3]; st <= EXT; end
				      else if (pend != 0) begin
				      	pend <= pend - 2'd1 + 2'(tick_p); v <= 0; ml <= 0; mr <= 0; st <= CHK;
				      end
				EXT: if (mem_ok) begin mem_req <= 0; ext_latch <= mem_data[8*ext_addr[2:0] +: 8]; ext_pend <= 0; st <= WAIT; end

				CHK: begin
					idle_v <= 0;
					if (fresh[v]) begin
						fresh[v] <= 0; pos[v] <= {a_st[v], 1'b0}; sig[v] <= 0; lsig[v] <= 0; stp[v] <= 15'h7f; lstp[v] <= 15'h7f;
						looped[v] <= 0; tail[v] <= 0; wok[v] <= 0;
					end
					if (!play[v] && !tail[v] && cur[v] == 0 && prv[v] == 0) begin frac[v] <= 10'd512; idle_v <= 1; st <= ITP; end
					else if (frac[v][9]) begin
						frac[v] <= frac[v] - 10'd512; prv[v] <= cur[v];
						st <= play[v] ? FET : ST2;
					end else st <= ITP;
				end
				FET: if (hit) begin nib_r <= nib; raw <= {byt1, byt}; st <= DEC; mem_req <= 0; end
				     else if (mem_ok) begin word[v] <= mem_data; wtag[v] <= mem_addr; wok[v] <= 1; mem_req <= 0; end
				     else begin mem_req <= 1; mem_addr <= tag; end
				DEC: begin
					sd <= 19'(stp[v] * {nib_r[2:0], 1'b1});
					ss <= 24'(stp[v] * scale(nib_r[2:0]));
					st <= ST1;
				end
				ST1: begin
					nsig <= mode[v] == 1 ? clip16(27'(nsum)) : mode[v] == 2 ? {raw[7:0], 8'd0} : raw;
					nstp <= ss[23:8] > 16'h6000 ? 15'h6000 : ss[23:8] < 16'h007f ? 15'h007f : ss[22:8];
					st <= NEXT;
				end
				NEXT: begin
					cur[v] <= nsig;
					if (mode[v] == 1) begin
						if (loop[v] && at_loop) begin lsig[v] <= nsig; lstp[v] <= nstp; end
						if (wrap) begin
							sig[v] <= at_loop ? nsig : lsig[v]; stp[v] <= at_loop ? nstp : lstp[v]; looped[v] <= 1;
						end else begin sig[v] <= nsig; stp[v] <= nstp; end
					end
					pos[v] <= pn2;
					if (done && !fresh[v]) begin play[v] <= 0; tail[v] <= 1; status[v] <= 1; end
					st <= ITP;
				end
				ST2: begin                              // nothing playing: silence, or fade after the end
					if (tail[v] && cur[v] != 0) cur[v] <= fade(cur[v]);
					else begin cur[v] <= 0; tail[v] <= 0; end
					st <= ITP;
				end
				ITP: begin
					diff <= 17'(cur[v]) - 17'(prv[v]);
					vl <= pan[v] <= 8 ? lvl[v] : sev(lvl[v], 3'(4'd15 - pan[v]));
					vr <= pan[v] >= 8 ? lvl[v] : pan[v] == 0 ? 8'd0 : sev(lvl[v], 3'(pan[v] - 4'd1));
					st <= MUL;
				end
				MUL: begin itp <= diff * $signed({1'b0, frac[v][8:0]}); st <= MIX; end
				MIX: begin
					smp <= 16'(17'(prv[v]) + 17'(itp >>> 9));
					frac[v] <= idle_v ? frac[v] : frac[v] + 10'(mode[v] == 1 ? {1'b0, fnum[v][7:0]} : fnum[v]) + 10'd1;
					st <= OUT;
				end
				OUT: begin
					ml <= ml + 27'(p1l >>> 1); mr <= mr + 27'(p1r >>> 1);
					v <= v + 3'd1;
					st <= (v == 7) ? WAIT : CHK;
					if (v == 7) begin
						left  <= clip16((ml + 27'(p1l >>> 1)) >>> 8);
						right <= clip16((mr + 27'(p1r >>> 1)) >>> 8);
					end
				end
				default: st <= WAIT;
			endcase

			// status reads clear it
			if (cs && !we && a0) begin
				status <= 0;
				if (st == NEXT && done && !fresh[v]) status[v] <= 1;
			end
			if (cs && !we && !a0 && ext_en) begin
				ext_addr <= ext_addr + 24'd1; ext_pend <= 1;
			end
			if (cs && we && !a0) sel <= din;
			if (wr) begin
				if (!sel[7]) case ({sel[6:5], sel[1:0]})
					4'b0000: fnum[rv][7:0] <= din;
					4'b0001: begin
						fnum[rv][8] <= din[0]; loop[rv] <= din[4];
						if (din[6:5] != 0) mode[rv] <= din[6:5];
						kon[rv] <= din[7] && din[6:5] != 0;
						if (!kon[rv] && din[7] && din[6:5] != 0) begin
							if (kon_en) begin play[rv] <= 1; fresh[rv] <= 1; end
						end else if (kon[rv] && !(din[7] && din[6:5] != 0)) begin play[rv] <= 0; tail[rv] <= 0; end
					end
					4'b0010: lvl[rv] <= din;
					4'b0011: pan[rv] <= din[3:0];
					4'b0100: a_st[rv][23:16] <= din;
					4'b0101: a_ls[rv][23:16] <= din;
					4'b0110: a_le[rv][23:16] <= din;
					4'b0111: a_en[rv][23:16] <= din;
					4'b1000: a_st[rv][15:8] <= din;
					4'b1001: a_ls[rv][15:8] <= din;
					4'b1010: a_le[rv][15:8] <= din;
					4'b1011: a_en[rv][15:8] <= din;
					4'b1100: a_st[rv][7:0] <= din;
					4'b1101: a_ls[rv][7:0] <= din;
					4'b1110: a_le[rv][7:0] <= din;
					4'b1111: a_en[rv][7:0] <= din;
				endcase
				else case (sel)
					8'h84: ext_hi[15:8] <= din;
					8'h85: ext_hi[7:0]  <= din;
					8'h86: begin ext_addr <= {ext_hi, din}; if (ext_en) ext_pend <= 1; end
					8'hfe: irq_mask <= din;
					8'hff: begin
						ext_en <= din[6]; irq_en <= din[4]; kon_en <= din[7];
						if (kon_en && !din[7]) begin play <= 0; tail <= 0; end
						else if (!kon_en && din[7]) play <= play | (kon & loop);
					end
					default: ;
				endcase
			end
		end
	end
	function automatic logic signed [15:0] fade(input logic signed [15:0] x);
		logic [19:0] m;
		m = 20'(x); if (x < 0) m = 20'd0 - m; m = (m * 5'd15) >> 4;
		fade = x < 0 ? 16'd0 - m[15:0] : m[15:0];
	endfunction
	wire signed [24:0] p1l = smp * $signed({1'b0, vl});
	wire signed [24:0] p1r = smp * $signed({1'b0, vr});
	assign busy = ext_pend;
endmodule
