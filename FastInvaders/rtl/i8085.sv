// Intel 8085A, written for this core. One T-state per clock enable.
// All documented instructions with their documented lengths. The undocumented ones run as a NOP of 4 T-states.
// Flag bits 1 and 5 behave as in MAME's 8085 (only visible in pushed flags).
module i8085
(
	input  logic        clk,
	input  logic        ce,        // one T-state
	input  logic        rst,

	output logic [15:0] addr,
	output logic  [7:0] dout,
	input  logic  [7:0] din,
	output logic        mrd,       // level, for the whole machine cycle
	output logic        iord,
	output logic        inta,
	output logic        mwr_stb,   // one clk, at the end of T3
	output logic        iowr_stb,
	output logic        iord_stb,
	output logic        inta_stb,

	input  logic        hold,
	output logic        hlda,

	input  logic        trap,
	input  logic        rst75,
	input  logic        rst65,
	input  logic        rst55,
	input  logic        intr,
	input  logic        sid,
	output logic        sod,

	// for simulation
	output logic        dbg_op,    // one clk, when an opcode of the program has been read
	output logic        dbg_int,   // one clk, when an interrupt is taken
	output logic  [2:0] dbg_kind   // 0 INTR, 1 RST5.5, 2 RST6.5, 3 RST7.5, 4 TRAP
);

typedef enum logic [3:0] { C_OP, C_IMM, C_RD, C_WR, C_IN, C_OUT, C_IDLE, C_ACK, C_VEC, C_HALT, C_HOLD } cyc_t;

logic [7:0]  r[8];               // B C D E H L - A
logic [7:0]  f, ir, w, z;
logic [15:0] sp, pc;
logic [2:0]  t, step;
cyc_t        cyc;
logic        ie, ei_wait, m75, m65, m55, i75, i75_old, trap_ff, trap_old;
logic        rim_copy_v, rim_copy;
logic        in_ack;             // operand bytes come from the interrupt controller
logic        vec_ack;            // pushing PC for TRAP / RST n.5
logic [7:0]  vec;
logic        halted;
logic        go_next;            // resume after HOLD

wire [7:0] A = r[7];
wire [15:0] BC = {r[0],r[1]}, DE = {r[2],r[3]}, HL = {r[4],r[5]};

function automatic logic [7:0] zsp(input logic [7:0] v);
	zsp = {v[7], v == 0, 3'b000, ~^v, 2'b00};
endfunction

function automatic logic cond(input logic [2:0] c, input logic [7:0] fl);
	case (c[2:1])
		0: cond = fl[6] == c[0];
		1: cond = fl[0] == c[0];
		2: cond = fl[2] == c[0];
		3: cond = fl[7] == c[0];
	endcase
endfunction

