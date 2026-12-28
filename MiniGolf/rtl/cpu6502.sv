//============================================================================
//  6502 processor (NMOS, documented instructions)
//
//  One step per "ce". The bus outputs hold for the whole cycle, "din" is read
//  at the end of it. Every cycle does the same bus access as the original,
//  the unneeded reads included. Of the undocumented opcodes those that
//  stop the processor do so, the others act as a two-cycle NOP.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module cpu6502 #(parameter LIKE_MAME = 0)   // 1: MAME looks for interrupts after every instruction
(
	input             clk,
	input             ce,
	input             reset,
	input             irq_n,
	input             nmi_n,
	output reg [15:0] addr,
	input       [7:0] din,
	output reg  [7:0] dout,
	output reg        we,
	output            sync
);

reg  [7:0] a = 0, x = 0, y = 0, s = 0, ir = 0;
reg [15:0] pc = 0;
reg        fn = 0, fv = 0, fd = 0, fi = 1, fz = 0, fc = 0;
reg  [2:0] t = 0;
reg  [7:0] al = 0, ah = 0, dl = 0;
reg        cy = 0;                     // carry out of the low address byte
reg        intr = 0, in_nmi = 0, in_rst = 0;   // BRK sequence without a BRK
reg        nmi_old = 1, nmi_req = 0, rst_req = 1, poll = 0;

assign sync = (t == 0);

////////////////////   DECODE   ////////////////////

localparam [3:0] IMP = 0, IMM = 1, ZP = 2, ZPX = 3, ZPY = 4, ABS = 5, ABX = 6, ABY = 7, INX = 8, INY = 9, REL = 10, SPC = 11;

wire [2:0] op_a = ir[7:5], op_b = ir[4:2];
wire [1:0] op_c = ir[1:0];

