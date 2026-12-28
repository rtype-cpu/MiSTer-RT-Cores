//============================================================================
//  Intel 8041A / 8741A: MCS-48 with 1 KB of program, 64 bytes of RAM and a
//  data register for a host processor on each side
//
//  cen: one pulse per machine cycle (15 clocks of the crystal), at least 16
//  clocks of clk apart. The program memory answers one clock after rom_a.
//  An instruction takes effect at the end of its last cycle.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module upi41
(
	input             clk,
	input             cen,
	input             rst,

	output reg  [9:0] rom_a,
	input       [7:0] rom_d,

	input       [7:0] p1_i, p2_i,
	output reg  [7:0] p1_o,
	output      [7:0] p2_o,
	input             t0, t1,

	// host side: one clock for each access, h_rd at its end
	input             h_a0,       // 1 command (write), status (read)
	input             h_wr,
	input       [7:0] h_din,
	input             h_rd,
	output      [7:0] h_dout
);

localparam [3:0] IDLE = 0, F1 = 1, F2 = 2, R1 = 3, R2 = 4, R3 = 5, EX = 6, X2 = 7, X3 = 8, EXW = 9, IRQW = 10, IRQ1 = 11, IRQ2 = 12, IRQX = 13;

reg  [3:0] st;
reg  [7:0] ram[0:63];
reg  [7:0] op, arg, a, rv, mv, timer, p2;
reg  [9:0] pc;
reg        cy, ac, f0, bs, f1;
reg  [2:0] sp;
reg        tirq_en, xirq_en, in_irq, tovf, tflag, run_t, run_c, t1_old;
reg  [4:0] pre;
reg        two;                       // a second machine cycle belongs to the instruction

// host registers
reg  [7:0] dbbi, dbbo;
reg  [3:0] sts;
reg        ibf, obf, flags_out;
assign h_dout = h_a0 ? {sts, f1, f0, ibf, obf} : dbbo;
assign p2_o   = flags_out ? {p2[7:6], p2[5] & ~ibf, p2[4] & obf, p2[3:0]} : p2;

