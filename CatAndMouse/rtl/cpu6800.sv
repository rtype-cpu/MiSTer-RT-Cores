//============================================================================
//  MC6800 processor, written for this core from the Motorola data sheet
//
//  Every instruction takes the number of cycles given in the data sheet, with
//  reads and writes in the cycles of its cycle-by-cycle table. One cycle passes
//  for each clock with ce high. The address, rw and dout are valid for the whole
//  cycle, din is taken at its end.
//
//  Not included: HALT, TSC and DBE. Undefined codes act as a 2 cycle NOP.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cpu6800
(
	input             clk,
	input             ce,
	input             reset_n,
	input             irq_n,
	input             nmi_n,

	output reg [15:0] addr,
	output reg        rw,       // 1 read, 0 write
	output reg        vma,      // the address is meant
	output reg  [7:0] dout,
	input       [7:0] din,
	output            sync      // first cycle of an instruction
);

reg [15:0] pc = 0, sp = 0, x = 0, ea = 0;
reg  [7:0] a = 0, b = 0, ir = 8'h01, tmp = 0;
reg        fh = 0, fi = 1, fn = 0, fz = 0, fv = 0, fc = 0;
reg  [3:0] t = 0;
reg        intr = 0;       // the instruction in progress is an interrupt
reg        waiting = 0;    // WAI has saved the registers
reg  [1:0] vec = 0;        // 0 IRQ, 1 SWI, 2 NMI, 3 reset
reg        start = 1;      // reset sequence

reg nmi_old = 1, nmi_pend = 0, nmi_ack;
always @(posedge clk) begin
	nmi_old <= nmi_n;
	if (nmi_old && !nmi_n) nmi_pend <= 1;
	else if (ce && nmi_ack) nmi_pend <= 0;
	if (!reset_n) nmi_pend <= 0;
end

assign sync = (t == 0) && !intr && !start && !waiting;