reg [3:0] mode;
always_comb begin
	mode = IMP;
	case (op_c)
		2'b01: case (op_b)
			0: mode = INX;  1: mode = ZP;   2: mode = (ir == 8'h89) ? IMP : IMM;  3: mode = ABS;
			4: mode = INY;  5: mode = ZPX;  6: mode = ABY;  7: mode = ABX;
		endcase
		2'b10: case (op_b)
			0: mode = (ir == 8'hA2) ? IMM : IMP;
			1: mode = ZP;
			3: mode = ABS;
			5: mode = (op_a[2:1] == 2'b10) ? ZPY : ZPX;
			7: mode = (ir == 8'h9E) ? IMP : (ir == 8'hBE) ? ABY : ABX;
			default: mode = IMP;
		endcase
		2'b00: case (op_b)
			0: mode = (op_a == 4) ? IMP : (op_a > 4) ? IMM : SPC;
			1: mode = (op_a == 1 || op_a >= 4) ? ZP : IMP;
			2: mode = (op_a < 4) ? SPC : IMP;
			3: mode = (op_a == 0) ? IMP : (op_a == 2 || op_a == 3) ? SPC : ABS;
			4: mode = REL;
			5: mode = (op_a == 4 || op_a == 5) ? ZPX : IMP;
			6: mode = IMP;
			7: mode = (op_a == 5) ? ABX : IMP;
		endcase
		default: mode = IMP;
	endcase
end

wire is_store = (op_a == 4) && (mode != IMM) && (mode != IMP);
wire is_rmw   = (op_c == 2) && (op_a[2:1] != 2'b10) && (mode != IMP);

////////////////////   ALU   ////////////////////

// The operand is A for the one-byte shifts.
wire [7:0] m = (op_b == 2 && op_c == 2) ? a : din;

wire [8:0] cmp_a = {1'b1, a} - {1'b0, din};
wire [8:0] cmp_x = {1'b1, x} - {1'b0, din};
wire [8:0] cmp_y = {1'b1, y} - {1'b0, din};

// Decimal mode: Z comes from the binary sum, N and V from the sum with only
// the low digit corrected.
wire       sbc  = (op_a == 7);
wire [7:0] b    = sbc ? ~din : din;
wire [8:0] bin  = {1'b0, a} + {1'b0, b} + {8'd0, fc};
wire [4:0] lo   = {1'b0, a[3:0]} + {1'b0, b[3:0]} + {4'd0, fc};
reg  [5:0] hi;
reg  [7:0] add_r;
reg        add_c, add_v, add_n;
reg  [4:0] lo_d;
reg        lo_c;
always_comb begin
	lo_d = lo; lo_c = lo[4]; hi = 0;
	add_r = bin[7:0]; add_c = bin[8]; add_n = bin[7];
	add_v = (a[7] == b[7]) && (bin[7] != a[7]);
	if (fd && !sbc) begin
		lo_c = (lo > 5'd9);
		lo_d = lo_c ? lo + 5'd6 : lo;
		hi   = {2'd0, a[7:4]} + {2'd0, b[7:4]} + {5'd0, lo_c};
		add_n = hi[3];
		add_v = (a[7] == b[7]) && (hi[3] != a[7]);
		add_c = (hi > 6'd9);
		if (add_c) hi = hi + 6'd6;
		add_r = {hi[3:0], lo_d[3:0]};
	end
	else if (fd) begin
		hi = {2'd0, a[7:4]} + {2'd0, b[7:4]} + {5'd0, lo[4]};
		add_r[3:0] = lo[4] ? lo[3:0] : lo[3:0] - 4'd6;
		add_r[7:4] = hi[4] ? hi[3:0] : hi[3:0] - 4'd6;
	end
end

reg [7:0] rmw_r;
reg       rmw_c;
wire [7:0] rmw_m = (mode == IMP) ? a : dl;
always_comb begin
	rmw_c = fc;
	case (op_a)
		0: {rmw_c, rmw_r} = {rmw_m, 1'b0};
		1: {rmw_c, rmw_r} = {rmw_m, fc};
		2: {rmw_r, rmw_c} = {1'b0, rmw_m};
		3: {rmw_r, rmw_c} = {fc, rmw_m};
		6: rmw_r = rmw_m - 8'd1;
		default: rmw_r = rmw_m + 8'd1;
	endcase
end

wire [7:0] store = (op_c == 1) ? a : (op_c == 2) ? x : y;

////////////////////   BUS   ////////////////////

// "acc" is the cycle that uses the finished address.
reg acc, acc_first;
reg [2:0] t_acc;
always_comb begin
	case (mode)
		ZP:       t_acc = 2;
		ZPX, ZPY: t_acc = 3;
		ABS:      t_acc = 3;
		ABX, ABY: t_acc = 4;
		INX, INY: t_acc = 5;
		default:  t_acc = 7;
	endcase
end
wire indexed = (mode == ABX) || (mode == ABY) || (mode == INY);
wire t_early = indexed && (t == t_acc - 3'd1);     // address may still lack the carry
wire rmw2 = is_rmw && (t == t_acc + 3'd1);
wire rmw3 = is_rmw && (t == t_acc + 3'd2);
wire addressed = (mode >= ZP) && (mode <= INY);
wire is_acc  = addressed && (t == t_acc);

wire [7:0] flags = {fn, fv, 1'b1, ~intr, fd, fi, fz, fc};
wire [15:0] stack = {8'h01, s};
wire [15:0] vector = in_rst ? 16'hFFFC : in_nmi ? 16'hFFFA : 16'hFFFE;

always_comb begin
	addr = pc; dout = 8'h00; we = 0;
	if (t >= 2) begin
		if (addressed) begin
			addr = {ah, al};
			if (mode == ABS || mode == ABX || mode == ABY) begin
				if (t == 2) addr = pc;
			end
			else if ((mode == INX || mode == INY) ? t <= 4 && !t_early : 1'b1) addr = {8'h00, al};
			if (is_acc && is_store) begin dout = store; we = 1; end
			if (rmw2) begin dout = dl;    we = 1; end
			if (rmw3) begin dout = rmw_r; we = 1; end
		end
		else if (mode == SPC) case (ir)
			8'h00: case (t)
				2: begin addr = stack; dout = pc[15:8]; we = ~in_rst; end
				3: begin addr = stack; dout = pc[7:0];  we = ~in_rst; end
				4: begin addr = stack; dout = flags;    we = ~in_rst; end
				5: addr = vector;
				default: addr = vector | 16'd1;
			endcase
			8'h20: case (t)
				2: addr = stack;
				3: begin addr = stack; dout = pc[15:8]; we = 1; end
				4: begin addr = stack; dout = pc[7:0];  we = 1; end
				default: addr = pc;
			endcase
			8'h40: addr = stack;
			8'h60: addr = (t == 5) ? pc : stack;
			8'h08: begin addr = stack; dout = flags; we = 1; end
			8'h48: begin addr = stack; dout = a;     we = 1; end
			8'h28, 8'h68: addr = stack;
			8'h4C: addr = pc;
			8'h6C: addr = (t == 2) ? pc : {ah, al};
			default: addr = pc;
		endcase
	end
end

////////////////////   SEQUENCE   ////////////////////

reg       taken;
always_comb begin
	case (ir[7:6])
		0: taken = fn;
		1: taken = fv;
		2: taken = fc;
		3: taken = fz;
	endcase
	taken = (taken == ir[5]);
end

wire [8:0] idx_x = {1'b0, al} + {1'b0, x};
wire [8:0] idx_y = {1'b0, al} + {1'b0, y};
wire [8:0] idy   = {1'b0, dl} + {1'b0, y};
wire [8:0] bra   = {1'b0, pc[7:0]} + {1'b0, dl};
wire       bra_cross = bra[8] ^ dl[7];

wire int_now = (~irq_n & ~fi) | nmi_req | (nmi_old & ~nmi_n) | rst_req;

task load_nz(input [7:0] v); begin fn <= v[7]; fz <= (v == 0); end endtask

// These opcodes stop the processor until a reset.
wire jam = (t != 0) && (ir[3:0] == 4'h2) && (ir[4] || !ir[7]);

// End of the instruction. An interrupt has to be there one cycle earlier.
reg done, exec;
always_comb begin
	done = 0; exec = 0;
	if (t != 0) case (mode)
		IMP, IMM: begin done = 1; exec = 1; end
		REL: done = (t == 1) ? ~taken : (t == 2) ? ~bra_cross : 1'b1;
		SPC: case (ir)
			8'h00: done = (t == 6);
			8'h20, 8'h40, 8'h60: done = (t == 5);
			8'h08, 8'h48: done = (t == 2);
			8'h28, 8'h68: done = (t == 3);
			8'h4C: done = (t == 2);
			8'h6C: done = (t == 4);
			default: done = 1;
		endcase
		default: begin
			if (is_rmw) done = rmw3;
			else if (is_store) done = is_acc;
			else begin
				done = is_acc | (t_early & ~cy);
				exec = done;
			end
		end
	endcase
end

always @(posedge clk) begin
	if (ce) begin
		nmi_old <= nmi_n;
		if (nmi_old & ~nmi_n) nmi_req <= 1;
		// A taken branch without a page crossing does not look again.
		if (LIKE_MAME || !(mode == REL && t == 1)) poll <= int_now;

		t <= jam ? t : done ? 3'd0 : t + 3'd1;

		if (t == 0) begin
			if (poll) begin
				ir <= 8'h00; intr <= 1;
				in_rst <= rst_req;
				in_nmi <= 0;
			end
			else begin
				ir <= din; intr <= 0; in_nmi <= 0; in_rst <= 0;
				pc <= pc + 16'd1;
			end
		end

		if (t == 1) begin
			al <= din; dl <= din; ah <= 0;
			if ((mode != IMP) && !(mode == SPC && (op_b == 2 || ir == 8'h40 || ir == 8'h60 || (ir == 8'h00 && intr)))) pc <= pc + 16'd1;
		end

		case (mode)
			ZPX: if (t == 2) al <= idx_x[7:0];
			ZPY: if (t == 2) al <= idx_y[7:0];
			ABS: if (t == 2) begin ah <= din; pc <= pc + 16'd1; end
			ABX: if (t == 2) begin ah <= din; pc <= pc + 16'd1; {cy, al} <= idx_x; end
			ABY: if (t == 2) begin ah <= din; pc <= pc + 16'd1; {cy, al} <= idx_y; end
			INX: case (t)
				2: al <= idx_x[7:0];
				3: begin dl <= din; al <= al + 8'd1; end
				4: begin ah <= din; al <= dl; end
				default: ;
			endcase
			INY: case (t)
				2: begin dl <= din; al <= al + 8'd1; end
				3: begin ah <= din; {cy, al} <= idy; end
				default: ;
			endcase
			REL: begin
				if (t == 2) begin pc[7:0] <= bra[7:0]; end
				if (t == 3) pc[15:8] <= dl[7] ? pc[15:8] - 8'd1 : pc[15:8] + 8'd1;
			end
			default: ;
		endcase
		if (t_early && cy) ah <= ah + 8'd1;
		if (is_acc && is_rmw) dl <= din;

		if (rmw3 || (mode == IMP && t == 1 && op_c == 2 && op_b == 2 && !op_a[2])) begin
			load_nz(rmw_r);
			if (op_a < 4) fc <= rmw_c;
			if (mode == IMP) a <= rmw_r;
		end

		if (exec) case (op_c)
			2'b01: if (mode != IMP) case (op_a)
				0: begin a <= a | din; load_nz(a | din); end
				1: begin a <= a & din; load_nz(a & din); end
				2: begin a <= a ^ din; load_nz(a ^ din); end
				3, 7: begin a <= add_r; fc <= add_c; fv <= add_v; fn <= add_n; fz <= (bin[7:0] == 0); end
				5: begin a <= din; load_nz(din); end
				6: begin load_nz(cmp_a[7:0]); fc <= cmp_a[8]; end
				default: ;
			endcase
			2'b10: begin
				if (op_a == 5 && mode != IMP) begin x <= din; load_nz(din); end
				case (ir)
					8'h8A: begin a <= x; load_nz(x); end
					8'hAA: begin x <= a; load_nz(a); end
					8'hCA: begin x <= x - 8'd1; load_nz(x - 8'd1); end
					8'h9A: s <= x;
					8'hBA: begin x <= s; load_nz(s); end
					default: ;
				endcase
			end
			2'b00: begin
				if (mode != IMP) case (op_a)
					1: begin fn <= din[7]; fv <= din[6]; fz <= ((a & din) == 0); end
					5: begin y <= din; load_nz(din); end
					6: begin load_nz(cmp_y[7:0]); fc <= cmp_y[8]; end
					7: begin load_nz(cmp_x[7:0]); fc <= cmp_x[8]; end
					default: ;
				endcase
				case (ir)
					8'h88: begin y <= y - 8'd1; load_nz(y - 8'd1); end
					8'hA8: begin y <= a; load_nz(a); end
					8'hC8: begin y <= y + 8'd1; load_nz(y + 8'd1); end
					8'hE8: begin x <= x + 8'd1; load_nz(x + 8'd1); end
					8'h98: begin a <= y; load_nz(y); end
					8'h18: fc <= 0;
					8'h38: fc <= 1;
					8'h58: fi <= 0;
					8'h78: fi <= 1;
					8'hB8: fv <= 0;
					8'hD8: fd <= 0;
					8'hF8: fd <= 1;
					default: ;
				endcase
			end
			default: ;
		endcase

		if (mode == SPC && t >= 2) case (ir)
			8'h00: begin
				if (t <= 4) s <= s - 8'd1;
				if (t == 4) begin
					// An NMI that arrives now takes over the vector.
					in_nmi <= (nmi_req | (nmi_old & ~nmi_n)) & ~in_rst;
					if ((nmi_req | (nmi_old & ~nmi_n)) & ~in_rst) nmi_req <= 0;
				end
				if (t == 5) begin al <= din; fi <= 1; end
				if (t == 6) begin pc <= {din, al}; if (in_rst) rst_req <= 0; poll <= 0; end
			end
			8'h20: begin
				if (t == 3 || t == 4) s <= s - 8'd1;
				if (t == 5) pc <= {din, al};
			end
			8'h40: begin
				if (t != 5) s <= s + 8'd1;
				if (t == 3) begin {fn, fv} <= din[7:6]; {fd, fi, fz, fc} <= din[3:0]; end
				if (t == 4) al <= din;
				if (t == 5) pc <= {din, al};
			end
			8'h60: begin
				if (t == 2 || t == 3) s <= s + 8'd1;
				if (t == 3) al <= din;
				if (t == 4) pc <= {din, al};
				if (t == 5) pc <= pc + 16'd1;
			end
			8'h08, 8'h48: s <= s - 8'd1;
			8'h28: if (t == 2) s <= s + 8'd1; else begin {fn, fv} <= din[7:6]; {fd, fi, fz, fc} <= din[3:0]; end
			8'h68: if (t == 2) s <= s + 8'd1; else begin a <= din; load_nz(din); end
			8'h4C: pc <= {din, al};
			8'h6C: case (t)
				2: ah <= din;
				3: begin dl <= din; al <= al + 8'd1; end
				default: pc <= {din, dl};
			endcase
			default: ;
		endcase
	end

	if (reset) begin
		t <= 0; ir <= 8'hEA; rst_req <= 1; poll <= 1; nmi_req <= 0; nmi_old <= 1; fi <= 1; fd <= 0;
	end
end

endmodule
