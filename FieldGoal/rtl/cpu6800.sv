//============================================================================
//  6800 processor (68A00, MB8861E without its five extra instructions)
//
//  One "ce" for each cycle of the processor. Address, vma, rw and dout belong
//  to the cycle that the ce ends, din is taken with it. The order of the bus
//  cycles, those without a valid address included, is the one in the tables of
//  the data sheet. Codes that the data sheet doesn't list do nothing.
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cpu6800
(
	input             clk,
	input             ce,
	input             reset,
	input             irq,        // level
	input             nmi,        // rising edge
	input       [7:0] din,
	output reg [15:0] addr,
	output reg  [7:0] dout,
	output reg        rw,         // 1 read
	output reg        vma,
	output            sync        // the cycle fetches an instruction
);

localparam [4:0]
	FETCH = 0, NEXT = 1, OPLO = 2, IDX1 = 3, IDX2 = 4, WAITW = 5, RDHI = 6, RDLO = 7, MODIFY = 8, WRITE = 9, WRLO = 10,
	IDLE = 11, PUSH = 12, VEC0 = 13, VECH = 14, VECL = 15, PULL = 16, PULLD = 17, CALL = 18, CALL2 = 19, WAITI = 20, RESET = 21, SPARE = 22;

reg  [4:0] st;
reg  [3:0] n;                     // cycles left in IDLE, byte in PUSH and PULL
reg  [7:0] ir, a, b, t, mdat;
reg [15:0] x, sp, pc, ea;
reg        h, i, nf, z, v, c;
reg        nmi_l, nmi_p, intr, wai;
reg  [1:0] vec;                   // 0 IRQ, 1 SWI, 2 NMI, 3 reset
reg        taken;

wire [7:0] cc = {2'b11, h, i, nf, z, v, c};
assign     sync = st == FETCH && !intr;

// kinds of instruction
wire       mem2   = ir[7];                          // 80-FF: accumulator and memory
wire [1:0] mode   = ir[5:4];                        // 0 immediate, 1 direct, 2 indexed, 3 extended
wire [3:0] op     = ir[3:0];
wire       is_bsr = ir == 8'h8D;
wire       is_jsr = ir == 8'hAD || ir == 8'hBD;
wire       is_sta = mem2 && op == 4'h7;
wire       is_stw = mem2 && op == 4'hF;             // STS, STX
wire       is_16  = mem2 && (op == 4'hE || (op == 4'hC && !ir[6]));   // CPX, LDS, LDX
wire       is_rmw = ir[7:5] == 3'b011;              // 60-7F
wire       is_jmp = is_rmw && op == 4'hE;
wire       is_bra = ir[7:4] == 4'h2;

reg cond;
always @(*) begin
	case (ir[3:1])
		0: cond = 1;
		1: cond = ~(c | z);
		2: cond = ~c;
		3: cond = ~z;
		4: cond = ~v;
		5: cond = ~nf;
		6: cond = ~(nf ^ v);
		7: cond = ~(z | (nf ^ v));
	endcase
	if (ir[0]) cond = ~cond;
end

// two operand arithmetic: r = acc (op) din, for the accumulator that ir[6] names
wire [7:0] acc = ir[6] ? b : a;
reg  [8:0] r9;
reg  [7:0] r2;
reg        nh, nv, nc, wr2;
wire [4:0] half = {1'b0, acc[3:0]} + {1'b0, din[3:0]} + {4'd0, (op == 4'h9) & c};
always @(*) begin
	r9 = 0; nh = h; nv = 0; nc = c; wr2 = 1;
	case (op)
		4'h0, 4'h1, 4'h2: begin
			r9 = {1'b0, acc} - {1'b0, din} - {8'd0, (op == 4'h2) & c};
			nv = (acc[7] ^ din[7]) & (acc[7] ^ r9[7]); nc = r9[8]; wr2 = op != 4'h1;
		end
		4'h4: r9 = {1'b0, acc & din};
		4'h5: begin r9 = {1'b0, acc & din}; wr2 = 0; end
		4'h6: r9 = {1'b0, din};
		4'h8: r9 = {1'b0, acc ^ din};
		4'hA: r9 = {1'b0, acc | din};
		4'h9, 4'hB: begin
			r9 = {1'b0, acc} + {1'b0, din} + {8'd0, (op == 4'h9) & c};
			nv = ~(acc[7] ^ din[7]) & (acc[7] ^ r9[7]); nc = r9[8]; nh = half[4];
		end
		default: wr2 = 0;
	endcase
	r2 = r9[7:0];
end
wire two_ok = op != 4'h3 && op != 4'h7 && op < 4'hC;