// {flags, result}
function automatic logic [15:0] alu(input logic [2:0] op, input logic [7:0] a, input logic [7:0] v, input logic [7:0] fl);
	logic [8:0] q; logic h;
	begin
		q = 0; h = 0;
		case (op)
			0: q = {1'b0,a} + {1'b0,v};
			1: q = {1'b0,a} + {1'b0,v} + {8'd0,fl[0]};
			2, 7: q = {1'b0,a} - {1'b0,v};
			3: q = {1'b0,a} - {1'b0,v} - {8'd0,fl[0]};
			4: q = {1'b0,a & v};
			5: q = {1'b0,a ^ v};
			6: q = {1'b0,a | v};
		endcase
		h = a[4] ^ v[4] ^ q[4];
		case (op)
			0, 1:    alu[15:8] = zsp(q[7:0]) | {3'b0, h, 3'b0, q[8]};
			2, 3, 7: alu[15:8] = zsp(q[7:0]) | {3'b0,~h, 2'b0, 1'b1, q[8]};
			4:       alu[15:8] = zsp(q[7:0]) | 8'h10;
			default: alu[15:8] = zsp(q[7:0]);
		endcase
		alu[7:0] = (op == 7) ? a : q[7:0];
	end
endfunction

function automatic logic [15:0] incdec(input logic dec, input logic [7:0] v, input logic [7:0] fl);
	logic [7:0] q;
	begin
		q = dec ? v - 8'd1 : v + 8'd1;
		incdec = { zsp(q) | {7'd0,fl[0]} | (dec ? {3'b0, v[3:0] != 0, 4'b0010} : {3'b0, v[3:0] == 15, 4'b0000}), q };
	end
endfunction

function automatic logic [15:0] daa(input logic [7:0] a, input logic [7:0] fl);
	logic [7:0] q; logic c;
	begin
		c = fl[0] | (a > 8'h99);
		q = a + ((fl[4] || a[3:0] > 9) ? 8'h06 : 8'h00) + (c ? 8'h60 : 8'h00);
		daa = { (fl & 8'h23) | {7'd0,c} | {3'd0, a[4]^q[4], 4'd0} | zsp(q), q };
	end
endfunction

// ---------------------------------------------------------------- decoding
wire [1:0] g  = ir[7:6];
wire [2:0] y  = ir[5:3], x = ir[2:0];
wire       cc = cond(y, f);
wire       is_call = ir == 8'hCD, is_ccc = g == 3 && x == 4;
wire       is_jmp  = ir == 8'hC3, is_jcc = g == 3 && x == 2;
wire       is_ret  = ir == 8'hC9, is_rcc = g == 3 && x == 0;
wire       is_push = g == 3 && x == 5 && !y[0], is_pop = g == 3 && x == 1 && !y[0];
wire       is_rst  = g == 3 && x == 7;
wire       is_hlt  = ir == 8'h76;

// opcode cycles with 6 T-states (HLT has 5)
function automatic logic six(input logic [7:0] i);
	six = (i[7:6] == 0 && i[2:0] == 3) || i == 8'hE9 || i == 8'hF9 || (i[7:6] == 3 && (i[2:0] == 0 || i[2:0] == 4 || i[2:0] == 7))
	    || (i[7:6] == 3 && i[2:0] == 5 && !i[3]) || i == 8'hCD;
endfunction

// What follows machine cycle number "step" (0 = the opcode has just been read)? C_OP = instruction finished.
cyc_t nxt;
always_comb begin
	nxt = C_OP;
	if (vec_ack) nxt = step < 2 ? C_WR : C_OP;
	else case (g)
		0: case (x)
			1: if (!y[0]) nxt = step < 2 ? C_IMM : C_OP; else nxt = step < 2 ? C_IDLE : C_OP;
			2: case (y)
				0, 2: nxt = step < 1 ? C_WR : C_OP;
				1, 3: nxt = step < 1 ? C_RD : C_OP;
				4:    nxt = step < 2 ? C_IMM : step < 4 ? C_WR : C_OP;
				5:    nxt = step < 2 ? C_IMM : step < 4 ? C_RD : C_OP;
				6:    nxt = step < 2 ? C_IMM : step < 3 ? C_WR : C_OP;
				7:    nxt = step < 2 ? C_IMM : step < 3 ? C_RD : C_OP;
			endcase
			4, 5: if (y == 6) nxt = step == 0 ? C_RD : step == 1 ? C_WR : C_OP;
			6: if (y == 6) nxt = step == 0 ? C_IMM : step == 1 ? C_WR : C_OP; else nxt = step == 0 ? C_IMM : C_OP;
			default: nxt = C_OP;
		endcase
		1: if (is_hlt) nxt = C_HALT;
		   else if (x == 6) nxt = step == 0 ? C_RD : C_OP;
		   else if (y == 6) nxt = step == 0 ? C_WR : C_OP;
		2: if (x == 6) nxt = step == 0 ? C_RD : C_OP;
		3: begin
			if (is_jmp)  nxt = step < 2 ? C_IMM : C_OP;
			if (is_jcc)  nxt = step < (cc ? 2 : 1) ? C_IMM : C_OP;
			if (is_call) nxt = step < 2 ? C_IMM : step < 4 ? C_WR : C_OP;
			if (is_ccc)  nxt = !cc ? (step < 1 ? C_IMM : C_OP) : step < 2 ? C_IMM : step < 4 ? C_WR : C_OP;
			if (is_ret || is_pop) nxt = step < 2 ? C_RD : C_OP;
			if (is_rcc)  nxt = (cc && step < 2) ? C_RD : C_OP;
			if (is_push || is_rst) nxt = step < 2 ? C_WR : C_OP;
			if (x == 6)  nxt = step < 1 ? C_IMM : C_OP;
			if (ir == 8'hE3) nxt = step < 2 ? C_RD : step < 4 ? C_WR : C_OP;
			if (ir == 8'hD3) nxt = step == 0 ? C_IMM : step == 1 ? C_OUT : C_OP;
			if (ir == 8'hDB) nxt = step == 0 ? C_IMM : step == 1 ? C_IN  : C_OP;
		end
	endcase
end

// ---------------------------------------------------------------- bus
wire [15:0] pushpair = (is_push && !vec_ack) ? (y[2:1] == 3 ? {A,f} : y[2:1] == 0 ? BC : y[2:1] == 1 ? DE : HL) : pc;
wire        stack_wr = vec_ack | is_push | is_rst | is_call | is_ccc;
// step counts the finished machine cycles, so it names the running one from 1 on
always_comb begin
	addr = pc; dout = A;
	case (cyc)
		C_WR: begin
			if (stack_wr) begin
				addr = sp - 16'd1;      // SP is decremented after each write
				dout = (step[0] == ((is_call | is_ccc) & ~vec_ack ? 1'b0 : 1'b1) ) ? pushpair[15:8] : pushpair[7:0];
				// CALL: steps 3 (high) and 4 (low); the others: 1 (high) and 2 (low)
				if ((is_call | is_ccc) && !vec_ack) dout = step == 3 ? pc[15:8] : pc[7:0];
			end
			else case (g)
				0: case (x)
					2: case (y)
						0: addr = BC;
						2: addr = DE;
						4: begin addr = {w,z} + (step == 4 ? 16'd1 : 16'd0); dout = step == 4 ? r[4] : r[5]; end
						default: addr = {w,z};
					endcase
					default: begin addr = HL; dout = z; end   // INR M, DCR M, MVI M
				endcase
				1: begin addr = HL; dout = r[x]; end
				default: begin addr = step == 3 ? sp + 16'd1 : sp; dout = step == 3 ? r[4] : r[5]; end // XTHL
			endcase
		end
		C_RD: case (g)
			0: case (x)
				2: case (y)
					1: addr = BC;
					3: addr = DE;
					5: addr = {w,z} + (step == 4 ? 16'd1 : 16'd0);
					default: addr = {w,z};
				endcase
				default: addr = HL;
			endcase
			3: addr = (ir == 8'hE3 && step == 2) ? sp + 16'd1 : sp;
			default: addr = HL;
		endcase
		C_IN, C_OUT: addr = {z,z};
		default: ;
	endcase
end

assign mrd  = cyc == C_OP || (cyc == C_IMM && !in_ack) || cyc == C_RD;
assign iord = cyc == C_IN;
assign inta = cyc == C_ACK || (cyc == C_IMM && in_ack);
wire   t3   = ce && t == 3;
assign mwr_stb  = t3 && cyc == C_WR;
assign iowr_stb = t3 && cyc == C_OUT;
assign iord_stb = t3 && cyc == C_IN;
assign inta_stb = t3 && inta;
assign hlda     = cyc == C_HOLD;

wire [2:0] tlast = (cyc == C_OP || cyc == C_ACK) ? (six(ir) ? 3'd6 : is_hlt ? 3'd5 : 3'd4) : cyc == C_VEC ? 3'd6 : 3'd3;
// the length is known from T4 on, when ir is loaded
wire last = (cyc == C_OP || cyc == C_ACK) ? (t >= 4 && t == tlast) : cyc == C_HALT || cyc == C_HOLD ? 1'b1 : t == tlast;

wire irq_trap = trap_ff;
wire irq_ok   = ie && !ei_wait;
wire irq75 = irq_ok && i75 && !m75, irq65 = irq_ok && rst65 && !m65, irq55 = irq_ok && rst55 && !m55, irqn = irq_ok && intr;
wire irq_any = irq_trap | irq75 | irq65 | irq55 | irqn;

logic [15:0] ar, dr, da;
logic [16:0] ds;
cyc_t n;
logic fin;
always_ff @(posedge clk) begin
	dbg_op <= 0; dbg_int <= 0;
	i75_old <= rst75; if (rst75 && !i75_old) i75 <= 1;
	trap_old <= trap; if (trap && !trap_old) trap_ff <= 1; if (!trap) trap_ff <= 0;

	if (ce) begin
		t <= t + 3'd1;
		n = cyc; fin = 0;

		// ---- data arrives at T3
		if (t == 3) case (cyc)
			C_OP: begin ir <= din; pc <= pc + 16'd1; dbg_op <= 1; ei_wait <= 0; end
			C_ACK: ir <= din;
			C_IMM: begin
				if (!in_ack) pc <= pc + 16'd1;
				if (step == 1) z <= din; else w <= din;
				if (g == 0 && x == 6 && y != 6) r[y] <= din;
				if (g == 0 && x == 1) case (y[2:1])
					0: if (step == 1) r[1] <= din; else r[0] <= din;
					1: if (step == 1) r[3] <= din; else r[2] <= din;
					2: if (step == 1) r[5] <= din; else r[4] <= din;
					3: if (step == 1) sp[7:0] <= din; else sp[15:8] <= din;
				endcase
				if (g == 3 && x == 6) begin ar = alu(y, A, din, f); r[7] <= ar[7:0]; f <= ar[15:8]; end
				if (is_jcc && !cc || is_ccc && !cc) if (!in_ack) pc <= pc + 16'd2;
				if ((is_jmp || is_jcc) && step == 2) pc <= {din, z};
			end
			C_RD: begin
				case (g)
					0: case (x)
						2: if (y == 5) begin if (step == 3) r[5] <= din; else r[4] <= din; end else r[7] <= din;
						default: begin dr = incdec(x[0], din, f); z <= dr[7:0]; f <= dr[15:8]; end
					endcase
					1: r[y] <= din;
					2: begin ar = alu(y, A, din, f); r[7] <= ar[7:0]; f <= ar[15:8]; end
					3: begin
						if (step == 1) z <= din; else w <= din;
						if (ir != 8'hE3) sp <= sp + 16'd1;
						if (is_ret || is_rcc) if (step == 2) pc <= {din, z};
						if (is_pop) case (y[2:1])
							0: if (step == 1) r[1] <= din; else r[0] <= din;
							1: if (step == 1) r[3] <= din; else r[2] <= din;
							2: if (step == 1) r[5] <= din; else r[4] <= din;
							3: if (step == 1) f    <= din; else r[7] <= din;
						endcase
					end
				endcase
			end
			C_WR: begin
				if (stack_wr) sp <= sp - 16'd1;
				if (vec_ack && step == 2) pc <= {8'd0, vec};
				else if (is_rst  && step == 2) pc <= {10'd0, y, 3'd0};
				else if ((is_call || is_ccc) && !vec_ack && step == 4) pc <= {w, z};
				if (g == 3 && ir == 8'hE3 && !vec_ack && step == 4) begin r[4] <= w; r[5] <= z; end
			end
			C_IN: r[7] <= din;
			default: ;
		endcase

		// ---- register instructions, at the end of the opcode cycle
		if (cyc == C_OP && last) begin
			case (g)
				0: case (x)
					0: case (y)
						4: begin r[7] <= {sid, i75, rst65, rst55, rim_copy_v ? rim_copy : ie, m75, m65, m55}; rim_copy_v <= 0; end
						6: begin
							if (A[3]) {m75,m65,m55} <= A[2:0];
							if (A[4]) i75 <= 0;
							if (A[6]) sod <= A[7];
						end
						default: ;
					endcase
					3: begin
						case (y)
							0: {r[0],r[1]} <= BC + 16'd1;
							1: {r[0],r[1]} <= BC - 16'd1;
							2: {r[2],r[3]} <= DE + 16'd1;
							3: {r[2],r[3]} <= DE - 16'd1;
							4: {r[4],r[5]} <= HL + 16'd1;
							5: {r[4],r[5]} <= HL - 16'd1;
							6: sp <= sp + 16'd1;
							7: sp <= sp - 16'd1;
						endcase
						case (y[2:1])
							0: da = BC;
							1: da = DE;
							2: da = HL;
							3: da = sp;
						endcase
						f[5] <= y[0] ? da == 16'h0000 : da == 16'hFFFF;
					end
					4, 5: if (y != 6) begin dr = incdec(x[0], r[y], f); r[y] <= dr[7:0]; f <= dr[15:8]; end
					7: case (y)
						0: begin r[7] <= {A[6:0],A[7]}; f[0] <= A[7]; end
						1: begin r[7] <= {A[0],A[7:1]}; f[0] <= A[0]; end
						2: begin r[7] <= {A[6:0],f[0]}; f[0] <= A[7]; end
						3: begin r[7] <= {f[0],A[7:1]}; f[0] <= A[0]; end
						4: begin ar = daa(A, f); r[7] <= ar[7:0]; f <= ar[15:8]; end
						5: r[7] <= ~A;
						6: f[0] <= 1;
						7: f[0] <= ~f[0];
					endcase
					default: ;
				endcase
				1: if (x != 6 && y != 6) r[y] <= r[x];
				2: if (x != 6) begin ar = alu(y, A, r[x], f); r[7] <= ar[7:0]; f <= ar[15:8]; end
				3: case (ir)
					8'hE9: pc <= HL;
					8'hF9: sp <= HL;
					8'hEB: begin {r[2],r[3]} <= HL; {r[4],r[5]} <= DE; end
					8'hF3: ie <= 0;
					8'hFB: begin ie <= 1; ei_wait <= 1; end
					default: ;
				endcase
			endcase
		end
		if (cyc == C_IDLE && last && step == 2) begin   // DAD
			ds = {1'b0,HL} + {1'b0, y[2:1] == 0 ? BC : y[2:1] == 1 ? DE : y[2:1] == 2 ? HL : sp};
			{r[4],r[5]} <= ds[15:0]; f[0] <= ds[16];
		end

		// ---- next machine cycle
		if (last) begin
			t <= 1;
			fin = 0;
			if (cyc == C_HOLD) begin
				if (!hold) begin if (go_next) fin = 1; else begin cyc <= halted ? C_HALT : nxt; if (!halted) step <= step + 3'd1; end end
			end
			else if (cyc == C_HALT) fin = 1;
			else if (cyc == C_VEC) begin cyc <= C_WR; step <= 1; end
			else if (nxt == C_OP) begin
				if (hold) begin cyc <= C_HOLD; go_next <= 1; end else fin = 1;
			end
			else if (nxt == C_HALT) begin halted <= 1; cyc <= C_HALT; end
			else if (hold) begin cyc <= C_HOLD; go_next <= 0; end
			else begin cyc <= nxt; step <= step + 3'd1; end

			if (fin) begin
				step <= 0; in_ack <= 0; vec_ack <= 0; cyc <= C_OP;
				// EI: the interrupt waits for the instruction after it (ei_wait is cleared when that one is read); SIM: the new masks count first
				if (irq_any && !(cyc == C_OP && ir == 8'hF3 && !irq_trap) && !(cyc == C_OP && (ir == 8'hFB || ir == 8'h30) && !irq_trap)) begin
					halted <= 0; ie <= 0; dbg_int <= 1;
					if (irq_trap)   begin trap_ff <= 0; rim_copy_v <= 1; rim_copy <= ie; vec <= 8'h24; dbg_kind <= 4; end
					else if (irq75) begin i75 <= 0; vec <= 8'h3C; dbg_kind <= 3; end
					else if (irq65) begin vec <= 8'h34; dbg_kind <= 2; end
					else if (irq55) begin vec <= 8'h2C; dbg_kind <= 1; end
					else dbg_kind <= 0;
					if (irq_trap | irq75 | irq65 | irq55) begin cyc <= C_VEC; vec_ack <= 1; end
					else begin cyc <= C_ACK; in_ack <= 1; end
				end
				else if (halted) cyc <= C_HALT;
			end
		end
	end

	if (rst) begin
		cyc <= C_OP; t <= 1; step <= 0; pc <= 0; ir <= 0; in_ack <= 0; vec_ack <= 0; halted <= 0; go_next <= 0;
		ie <= 0; ei_wait <= 0; {m75,m65,m55} <= 3'b111; i75 <= 0; trap_ff <= 0; sod <= 0; rim_copy_v <= 0; rim_copy <= 0;
		sp <= 0; f <= 0; w <= 0; z <= 0; vec <= 0; i75_old <= 0; trap_old <= 0; dbg_kind <= 0;
		for (int i = 0; i < 8; i++) r[i] <= 0;
	end
end

endmodule