wire [7:0] cc = {2'b11, fh, fi, fn, fz, fv, fc};

////////////////////   DECODE   ////////////////////

wire [3:0] hi = ir[7:4], lo = ir[3:0];
wire is_branch = (hi == 4'h2);
wire is_acc    = (hi == 4'h4) || (hi == 4'h5);        // on A or B
wire is_rmw    = (hi == 4'h6) || (hi == 4'h7);        // on memory
wire is_alu    = ir[7];
wire idx       = (hi == 4'h6) || (is_alu && ir[5:4] == 2'b10);
wire ext       = (hi == 4'h7) || (is_alu && ir[5:4] == 2'b11);
wire dir       = is_alu && ir[5:4] == 2'b01;
wire imm       = is_alu && ir[5:4] == 2'b00;
wire is_sta    = is_alu && lo == 4'h7 && !imm;
wire is_st16   = is_alu && lo == 4'hF && !imm;
wire is_ld16   = is_alu && (lo == 4'hE || (lo == 4'hC && !ir[6]));
wire is_bsr    = (ir == 8'h8D);
wire is_jsr    = (ir == 8'hAD) || (ir == 8'hBD);
wire is_undef  = is_alu && ((imm && (lo == 4'h7 || lo == 4'hF)) || (ir[6] && lo[3:1] == 3'b110) || ir == 8'h9D);
wire is_jmp    = is_rmw && lo == 4'hE;
wire op_ok     = (lo == 0) || (lo == 3) || (lo == 4) || (lo >= 6 && lo != 4'hB && lo != 4'hE);  // NEG .. CLR
wire is_long   = (ir[7:1] == 7'h04) || (ir == 8'h30) || (ir == 8'h31) || (ir == 8'h34) || (ir == 8'h35);
wire is_push   = (ir[7:1] == 7'h1B), is_pull = (ir[7:1] == 7'h19);

reg taken;
always @(*) begin
	case (ir[3:1])
		3'd0: taken = 1;
		3'd1: taken = ~(fc | fz);
		3'd2: taken = ~fc;
		3'd3: taken = ~fz;
		3'd4: taken = ~fv;
		3'd5: taken = ~fn;
		3'd6: taken = ~(fn ^ fv);
		3'd7: taken = ~(fz | (fn ^ fv));
	endcase
	if (ir[0]) taken = ~taken;
end

////////////////////   ARITHMETIC   ////////////////////

// Two operands. op as in the low 4 bits of the codes 80 to FF.
reg  [7:0] p, q, r2;
reg  [3:0] op2;
reg        c2, v2, h2;
always @(*) begin : two
	reg [8:0] s; reg [4:0] n;
	p = ir[6] ? b : a; q = din; op2 = lo;
	if (ir == 8'h1B) begin p = a; q = b; op2 = 4'hB; end
	if (ir == 8'h10) begin p = a; q = b; op2 = 4'h0; end
	if (ir == 8'h11) begin p = a; q = b; op2 = 4'h1; end
	s = {1'b0, p}; c2 = fc; v2 = 0; h2 = fh; n = 0;
	case (op2)
		4'h0, 4'h1, 4'h2: begin
			s  = {1'b0, p} - {1'b0, q} - {8'd0, (op2 == 4'h2) & fc};
			c2 = s[8]; v2 = (p[7] ^ q[7]) & (p[7] ^ s[7]);
		end
		4'h4, 4'h5: s = {1'b0, p & q};
		4'h6: s = {1'b0, q};
		4'h8: s = {1'b0, p ^ q};
		4'hA: s = {1'b0, p | q};
		4'h9, 4'hB: begin
			n  = {1'b0, p[3:0]} + {1'b0, q[3:0]} + {4'd0, (op2 == 4'h9) & fc};
			s  = {1'b0, p} + {1'b0, q} + {8'd0, (op2 == 4'h9) & fc};
			c2 = s[8]; v2 = ~(p[7] ^ q[7]) & (p[7] ^ s[7]); h2 = n[4];
		end
		default: ;
	endcase
	r2 = s[7:0];
end

// One operand. op as in the low 4 bits of the codes 40 to 7F.
reg [7:0] m, r1;
reg       c1, v1;
always @(*) begin
	m  = (hi == 4'h4) ? a : (hi == 4'h5) ? b : tmp;
	r1 = m; c1 = fc; v1 = fv;
	case (lo)
		4'h0: begin r1 = -m; v1 = (r1 == 8'h80); c1 = (r1 != 0); end
		4'h3: begin r1 = ~m; v1 = 0; c1 = 1; end
		4'h4: begin r1 = {1'b0, m[7:1]}; c1 = m[0]; v1 = r1[7] ^ c1; end
		4'h6: begin r1 = {fc, m[7:1]};   c1 = m[0]; v1 = r1[7] ^ c1; end
		4'h7: begin r1 = {m[7], m[7:1]}; c1 = m[0]; v1 = r1[7] ^ c1; end
		4'h8: begin r1 = {m[6:0], 1'b0}; c1 = m[7]; v1 = r1[7] ^ c1; end
		4'h9: begin r1 = {m[6:0], fc};   c1 = m[7]; v1 = r1[7] ^ c1; end
		4'hA: begin r1 = m - 1'd1; v1 = (m == 8'h80); end
		4'hC: begin r1 = m + 1'd1; v1 = (m == 8'h7F); end
		4'hD: begin v1 = 0; c1 = 0; end
		4'hF: begin r1 = 0; v1 = 0; c1 = 0; end
		default: ;
	endcase
end

// Decimal adjust
reg [7:0] daa_add;
reg       daa_c;
always @(*) begin
	daa_add = 0; daa_c = fc;
	if (fh || a[3:0] > 9) daa_add[3:0] = 4'd6;
	if (fc || a[7:4] > 9 || (a[7:4] > 8 && a[3:0] > 9)) begin daa_add[7:4] = 4'd6; daa_c = 1; end
end
wire [7:0] daa = a + daa_add;

wire [15:0] wide = {tmp, din};
wire  [7:0] cpx_hi = x[15:8] - tmp;
wire [15:0] st16 = ir[6] ? x : sp;
wire [15:0] rel  = {{8{tmp[7]}}, tmp};

////////////////////   BUS   ////////////////////

// Cycle in which the operand is read or written, by addressing mode
wire [3:0] tm = idx ? 4'd4 : ext ? 4'd3 : dir ? 4'd2 : 4'd1;

always @(*) begin
	addr = pc; rw = 1; vma = 1; dout = 8'h00;
	if (start) begin
		addr = {15'h7FFF, t[0]};
		vma  = (t >= 4'd2);
	end
	else if (waiting) begin
		addr = sp; vma = 0;
		if (t >= 4'd2) begin addr = {13'h1FFF, vec, t[0]}; vma = 1; end
	end
	else if (t < 2) ;                                     // code, next byte
	else if (intr || ir == 8'h3F || ir == 8'h3E) begin
		addr = sp;
		case (t)
			4'd2: begin rw = 0; dout = pc[7:0]; end
			4'd3: begin rw = 0; dout = pc[15:8]; end
			4'd4: begin rw = 0; dout = x[7:0]; end
			4'd5: begin rw = 0; dout = x[15:8]; end
			4'd6: begin rw = 0; dout = a; end
			4'd7: begin rw = 0; dout = b; end
			4'd8: begin rw = 0; dout = cc; end
			4'd9: vma = 0;
			default: addr = {13'h1FFF, vec, t[0]};
		endcase
	end
	else if (is_push) begin
		addr = sp;
		if (t == 2) begin rw = 0; dout = ir[0] ? b : a; end
		else vma = 0;
	end
	else if (is_pull || ir == 8'h39 || ir == 8'h3B) begin
		addr = sp; vma = (t != 2);
	end
	else if (is_branch || is_long) vma = 0;
	else if (is_bsr || is_jsr) begin
		if (ext && t == 2) ;
		else if (ext && t == 3) addr = ea;
		else if (t == (ext ? 4'd4 : 4'd3)) begin addr = sp; rw = 0; dout = pc[7:0]; end
		else if (t == (ext ? 4'd5 : 4'd4)) begin addr = sp; rw = 0; dout = pc[15:8]; end
		else if (ext && t == 8) addr = pc - 1'd1;
		else begin addr = sp; vma = 0; end
	end
	else if (ext && t == 2) ;                             // low address byte
	else if (idx && t < 4) begin
		addr = (t == 2) ? x : ea; vma = 0;
	end
	else if (imm) ;                                       // second byte of a word
	else if (is_sta) begin
		addr = ea;
		if (t == tm) vma = 0;
		else begin rw = 0; dout = ir[6] ? b : a; end
	end
	else if (is_st16) begin
		addr = ea;
		if (t == tm) vma = 0;
		else begin rw = 0; dout = (t == tm + 4'd1) ? st16[15:8] : st16[7:0]; end
	end
	else if (is_rmw) begin
		addr = ea;
		if (t == tm + 4'd1) vma = 0;
		if (t == tm + 4'd2) begin
			if (lo == 4'hD) vma = 0;
			else begin rw = 0; dout = r1; end
		end
	end
	else addr = ea;
end

////////////////////   SEQUENCE   ////////////////////

reg done;       // last cycle of the instruction
always @(*) begin
	done = 0;
	if (start || waiting) done = 0;
	else if (intr || ir == 8'h3F) done = (t == 4'd11);
	else if (ir == 8'h3E) done = 0;
	else if (t == 0) done = 0;
	else if (hi == 4'h0 || hi == 4'h1) done = (t == (is_long ? 4'd3 : 4'd1));
	else if (is_branch) done = (t == 3);
	else if (hi == 4'h3) done = (t == (ir == 8'h39 ? 4'd4 : ir == 8'h3B ? 4'd9 : 4'd3) && ir != 8'h38 && ir != 8'h3A && ir != 8'h3C && ir != 8'h3D)
		|| (t == 1 && (ir == 8'h38 || ir == 8'h3A || ir == 8'h3C || ir == 8'h3D));
	else if (is_acc || is_undef) done = (t == 1);
	else if (is_bsr) done = (t == 7);
	else if (is_jsr) done = (t == (ext ? 4'd8 : 4'd7));
	else if (is_jmp) done = (t == (ext ? 4'd2 : 4'd3));
	else if (is_rmw) done = (t == tm + 4'd2);
	else if (is_sta) done = (t == tm + 4'd1);
	else if (is_st16) done = (t == tm + 4'd2);
	else if (is_ld16) done = (t == tm + 4'd1);
	else done = (t == tm);
end

// A changed interrupt mask counts from the following instruction on, a mask that
// is being set counts at once.
wire sei  = (ir == 8'h0F) || (ir == 8'h06 && a[4]);
wire take = nmi_pend || (!irq_n && !fi && !sei);
always @(*) begin
	nmi_ack = 0;
	if (nmi_pend && !start) begin
		if (done) nmi_ack = 1;
		if (waiting && t == 0) nmi_ack = 1;
	end
end

always @(posedge clk) begin
	if (!reset_n) begin
		start <= 1; t <= 0; intr <= 0; waiting <= 0; fi <= 1; ir <= 8'h01; vec <= 2'd3;
	end
	else if (ce) begin
		t <= t + 1'd1;
		if (start) begin
			if (t == 2) pc[15:8] <= din;
			if (t == 3) begin pc[7:0] <= din; start <= 0; t <= 0; end
		end
		else if (waiting) begin
			if (t == 0) begin
				if (nmi_pend || (!irq_n && !fi)) vec <= nmi_pend ? 2'd2 : 2'd0;
				else t <= 0;
			end
			if (t == 1) fi <= 1;
			if (t == 2) pc[15:8] <= din;
			if (t == 3) begin pc[7:0] <= din; waiting <= 0; t <= 0; end
		end
		else if (t == 0) begin
			if (!intr) begin ir <= din; pc <= pc + 1'd1; vec <= 2'd1; end
		end
		else if (intr || ir == 8'h3F || ir == 8'h3E) begin
			if (t >= 2 && t <= 8) sp <= sp - 1'd1;
			if (t == 8 && ir == 8'h3E && !intr) begin waiting <= 1; t <= 0; end
			if (t == 9) fi <= 1;
			if (t == 10) pc[15:8] <= din;
			if (t == 11) pc[7:0] <= din;
		end
		else case (hi)
			4'h0, 4'h1: if (t == 1) begin
				case (ir)
					8'h06: {fh, fi, fn, fz, fv, fc} <= a[5:0];
					8'h07: a <= cc;
					8'h08: begin x <= x + 1'd1; fz <= (x == 16'hFFFF); end
					8'h09: begin x <= x - 1'd1; fz <= (x == 16'h0001); end
					8'h0A, 8'h0B: fv <= ir[0];
					8'h0C, 8'h0D: fc <= ir[0];
					8'h0E, 8'h0F: fi <= ir[0];
					8'h10, 8'h11, 8'h1B: begin
						if (!ir[0] || ir[3]) a <= r2;
						fn <= r2[7]; fz <= (r2 == 0); fv <= v2; fc <= c2; fh <= h2;
					end
					8'h16: begin b <= a; fn <= a[7]; fz <= (a == 0); fv <= 0; end
					8'h17: begin a <= b; fn <= b[7]; fz <= (b == 0); fv <= 0; end
					8'h19: begin a <= daa; fn <= daa[7]; fz <= (daa == 0); fv <= 0; fc <= daa_c; end
					default: ;
				endcase
			end
			4'h2: begin
				if (t == 1) begin tmp <= din; pc <= pc + 1'd1; end
				if (t == 3 && taken) pc <= pc + rel;
			end
			4'h3: case (ir)
				8'h30: if (t == 3) x <= sp + 1'd1;
				8'h31: if (t == 3) sp <= sp + 1'd1;
				8'h34: if (t == 3) sp <= sp - 1'd1;
				8'h35: if (t == 3) sp <= x - 1'd1;
				8'h36, 8'h37: if (t == 2) sp <= sp - 1'd1;
				8'h32, 8'h33: begin
					if (t == 2) sp <= sp + 1'd1;
					if (t == 3) begin if (ir[0]) b <= din; else a <= din; end
				end
				8'h39: begin
					if (t == 2 || t == 3) sp <= sp + 1'd1;
					if (t == 3) pc[15:8] <= din;
					if (t == 4) pc[7:0] <= din;
				end
				8'h3B: begin
					if (t >= 2 && t <= 8) sp <= sp + 1'd1;
					case (t)
						4'd3: {fh, fi, fn, fz, fv, fc} <= din[5:0];
						4'd4: b <= din;
						4'd5: a <= din;
						4'd6: x[15:8] <= din;
						4'd7: x[7:0] <= din;
						4'd8: pc[15:8] <= din;
						4'd9: pc[7:0] <= din;
						default: ;
					endcase
				end
				default: ;
			endcase
			4'h4, 4'h5: if (op_ok) begin
				if (hi[0]) b <= r1; else a <= r1;
				fn <= r1[7]; fz <= (r1 == 0); fv <= v1; fc <= c1;
			end
			default: begin
				// address
				if (t == 1) begin
					if (!is_undef) pc <= pc + 1'd1;
					tmp <= din;
					ea  <= ext ? {din, 8'h00} : {8'h00, din};
				end
				if (ext && t == 2) begin
					ea[7:0] <= din; pc <= pc + 1'd1;
					if (is_jmp) pc <= {ea[15:8], din};
				end
				if (idx && t == 2) ea <= x + {8'h00, tmp};
				if (idx && t == 3 && is_jmp) pc <= ea;

				if (is_undef || is_jmp) ;
				else if (is_bsr || is_jsr) begin
					if (t == (ext ? 4'd4 : 4'd3) || t == (ext ? 4'd5 : 4'd4)) sp <= sp - 1'd1;
					if (done) pc <= is_bsr ? pc + rel : ea;
				end
				else if (is_rmw) begin
					if (t == tm) tmp <= din;
					if (t == tm + 4'd2 && op_ok) begin
						fn <= r1[7]; fz <= (r1 == 0); fv <= v1; fc <= c1;
					end
				end
				else if (is_sta) begin
					if (done) begin fn <= dout[7]; fz <= (dout == 0); fv <= 0; end
				end
				else if (is_st16) begin
					if (t == tm + 4'd1) ea <= ea + 1'd1;
					if (done) begin fn <= st16[15]; fz <= (st16 == 0); fv <= 0; end
				end
				else if (is_ld16) begin
					if (t == tm) begin
						tmp <= din;
						if (imm) ; else ea <= ea + 1'd1;
					end
					if (done) begin
						if (imm) pc <= pc + 1'd1;
						fz <= (wide == 0); fn <= tmp[7]; fv <= 0;
						if (lo == 4'hC) begin
							fz <= (wide == x); fn <= cpx_hi[7];
							fv <= (x[15] ^ tmp[7]) & (x[15] ^ cpx_hi[7]);
						end
						else if (ir[6]) x <= wide; else sp <= wide;
					end
				end
				else if (done) begin
					if (lo != 4'h1 && lo != 4'h5) begin if (ir[6]) b <= r2; else a <= r2; end
					fn <= r2[7]; fz <= (r2 == 0); fv <= v2; fc <= c2; fh <= h2;
				end
			end
		endcase

		if (done) begin
			t <= 0; intr <= 0;
			if (take) begin intr <= 1; vec <= nmi_pend ? 2'd2 : 2'd0; end
		end
	end
end

endmodule