// one operand arithmetic, on an accumulator (40-5F) or on the byte read (60-7F)
wire [7:0] s1 = ir[5] ? mdat : ir[4] ? b : a;
reg  [7:0] r1;
reg        v1, c1, ok1;
always @(*) begin
	r1 = s1; v1 = 0; c1 = c; ok1 = 1;
	case (op)
		4'h0: begin r1 = -s1; v1 = r1 == 8'h80; c1 = r1 != 0; end
		4'h3: begin r1 = ~s1; c1 = 1; end
		4'h4: begin r1 = {1'b0, s1[7:1]};  c1 = s1[0]; v1 = c1; end
		4'h6: begin r1 = {c, s1[7:1]};     c1 = s1[0]; v1 = c ^ c1; end
		4'h7: begin r1 = {s1[7], s1[7:1]}; c1 = s1[0]; v1 = s1[7] ^ c1; end
		4'h8: begin r1 = {s1[6:0], 1'b0};  c1 = s1[7]; v1 = s1[6] ^ c1; end
		4'h9: begin r1 = {s1[6:0], c};     c1 = s1[7]; v1 = s1[6] ^ c1; end
		4'hA: begin r1 = s1 - 8'd1; v1 = r1 == 8'h7F; end
		4'hC: begin r1 = s1 + 8'd1; v1 = r1 == 8'h80; end
		4'hD: c1 = 0;
		4'hF: begin r1 = 0; c1 = 0; end
		default: ok1 = 0;
	endcase
end