wire [7:0] psw = {cy, ac, f0, bs, 1'b1, sp};
wire [3:0] h = op[7:4], l = op[3:0];

// register file, one read and one write port
reg  [5:0] ra, wa; reg [7:0] wd; reg we;
wire [7:0] rq = ram[ra];
always @(posedge clk) if (we) ram[wa] <= wd;

wire [5:0] reg_a = {1'b0, bs, bs, op[2:0]};

// instructions of two cycles
reg is2;
always @* begin
	is2 = 0;
	casez (op)
		8'b???_?_0100: is2 = 1;                                    // JMP, CALL
		8'b???1_0010, 8'b????_0110: is2 = 1;                       // JBb and the conditional jumps
		8'h03, 8'h13, 8'h23, 8'h43, 8'h53, 8'hD3: is2 = 1;         // immediate
		8'h83, 8'h93, 8'hA3, 8'hB3, 8'hE3: is2 = 1;                // RET RETR MOVP JMPP MOVP3
		8'b1011_1???, 8'b1011_000?, 8'b1110_1???: is2 = 1;         // MOV r,# MOV @r,# DJNZ
		8'b100?_1???, 8'b0000_11??, 8'b0011_11??, 8'h09, 8'h0A, 8'h39, 8'h3A: is2 = 1;
		default: ;
	endcase
end
wire has_arg = (l == 4'h4) || (l == 4'h2 && h[0]) || (l == 4'h6) ||
               op == 8'h03 || op == 8'h13 || op == 8'h23 || op == 8'h43 || op == 8'h53 || op == 8'hD3 ||
               op[7:3] == 5'b10111 || op[7:1] == 7'b1011000 || op[7:3] == 5'b11101 ||
               (h[3:1] == 3'b100 && (l == 4'h9 || l == 4'hA));

// operand of the two-operand instructions
wire       ind   = l[3:1] == 3'b000;              // @R0, @R1
wire       rgd   = l[3];                          // Rn
wire [7:0] opnd  = (l == 4'h3) ? arg : ind ? mv : rv;
wire [8:0] sum   = {1'b0, a} + {1'b0, opnd} + {8'd0, h[0] & cy};
wire       hsum  = a[4] ^ opnd[4] ^ sum[4];
reg  [8:0] da1; reg [8:0] da2;
always @* begin
	da1 = {1'b0, a};
	if (ac || a[3:0] > 9) da1 = {1'b0, a} + 9'd6;
	da2 = da1;
	if (cy || da1[8] || da1[7:4] > 9) da2 = {1'b1, da1[7:0] + 8'h60};
end

wire over = run_t & (&pre) & (&timer);
reg cond;
always @* begin
	cond = 0;
	if (l == 4'h2) cond = a[h[3:1]];
	else case (h)
		4'h1: cond = tflag | over;
		4'h2: cond = ~t0;
		4'h3: cond = t0;
		4'h4: cond = ~t1;
		4'h5: cond = t1;
		4'h7: cond = f1;
		4'h8: cond = obf;
		4'h9: cond = a != 0;
		4'hB: cond = f0;
		4'hC: cond = a == 0;
		4'hD: cond = ~ibf;
		4'hE: cond = ~cy;
		4'hF: cond = cy;
		default: ;
	endcase
end

wire [9:0] far = {op[6:5], arg};
wire [9:0] argpage = {argpc[9:8], arg};
reg  [9:0] argpc;                                 // address of the argument: its page counts

task wr(input [5:0] ad, input [7:0] d); begin we <= 1; wa <= ad; wd <= d; end endtask

always @(posedge clk) begin
	we <= 0;

	// timer and counter: every machine cycle
	if (cen) begin
		t1_old <= t1;
		if (run_t) begin
			pre <= pre + 1'd1;
			if (&pre) begin
				timer <= timer + 1'd1;
				if (&timer) begin tflag <= 1; if (tirq_en) tovf <= 1; end
			end
		end
		else if (run_c && t1_old && !t1) begin
			timer <= timer + 1'd1;
			if (&timer) begin tflag <= 1; if (tirq_en) tovf <= 1; end
		end
	end

	case (st)
	IDLE: begin
		rom_a <= pc;
		if (!in_irq && ((ibf & xirq_en) || (tovf & tirq_en))) begin
			in_irq <= 1;
			argpc[0] <= ~(ibf & xirq_en);
			if (!(ibf & xirq_en)) tovf <= 0;
			st <= IRQW;
		end
		else st <= F1;
	end
	IRQW: if (cen) st <= IRQX;
	IRQX: if (cen) st <= IRQ1;
	IRQ1: begin wr(6'd8 + {2'b00, sp, 1'b0}, pc[7:0]); st <= IRQ2; end
	IRQ2: begin
		wr(6'd8 + {2'b00, sp, 1'b1}, {cy, ac, f0, bs, 2'b00, pc[9:8]});
		sp <= sp + 1'd1; pc <= argpc[0] ? 10'h007 : 10'h003; st <= IDLE;
	end
	F1: st <= F2;
	F2: begin op <= rom_d; pc <= pc + 1'd1; rom_a <= pc + 1'd1; st <= R1; end
	R1: begin ra <= {1'b0, bs, bs, rgd ? op[2:0] : {2'b00, op[0]}}; argpc <= pc; st <= R2; end
	R2: begin rv <= rq; arg <= rom_d; ra <= rq[5:0]; if (has_arg) pc <= pc + 1'd1; two <= is2; st <= R3; end
	R3: begin mv <= rq; st <= two ? EXW : EX; if (op == 8'h83 || op == 8'h93) ra <= 6'd8 + {2'b00, sp - 3'd1, 1'b0}; end

	EXW: if (cen) st <= EX;
	EX: if (cen) begin
		st <= IDLE;
		casez (op)
			8'b???0_0100: pc <= far;
			8'b???1_0100: begin wr(6'd8 + {2'b00, sp, 1'b0}, pc[7:0]); st <= X2; end
			8'b???1_0010, 8'b????_0110: begin
				if (cond) pc <= argpage;
				if (op == 8'h16) tflag <= 0;
			end
			8'h83, 8'h93: begin pc[7:0] <= rq; ra <= ra + 1'd1; st <= X2; end
			8'hA3: begin rom_a <= {pc[9:8], a}; st <= X2; end
			8'hB3: begin rom_a <= {pc[9:8], a}; st <= X2; end
			8'hE3: begin rom_a <= {2'b11, a}; st <= X2; end
			// two operands
			8'b0110_1???, 8'b0110_000?, 8'h03,
			8'b0111_1???, 8'b0111_000?, 8'h13: begin a <= sum[7:0]; cy <= sum[8]; ac <= hsum; end
			8'b0100_1???, 8'b0100_000?, 8'h43: a <= a | opnd;
			8'b0101_1???, 8'b0101_000?, 8'h53: a <= a & opnd;
			8'b1101_1???, 8'b1101_000?, 8'hD3: a <= a ^ opnd;
			8'b1111_1???, 8'b1111_000?, 8'h23: a <= opnd;
			8'b0010_1???: begin a <= rv; wr(reg_a, a); end
			8'b0010_000?: begin a <= mv; wr(rv[5:0], a); end
			8'b0011_000?: begin a[3:0] <= mv[3:0]; wr(rv[5:0], {mv[7:4], a[3:0]}); end
			// registers and memory
			8'b0001_1???: wr(reg_a, rv + 8'd1);
			8'b0001_000?: wr(rv[5:0], mv + 8'd1);
			8'b1100_1???: wr(reg_a, rv - 8'd1);
			8'b1010_1???: wr(reg_a, a);
			8'b1010_000?: wr(rv[5:0], a);
			8'b1011_1???: wr(reg_a, arg);
			8'b1011_000?: wr(rv[5:0], arg);
			8'b1110_1???: begin wr(reg_a, rv - 8'd1); if (rv != 8'd1) pc <= argpage; end
			// accumulator
			8'h07: a <= a - 8'd1;
			8'h17: a <= a + 8'd1;
			8'h27: a <= 0;
			8'h37: a <= ~a;
			8'h47: a <= {a[3:0], a[7:4]};
			8'h57: begin a <= da2[7:0]; cy <= da2[8] | cy; end
			8'h67: {a, cy} <= {cy, a};
			8'h77: a <= {a[0], a[7:1]};
			8'hE7: a <= {a[6:0], a[7]};
			8'hF7: {cy, a} <= {a, cy};
			// flags and modes
			8'h97: cy <= 0;
			8'hA7: cy <= ~cy;
			8'h85: f0 <= 0;
			8'h95: f0 <= ~f0;
			8'hA5: f1 <= 0;
			8'hB5: f1 <= ~f1;
			8'hC5: bs <= 0;
			8'hD5: bs <= 1;
			8'hC7: a <= psw;
			8'hD7: begin {cy, ac, f0, bs} <= a[7:4]; sp <= a[2:0]; end
			8'h42: a <= timer;
			8'h62: timer <= a;
			8'h45: begin run_c <= 1; run_t <= 0; end
			8'h55: begin run_t <= 1; run_c <= 0; pre <= 0; end
			8'h65: begin run_t <= 0; run_c <= 0; end
			8'h05: xirq_en <= 1;
			8'h15: xirq_en <= 0;
			8'h25: tirq_en <= 1;
			8'h35: begin tirq_en <= 0; tovf <= 0; end
			// host registers
			8'h02: begin dbbo <= a; obf <= 1; end
			8'h22: begin a <= dbbi; ibf <= 0; end
			8'h90: sts <= a[7:4];
			8'hF5: flags_out <= 1;
			// ports
			8'h09: a <= p1_i & p1_o;
			8'h0A: a <= p2_i & p2_o;
			8'h39: p1_o <= a;
			8'h3A: p2 <= a;
			8'h89: p1_o <= p1_o | arg;
			8'h8A: p2 <= p2 | arg;
			8'h99: p1_o <= p1_o & arg;
			8'h9A: p2 <= p2 & arg;
			default: ;                                          // NOP, DMA and expander ports
		endcase
	end

	X2: begin
		st <= X3;
		if (op[4:0] == 5'b10100) begin                          // CALL, second byte
			wr(6'd8 + {2'b00, sp, 1'b1}, {cy, ac, f0, bs, 2'b00, pc[9:8]});
			sp <= sp + 1'd1; pc <= far; st <= IDLE;
		end
		if (op == 8'h83 || op == 8'h93) begin
			pc[9:8] <= rq[1:0]; sp <= sp - 1'd1; st <= IDLE;
			if (op == 8'h93) begin {cy, ac, f0, bs} <= rq[7:4]; in_irq <= 0; end
		end
	end
	X3: begin
		if (op == 8'hB3) pc[7:0] <= rom_d; else a <= rom_d;
		st <= IDLE;
	end
	default: st <= IDLE;
	endcase

	// the host
	if (h_wr) begin dbbi <= h_din; ibf <= 1; f1 <= h_a0; end
	if (h_rd && !h_a0) obf <= 0;

	if (rst) begin
		st <= IDLE; pc <= 0; {cy, ac, f0, bs, f1} <= 0; sp <= 0; a <= 0; timer <= 0; pre <= 0;
		tirq_en <= 0; xirq_en <= 0; in_irq <= 0; tovf <= 0; tflag <= 0; run_t <= 0; run_c <= 0;
		p1_o <= 8'hFF; p2 <= 8'hFF; t1_old <= 0; two <= 0; sts <= 0; ibf <= 0; obf <= 0; flags_out <= 0; dbbo <= 8'hFF; dbbi <= 0;
	end
end

endmodule