// decimal adjust
wire       daa_l = h || a[3:0] > 4'd9;
wire       daa_h = c || a[7:4] > 4'd9 || (a[7:4] == 4'd9 && a[3:0] > 4'd9);
wire [7:0] daa_r = a + {1'b0, {2{daa_h}}, 2'b00, {2{daa_l}}, 1'b0};

wire [7:0] hi_cmp = x[15:8] - t;
wire [15:0] ea_idx = x + {8'd0, t};
wire [15:0] w16  = ir[6] ? x : sp;      // STX, STS
wire [15:0] pc1  = pc + 16'd1;

// the accumulator byte A or B and the flags of the instructions with two operands
task do_two;
	begin
		if (two_ok) begin
			if (wr2) begin if (ir[6]) b <= r2; else a <= r2; end
			h <= nh; nf <= r2[7]; z <= r2 == 0; v <= nv; c <= nc;
		end
	end
endtask
task rd(input [15:0] ad); begin addr <= ad; vma <= 1; rw <= 1; end endtask
task no(input [15:0] ad); begin addr <= ad; vma <= 0; rw <= 1; end endtask
task wr(input [15:0] ad, input [7:0] d); begin addr <= ad; vma <= 1; rw <= 0; dout <= d; end endtask
// the last cycle of an instruction: go on at address ad
task go(input [15:0] ad); begin pc <= ad; rd(ad); st <= FETCH; intr <= nmi_p | (irq & ~i); end endtask

// what an effective address is used for; ad is known now, rd_ok: the next cycle can use it
task use_ea(input [15:0] ad);
	begin
		ea <= ad;
		if (is_jmp) go(ad);
		else if (is_sta | is_stw) begin no(ad); st <= WAITW; end
		else begin rd(ad); st <= (is_16) ? RDHI : RDLO; end
	end
endtask

function [7:0] stacked(input [3:0] k);
	case (k)
		0: stacked = pc[7:0];
		1: stacked = pc[15:8];
		2: stacked = x[7:0];
		3: stacked = x[15:8];
		4: stacked = a;
		5: stacked = b;
		default: stacked = cc;
	endcase
endfunction

always @(posedge clk) begin
	if (ce) case (st)

	RESET: begin rd(16'hFFFE); vec <= 3; i <= 1; st <= VECH; end

	FETCH: begin
		ir <= din;
		if (intr) begin rd(pc); st <= NEXT; end               // the instruction is dropped
		else begin pc <= pc1; rd(pc1); st <= NEXT; end
	end

	NEXT: begin
		t <= din;
		if (intr) begin                                       // IRQ and NMI: registers on the stack
			vec <= nmi_p ? 2'd2 : 2'd0; if (nmi_p) nmi_p <= 0;
			wr(sp, pc[7:0]); sp <= sp - 1'd1; n <= 1; wai <= 0; st <= PUSH;
		end
		else if (mem2) begin
			case (mode)
				0: if (is_bsr) begin pc <= pc1; no(pc1); st <= CALL; end
				   else if (is_16) begin pc <= pc1; rd(pc1); st <= OPLO; end
				   else begin do_two; go(pc1); end
				1: begin pc <= pc1; use_ea({8'd0, din}); if (ir == 8'h9D) go(pc1); end
				2: begin pc <= pc1; no(x); st <= is_jsr ? CALL : IDX1; end
				3: begin pc <= pc1; rd(pc1); st <= OPLO; end
			endcase
		end
		else if (is_rmw) begin
			pc <= pc1;
			if (ir[4]) begin rd(pc1); st <= OPLO; end
			else begin no(x); st <= IDX1; end
		end
		else if (ir[7:5] == 3'b010) begin                     // 40-5F
			if (ok1) begin if (ir[4]) b <= r1; else a <= r1; nf <= r1[7]; z <= r1 == 0; v <= v1; c <= c1; end
			go(pc);
		end
		else if (is_bra) begin pc <= pc1; no(pc1); taken <= cond & (ir != 8'h21); n <= 1; st <= IDLE; end
		else if (ir[7:4] == 4'h3) case (op)
			4'h0, 4'h1, 4'h4, 4'h5: begin no(sp); n <= 1; st <= IDLE; end    // TSX, INS, DES, TXS
			4'h2, 4'h3: begin no(sp); sp <= sp + 1'd1; st <= PULLD; end      // PUL
			4'h6: begin wr(sp, a); sp <= sp - 1'd1; n <= 0; st <= IDLE; end  // PSH
			4'h7: begin wr(sp, b); sp <= sp - 1'd1; n <= 0; st <= IDLE; end
			4'h9: begin no(sp); sp <= sp + 1'd1; n <= 5; st <= PULLD; end    // RTS
			4'hB: begin no(sp); sp <= sp + 1'd1; n <= 0; st <= PULLD; end    // RTI
			4'hE, 4'hF: begin wr(sp, pc[7:0]); sp <= sp - 1'd1; n <= 1; wai <= ir == 8'h3E; vec <= 1; st <= PUSH; end
			default: go(pc);
		endcase
		else begin                                            // 00-1F
			case (ir)
				8'h06: begin {h, i, nf, z, v, c} <= a[5:0]; end
				8'h07: a <= cc;
				8'h08, 8'h09: ;
				8'h0A: v <= 0;
				8'h0B: v <= 1;
				8'h0C: c <= 0;
				8'h0D: c <= 1;
				8'h0E: i <= 0;
				8'h0F: i <= 1;
				8'h10: begin a <= a - b; nf <= sba[7]; z <= sba[7:0] == 0; v <= (a[7] ^ b[7]) & (a[7] ^ sba[7]); c <= sba[8]; end
				8'h11: begin             nf <= sba[7]; z <= sba[7:0] == 0; v <= (a[7] ^ b[7]) & (a[7] ^ sba[7]); c <= sba[8]; end
				8'h16: begin b <= a; nf <= a[7]; z <= a == 0; v <= 0; end
				8'h17: begin a <= b; nf <= b[7]; z <= b == 0; v <= 0; end
				8'h19: begin a <= daa_r; nf <= daa_r[7]; z <= daa_r == 0; c <= daa_h; v <= 0; end
				8'h1B: begin a <= aba[7:0]; nf <= aba[7]; z <= aba[7:0] == 0; v <= ~(a[7] ^ b[7]) & (a[7] ^ aba[7]); c <= aba[8];
				             h <= abah[4]; end
				default: ;
			endcase
			if (ir == 8'h08 || ir == 8'h09) begin no(x); n <= 1; st <= IDLE; end
			else go(pc);
			// the mask counts from the next instruction on
			if (ir == 8'h0F) intr <= nmi_p;
			if (ir == 8'h06 && a[4]) intr <= nmi_p;
		end
	end

	OPLO: begin                                                // second byte of an address or of a 16 bit operand
		pc <= pc1; mdat <= din;
		if (mode == 0) begin
			load16({t, din}); go(pc1);
		end
		else if (is_jsr) begin ea <= {t, din}; rd({t, din}); st <= CALL; end
		else use_ea({t, din});
	end

	IDX1: begin no(ea_idx); ea <= ea_idx; st <= IDX2; end
	IDX2: use_ea(ea);

	RDHI: begin t <= din; rd(ea + 16'd1); st <= SPARE; end
	SPARE: begin load16({t, din}); go(pc); end

	RDLO: begin
		mdat <= din;
		if (is_rmw) begin no(ea); st <= MODIFY; end
		else begin do_two; go(pc); end
	end
	MODIFY: begin
		if (ok1) begin nf <= r1[7]; z <= r1 == 0; v <= v1; c <= c1; end
		if (op == 4'hD || !ok1) no(ea); else wr(ea, r1);
		st <= WRITE;
	end
	WRITE: go(pc);

	WAITW: begin
		if (is_sta) begin
			wr(ea, acc); nf <= acc[7]; z <= acc == 0; v <= 0; st <= WRITE;
		end
		else begin
			wr(ea, w16[15:8]); nf <= w16[15]; z <= w16 == 0; v <= 0; st <= WRLO;
		end
	end
	WRLO: begin wr(ea + 16'd1, w16[7:0]); st <= WRITE; end

	IDLE: begin
		if (n != 0) begin n <= n - 1'd1; no(is_bra ? pc : addr); end
		else begin
			case (ir)
				8'h08: begin x <= x + 1'd1; z <= x == 16'hFFFF; end
				8'h09: begin x <= x - 1'd1; z <= x == 16'h0001; end
				8'h30: x <= sp + 1'd1;
				8'h31: sp <= sp + 1'd1;
				8'h34: sp <= sp - 1'd1;
				8'h35: sp <= x - 1'd1;
				default: ;
			endcase
			// PSH has one more cycle after its write
			if (ir[7:1] == 7'b0011011 && !rw) begin no(sp); end
			else if (is_bra) go(taken ? pc + {{8{t[7]}}, t} : pc);
			else if (is_jsr | is_bsr) go(is_bsr ? pc + {{8{t[7]}}, t} : ea);
			else go(pc);
		end
	end

	// BSR and JSR n,X come here in the cycle without address, JSR extended while it reads the first byte of the routine
	CALL:  begin wr(sp, pc[7:0]); sp <= sp - 1'd1; if (ir == 8'hAD) ea <= ea_idx; st <= CALL2; end
	CALL2: begin
		if (!n[3]) begin wr(sp, pc[15:8]); sp <= sp - 1'd1; n <= 4'd8; end
		else begin no(sp); n <= 4'd2; st <= IDLE; end
		if (n[3] && ir == 8'hBD) n <= 4'd2;
	end

	PUSH: begin                                                // the byte n - 1 was written in this cycle
		if (n != 7) begin wr(sp, stacked(n)); sp <= sp - 1'd1; n <= n + 1'd1; end
		else if (wai) begin no(sp); st <= WAITI; end
		else begin no(sp); st <= VEC0; end
	end
	WAITI: if (nmi_p | (irq & ~i)) begin vec <= nmi_p ? 2'd2 : 2'd0; if (nmi_p) nmi_p <= 0; st <= VEC0; end
	VEC0:  begin i <= 1; rd({13'h1FFF, vec == 0 ? 3'd0 : vec == 1 ? 3'd2 : 3'd4}); st <= VECH; end
	VECH:  begin t <= din; rd(addr + 16'd1); st <= VECL; end
	VECL:  begin go({t, din}); if (!nmi_p) intr <= 0; end

	PULLD: begin                                               // the stack pointer was raised, now read
		rd(sp); st <= PULL;
	end
	PULL: begin
		if (ir[3:1] == 3'b001) begin if (ir[0]) b <= din; else a <= din; go(pc); end   // PUL
		else begin
			case (n)
				0: {h, i, nf, z, v, c} <= din[5:0];
				1: b <= din;
				2: a <= din;
				3: x[15:8] <= din;
				4: x[7:0] <= din;
				5: t <= din;
				default: ;
			endcase
			if (n == 6) go({t, din});
			else begin n <= n + 1'd1; sp <= sp + 1'd1; rd(sp + 16'd1); end
		end
	end
	default: st <= RESET;
	endcase

	if (ce && st == FETCH) n <= 0;

	nmi_l <= nmi;
	if (nmi & ~nmi_l) nmi_p <= 1;

	if (reset) begin
		st <= RESET; vma <= 0; rw <= 1; addr <= 16'hFFFE; i <= 1; nmi_p <= 0; nmi_l <= nmi; intr <= 0; wai <= 0; n <= 0;
		{h, nf, z, v, c} <= 0; a <= 0; b <= 0; x <= 0; sp <= 0; dout <= 0; pc <= 0; ir <= 0;
	end
end

wire [8:0] sba  = {1'b0, a} - {1'b0, b};
wire [8:0] aba  = {1'b0, a} + {1'b0, b};
wire [4:0] abah = {1'b0, a[3:0]} + {1'b0, b[3:0]};

// CPX compares the high bytes for N and V, all 16 bits for Z
task load16(input [15:0] d);
	begin
		if (op == 4'hC) begin
			z <= x == d; nf <= cmp_hi(x[15:8], d[15:8]) >> 7; v <= (x[15] ^ d[15]) & (x[15] ^ (cmp_hi(x[15:8], d[15:8]) >> 7));
		end
		else begin
			if (ir[6]) x <= d; else sp <= d;
			nf <= d[15]; z <= d == 0; v <= 0;
		end
	end
endtask
function [7:0] cmp_hi(input [7:0] p, input [7:0] q); cmp_hi = p - q; endfunction

endmodule
