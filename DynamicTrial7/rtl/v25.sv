//============================================================================
//  NEC V25 (uPD70320): 16 bit processor with register banks in its internal
//  memory, timers, serial ports, input and output ports on one chip.
//
//  One small step for each clock of clk; "debt" holds the next instruction
//  back until the clocks that the chip needs are over. The counts and the model
//  of the instruction queue are those of MAME.
//
//  Left out, "odd" shows a program that asks for it (simulation only): DMA,
//  macro service, one-shot timers, bound, packed decimal and bit field
//  instructions, ENTER with a level, I/O instructions. The serial inputs are open.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module v25
(
	input             clk,
	input             run,        // everything stands still without it
	input             reset,
	input             ce16,       // clock of the chip

	output reg        x_req,      // outside memory, one byte; stays until x_ack
	output reg        x_wr,
	output reg [19:0] x_a,
	output reg  [7:0] x_d,
	input       [7:0] x_q,
	input             x_ack,      // one clock

	input             intp0,      // rising edge
	input       [7:0] pt_in, p1_in, p2_in,
	output reg  [7:0] p0_out, p1_out, p2_out,
	output reg        p2_wr,      // one clock, with the new p2_out

	output reg        dbg_start,  // one clock: an instruction starts
	output reg [19:0] dbg_pc,
	output reg        odd
);
`include "v25_table.svh"

// word numbers in a register bank
localparam [3:0] VPC = 1, PSWS = 2, PCS = 3, DS0 = 4, SS = 5, PS = 6, DS1 = 7, IY = 8, IX = 9, BP = 10, SP = 11, BW = 12, DW = 13, CW = 14, AW = 15;
localparam       INT_CLKS = `ifdef MAME_RULES 0 `else 50 `endif ;   // MAME counts nothing for an interrupt

//------------------------------------------------------------------ internal memory: 256 bytes, two copies for two readers
reg  [6:0] ra, rb, wa;
reg  [1:0] we;
reg [15:0] wd;
wire [15:0] qa, qb;
v25_ram ram_a(.clk(clk), .run(run), .we(we), .wa(wa), .d(wd), .ra(ra), .q(qa));
v25_ram ram_b(.clk(clk), .run(run), .we(we), .wa(wa), .d(wd), .ra(rb), .q(qb));

//------------------------------------------------------------------ state
typedef enum logic [6:0] {
	S_RESET, S_RES2, S_POLL, S_START, S_START2, S_OP, S_DEC, S_WAIT, S_MEM,
	S_0F, S_MRM, S_DISP, S_EA, S_EA2, S_EA3, S_EA4, S_IMM, S_IMMGOT, S_IMM2, S_REG, S_REG2, S_RM, S_RMGOT, S_EX, S_WB,
	S_SHIFT, S_MUL, S_MUL2, S_DIV, S_DIV2, S_DIV3,
	S_PUSH, S_PUSH2, S_PUSH3, S_POP, S_POP2, S_POP3, S_X1, S_X2, S_X3, S_X4, S_X5, S_X6,
	S_STR, S_STR1, S_STR2, S_STR3, S_STR4, S_STR5, S_STR6, S_STR7, S_STR8,
	S_BANK, S_BANK2, S_BANK3, S_BANK4, S_RETB, S_RETB2, S_RETB3, S_INT, S_INT1, S_INT2, S_INT3, S_INT4, S_INT5, S_INT6, S_INT7, S_X6B, S_X6C, S_X6D, S_P1, S_P2, S_P3, S_SP, S_STR8B,
	S_BT, S_BT2, S_BT3, S_BT4, S_SPA, S_SPA2, S_SPA3, S_SPB, S_SPB2, S_SPB3, S_ALL, S_ALL2, S_ALL3, S_END
} st_t;
st_t st, ret, pret;

reg [15:0] ip, ip0, ps;
reg        cf, pf, af, zf, sf, tf, ief, df, of, f0, f1, ibrk, mf;
reg  [2:0] bank;
wire [15:0] psw = {mf, bank, of, df, ief, tf, sf, zf, f1, af, f0, pf, ibrk, cf};

reg  [7:0] op, op2, mrm;
reg        x0f, seg_ovr, rep, noint, halted, is_mem;
reg  [1:0] repk;                       // 0 while no carry, 1 while carry, 2 while not zero, 3 while zero
reg  [3:0] seg_sel;
reg [15:0] eo, imm, imm2, rmv, rgv, segv, pv, res, six, siy, sseg, es, cx, acc;
reg [19:0] ea;
reg  [7:0] cnt;
reg  [2:0] step;
reg  [1:0] ndisp;

//------------------------------------------------------------------ clocks
reg  [3:0] pck;                        // clocks of the chip for one state: 2, 4, 8
reg  [2:0] pdiv;
wire       tick = ce16 && pdiv == pck[3:1] * 2 - 1;
reg signed [15:0] debt;
reg signed  [7:0] qn;                  // bytes in the queue, as MAME counts them
reg  [9:0] cur, qcur;
reg  [3:0] nb;
reg        flush, qrun, qflush;
wire       paid = debt <= 0;

//------------------------------------------------------------------ memory access
reg        m_req, m_code, m_wr, m_w, m_ok, m_two;
reg [19:0] m_a;
reg [15:0] m_d, m_q;
typedef enum logic [2:0] {M_IDLE, M_GO, M_EXT, M_R1, M_R2, M_SFR, M_NEXT} mst_t;
mst_t mst;
reg  [7:0] idb;
reg        ramen;
wire       m_in  = ~m_code && ((m_a[19:9] == {idb, 3'b111} && (ramen | m_a[8])) || &m_a);
reg        sfr_wr, sfr_rd;
reg  [7:0] sfr_a, sfr_d, sfr_q;

//------------------------------------------------------------------ interrupt sources
localparam TU0 = 0, TU1 = 1, TU2 = 2, P0 = 3, P1 = 4, P2 = 5, SER0 = 6, SR0 = 7, ST0 = 8, SER1 = 9, SR1 = 10, ST1 = 11, TB = 12, NS = 13;
reg [NS-1:0] pend, mask, macro, bsw;   // mask 1: not allowed
reg  [2:0] pr_tu, pr_p, pr_s0, pr_s1;
reg  [7:0] ispr, irqs;
reg [NS-1:0] pset;
wire [NS-1:0] act = pend & ~mask;
// level and source of the interrupt that comes next
reg        i_any;
reg  [2:0] i_lvl;
reg  [3:0] i_src;
reg  [4:0] i_vec;
always @* begin
	i_any = 0; i_lvl = 0; i_src = 0; i_vec = 0;
	for (int i = 7; i >= 0; i--) begin
		if (i == 7 && act[TB]) begin i_any = 1; i_lvl = 7; i_src = TB; i_vec = 31; end
		if (pr_s1 == i && |act[ST1:SER1]) begin i_any = 1; i_lvl = 3'(i); i_src = act[SER1] ? 4'(SER1) : act[SR1] ? 4'(SR1) : 4'(ST1); i_vec = act[SER1] ? 5'd16 : act[SR1] ? 5'd17 : 5'd18; end
		if (pr_s0 == i && |act[ST0:SER0]) begin i_any = 1; i_lvl = 3'(i); i_src = act[SER0] ? 4'(SER0) : act[SR0] ? 4'(SR0) : 4'(ST0); i_vec = act[SER0] ? 5'd12 : act[SR0] ? 5'd13 : 5'd14; end
		if (pr_p  == i && |act[P2:P0])    begin i_any = 1; i_lvl = 3'(i); i_src = act[P0] ? 4'(P0) : act[P1] ? 4'(P1) : 4'(P2); i_vec = act[P0] ? 5'd24 : act[P1] ? 5'd25 : 5'd26; end
		if (pr_tu == i && |act[TU2:TU0])  begin i_any = 1; i_lvl = 3'(i); i_src = act[TU0] ? 4'(TU0) : act[TU1] ? 4'(TU1) : 4'(TU2); i_vec = act[TU0] ? 5'd28 : act[TU1] ? 5'd29 : 5'd30; end
		if (ispr[i]) i_any = 0;        // nothing at or below a level that is being served
	end
end
reg        irq;                        // registered: the search is long
reg  [2:0] q_lvl;
reg  [3:0] q_src;
reg  [4:0] q_vec;
reg        irq_v;                      // the registered values belong to the present state

//------------------------------------------------------------------ arithmetic
reg  [2:0] alu_f;                      // as in the opcodes: add or adc sbb and sub xor cmp
reg        alu_w;
reg [15:0] alu_a, alu_b;
wire       alu_sub = alu_f == 3 || alu_f == 5 || alu_f == 7;
wire       alu_cin = (alu_f == 2 || alu_f == 3) & cf;
wire [15:0] aa = alu_w ? alu_a : {8'd0, alu_a[7:0]}, ab = alu_w ? alu_b : {8'd0, alu_b[7:0]};
wire [16:0] sum = alu_sub ? {1'b0, aa} - {1'b0, ab} - 17'(alu_cin) : {1'b0, aa} + {1'b0, ab} + 17'(alu_cin);
wire       logic_f = alu_f == 1 || alu_f == 4 || alu_f == 6;
wire [15:0] alu_r = alu_f == 1 ? aa | ab : alu_f == 4 ? aa & ab : alu_f == 6 ? aa ^ ab : sum[15:0];
wire       alu_c  = ~logic_f & (alu_w ? sum[16] : sum[8]);
wire       alu_ac = ~logic_f & (aa[4] ^ ab[4] ^ sum[4]);
wire [15:0] ov    = alu_sub ? (aa ^ ab) & (aa ^ sum[15:0]) : (sum[15:0] ^ aa) & (sum[15:0] ^ ab);
wire       alu_o  = ~logic_f & (alu_w ? ov[15] : ov[7]);

wire [1:0] mod = mrm[7:6];
wire [2:0] reg3 = mrm[5:3], rm3 = mrm[2:0];
wire       wide = op[0];
function [3:0] wreg(input [2:0] r); wreg = 4'd15 - {1'b0, r}; endfunction
function [3:0] breg(input [2:0] r); breg = 4'd15 - {2'b00, r[1:0]}; endfunction
function [7:0] lane(input [15:0] w, input hi); lane = hi ? w[15:8] : w[7:0]; endfunction

reg cond;
always @* begin
	case (op[3:1])
		0: cond = of; 1: cond = cf; 2: cond = zf; 3: cond = cf | zf; 4: cond = sf; 5: cond = pf; 6: cond = sf ^ of; default: cond = zf | (sf ^ of);
	endcase
	if (op[0]) cond = ~cond;
end
wire is_str  = op[7:4] == 4'hA && op[3:0] >= 4 && op[3:1] != 4;
wire s_load  = op[3:1] == 2 || op[3:1] == 3 || op[3:1] == 6;      // movs cmps lods read DS0:IX
wire s_dst   = op[3:1] != 6;                                     // all but lods use DS1:IY
wire s_cmp   = op[3:1] == 3 || op[3:1] == 7;

// division: 32 or 16 bit by 16 or 8 bit, one bit a clock
reg [31:0] dv;
reg [16:0] dr;
reg [15:0] dd;
reg        dneg, rneg;
wire [16:0] dsub = {dr[15:0], dv[31]} - {1'b0, dd};
reg signed [16:0] ma, mb;
reg signed [33:0] mp;
always @(posedge clk) mp <= ma * mb;

//------------------------------------------------------------------ timers and serial ports
reg [15:0] tm0, md0, tm1, md1;
reg  [7:0] tmc0, tmc1, scm[0:1], scc[0:1], brg[0:1];
reg  [6:0] pre0, pre1;
reg [23:0] stm[0:1];
reg  [3:0] scnt[0:1];
reg        stx[0:1];                   // a byte waits
wire [23:0] bit0 = (24'd2 << scc[0][3:0]) * (brg[0] == 0 ? 24'd256 : {16'd0, brg[0]});
wire [23:0] bit1 = (24'd2 << scc[1][3:0]) * (brg[1] == 0 ? 24'd256 : {16'd0, brg[1]});
reg        p0_old;

//------------------------------------------------------------------ helpers
reg  [9:0] add;                        // clocks added in this step
task fetch(input st_t r);
	begin
		m_req <= 1; m_code <= 1; m_wr <= 0; m_w <= 0; m_a <= {ps, 4'h0} + {4'h0, ip};
		ip <= ip + 1'd1; nb <= nb + 1'd1; ret <= r; st <= S_MEM;
	end
endtask
task mem(input wr_, input w_, input [19:0] a_, input [15:0] d_, input st_t r);
	begin m_req <= 1; m_code <= 0; m_wr <= wr_; m_w <= w_; m_a <= a_; m_d <= d_; ret <= r; st <= S_MEM; end
endtask
task rd2(input [3:0] a_, input [3:0] b_, input st_t r);
	begin ra <= {bank, a_}; rb <= {bank, b_}; ret <= r; st <= S_WAIT; end
endtask
task wrw(input [3:0] a_, input [15:0] d_);
	begin we <= 2'b11; wa <= {bank, a_}; wd <= d_; end
endtask
task wrb(input [2:0] r, input [7:0] d_);
	begin we <= r[2] ? 2'b10 : 2'b01; wa <= {bank, breg(r)}; wd <= {d_, d_}; end
endtask
task szp(input w_, input [15:0] v);
	begin sf <= w_ ? v[15] : v[7]; zf <= w_ ? v == 0 : v[7:0] == 0; pf <= ~^v[7:0]; end
endtask
task setpsw(input [15:0] v);
	begin cf <= v[0]; ibrk <= v[1]; pf <= v[2]; f0 <= v[3]; af <= v[4]; f1 <= v[5]; zf <= v[6]; sf <= v[7]; tf <= v[8]; ief <= v[9]; df <= v[10]; of <= v[11]; mf <= v[15]; end
endtask
// result of the running instruction to where the ModR/M byte points
task wbrm(input w_, input [15:0] v);
	begin
		if (is_mem) mem(1, w_, ea, v, S_END);
		else begin if (w_) wrw(wreg(rm3), v); else wrb(rm3, v[7:0]); st <= S_END; end
	end
endtask

// what an instruction needs
reg  [2:0] ik;                         // 0 none, 1 byte, 2 word, 3 byte with its sign, 4 two words
reg        has_mrm;
always @* begin
	has_mrm = 0; ik = 0;
	casez (op)
		8'b00??_?0??: has_mrm = 1;
		8'b00??_?100: ik = 1;
		8'b00??_?101: ik = 2;
		8'h68: ik = 2; 8'h6A: ik = 3; 8'h69: begin has_mrm = 1; ik = 2; end 8'h6B: begin has_mrm = 1; ik = 3; end
		8'h7?: ik = 3;
		8'h80, 8'h82, 8'hC0, 8'hC1, 8'hC6: begin has_mrm = 1; ik = 1; end
		8'h81, 8'hC7: begin has_mrm = 1; ik = 2; end
		8'h83: begin has_mrm = 1; ik = 3; end
		8'b1000_01??, 8'b1000_1???, 8'hC4, 8'hC5, 8'b1101_00??, 8'b1101_1???, 8'hFE, 8'hFF: has_mrm = 1;
		8'hF6: begin has_mrm = 1; ik = reg3[2:1] == 0 ? 3'd1 : 3'd0; end
		8'hF7: begin has_mrm = 1; ik = reg3[2:1] == 0 ? 3'd2 : 3'd0; end
		8'h9A, 8'hEA, 8'hC8: ik = 4;
		8'hA0, 8'hA1, 8'hA2, 8'hA3, 8'hA9, 8'hC2, 8'hCA, 8'hE8, 8'hE9: ik = 2;
		8'hA8, 8'hCD, 8'hD4, 8'hD5, 8'hE4, 8'hE5, 8'hE6, 8'hE7: ik = 1;
		8'hB?: ik = op[3] ? 3'd2 : 3'd1;
		8'hE0, 8'hE1, 8'hE2, 8'hE3, 8'hEB: ik = 3;
		default: ;
	endcase
	if (x0f) begin has_mrm = 1; ik = op2[7:3] == 5'b00011 ? 3'd1 : 3'd0; end
end
wire opw = x0f ? op2[0] & (op2[7:4] == 1) | op2 == 8'h2D | op2 == 8'h94 | op2 == 8'h95
         : (op[7:1] == 7'h34 || op == 8'h6B || op == 8'h8C || op == 8'h8E || op == 8'h8D || op == 8'h8F || op == 8'hC4 || op == 8'hC5) ? 1'b1 : op[0];
// the memory operand is not read by these
wire norm = ~x0f && (op[7:1] == 7'h44 || op == 8'h8C || op == 8'h8D || op == 8'h8F || op[7:1] == 7'h63);
wire [13:0] clks = v25_clocks(op);

wire [19:0] sbase = {segv, 4'h0};
wire [15:0] eo_n = eo + imm;
wire  [7:0] bitm = 8'd1 << imm[2:0];
wire [15:0] bitw = 16'd1 << (op2[3] ? {opw & imm[3], imm[2:0]} : {opw & acc[3], acc[2:0]});
wire [7:0] al = acc[7:0], ah = acc[15:8];
wire       lowadj = af || al[3:0] > 9;
wire [15:0] cx1 = cx - 1'd1;
wire [15:0] delta = df ? (op[0] ? 16'hFFFE : 16'hFFFF) : (op[0] ? 16'd2 : 16'd1);
wire [7:0] adj1 = al + (lowadj ? (op[3] ? 8'hFA : 8'h06) : 8'h00);
wire       adjc = cf | al > (af ? 8'h9F : 8'h99);
wire [7:0] adj2 = adj1 + (adjc ? (op[3] ? 8'hA0 : 8'h60) : 8'h00);
// one step of a shift
reg [16:0] sh;
wire       top = opw ? rmv[15] : rmv[7];
always @* case (reg3)
	0: sh = {top, rmv[14:0], top};
	1: sh = {rmv[0], opw ? {rmv[0], rmv[15:1]} : {8'd0, rmv[0], rmv[7:1]}};
	2: sh = {top, rmv[14:0], cf};
	3: sh = {rmv[0], opw ? {cf, rmv[15:1]} : {8'd0, cf, rmv[7:1]}};
	4, 6: sh = {top, rmv[14:0], 1'b0};
	5: sh = {rmv[0], opw ? {1'b0, rmv[15:1]} : {9'd0, rmv[7:1]}};
	default: sh = {rmv[0], opw ? {rmv[15], rmv[15:1]} : {8'd0, rmv[7], rmv[7:1]}};
endcase

integer k;
always @(posedge clk) if (run) begin
	add = 0;
	we <= 0; m_req <= 0; m_ok <= 0; sfr_wr <= 0; sfr_rd <= 0; p2_wr <= 0; dbg_start <= 0; odd <= 0;
	pset = 0;
	irq <= i_any; q_lvl <= i_lvl; q_src <= i_src; q_vec <= i_vec;

	//------------------------------------------------------------- memory
	case (mst)
		M_IDLE: if (m_req) begin mst <= M_GO; m_two <= 0; end
		M_GO:
			if (m_in) begin
				if (m_a[8]) begin
					sfr_a <= m_a[7:0]; sfr_d <= m_two ? m_d[15:8] : m_d[7:0]; sfr_wr <= m_wr; sfr_rd <= ~m_wr; mst <= M_R1;
				end else begin
					rb <= m_a[7:1]; mst <= M_R1;
					if (m_wr) begin we <= m_a[0] ? 2'b10 : 2'b01; wa <= m_a[7:1]; wd <= m_two ? {2{m_d[15:8]}} : {2{m_d[7:0]}}; end
				end
			end else begin
				x_req <= 1; x_wr <= m_wr; x_a <= m_a; x_d <= m_two ? m_d[15:8] : m_d[7:0]; mst <= M_EXT;
			end
		M_EXT: if (x_ack) begin
			x_req <= 0; mst <= M_NEXT;
			if (m_two) m_q[15:8] <= x_q; else m_q[7:0] <= x_q;
		end
		M_R1: mst <= M_R2;
		M_R2: begin
			mst <= M_NEXT;
			if (m_two) m_q[15:8] <= m_a[8] ? sfr_q : lane(qb, m_a[0]); else m_q[7:0] <= m_a[8] ? sfr_q : lane(qb, m_a[0]);
		end
		default: begin       // M_NEXT
			if (m_w & ~m_two) begin m_two <= 1; m_a <= m_a + 1'd1; mst <= M_GO; end
			else begin m_ok <= 1; mst <= M_IDLE; end
		end
	endcase

	//------------------------------------------------------------- program
	case (st)
		S_RESET: begin
			ip <= 0; {cf, af, sf, tf, ief, df, of, f0, f1, mf} <= 0; pf <= 0; zf <= 0; ibrk <= 1; bank <= 7;
			ispr <= 0; irqs <= 0; noint <= 0; halted <= 0; flush <= 0; cnt <= 0; st <= S_RES2;
		end
		S_RES2: begin
			cnt <= cnt + 1'd1;
			case (cnt)
				0: wrw(PS, 16'hFFFF); 1: wrw(SS, 0); 2: wrw(DS0, 0); 3: wrw(DS1, 0);
				default: st <= S_POLL;
			endcase
			irq_v <= 0;
		end
		S_POLL: begin
			irq_v <= 1;
			if (paid && ~qrun && irq_v) begin
				ip0 <= ip; cur <= 0; nb <= 0; seg_ovr <= 0; rep <= 0; x0f <= 0; is_mem <= 0; noint <= 0; irq_v <= 0;
				if (halted) begin if (irq) halted <= 0; else irq_v <= 1; end
				else if (irq & ief & ~noint) begin
					pset[q_src] = 1;           // taken back below
					if (macro[q_src]) odd <= 1;
					else begin
						irqs <= {3'd0, q_vec}; ispr[q_lvl] <= 1; add = INT_CLKS;
						if (bsw[q_src]) begin step <= q_lvl; st <= S_BANK; end
						else begin imm <= {9'd0, q_vec, 2'b00}; st <= S_INT; end
					end
				end
				else rd2(PS, PS, S_START);
			end
		end
		S_START: begin ps <= qa; dbg_start <= 1; dbg_pc <= {qa, 4'h0} + {4'h0, ip}; st <= S_START2; end
		S_START2: fetch(S_OP);
		S_OP: begin op <= mf ? m_q[7:0] : v25_opcode(m_q[7:0]); st <= S_DEC; end
		S_WAIT: st <= ret;
		S_MEM: if (m_ok) st <= ret;

		S_DEC: begin
			step <= 0;
			casez (op)
				8'b001?_?110: begin seg_ovr <= 1; seg_sel <= 4'd7 - {2'd0, op[4:3]}; add = 2; fetch(S_OP); end
				8'h64, 8'h65, 8'hF2, 8'hF3: begin rep <= 1; repk <= {op[7], op[0]}; add = 2; fetch(S_OP); end
				8'hF0: begin noint <= 1; add = 2; st <= S_END; end
				8'h0F: fetch(S_0F);
				default: begin
					if (has_mrm) fetch(S_MRM);
					else if (is_str) st <= S_STR;
					else if (ik != 0) fetch(S_IMM);
					else st <= S_REG;
				end
			endcase
			if (op == 8'h62 || op == 8'h63 || op == 8'h66 || op == 8'h67 || op[7:2] == 6'b0110_11 || op == 8'hF1 || op[7:2] == 6'b1110_01 || op[7:2] == 6'b1110_11) odd <= 1;
		end
		S_0F: begin
			op2 <= m_q[7:0]; x0f <= 1;
			case (m_q[7:0])
				8'h91: rd2(PSWS, PCS, S_RETB);
				8'h92: begin
					add = 2; noint <= 1; st <= S_END;
					ispr <= ispr & (ispr - 1'd1);
				end
				8'h25: begin add = 16; rd2(PSWS, PSWS, S_SPA); end
				8'h9C: fetch(S_BT);
				8'h9E: begin odd <= 1; halted <= 1; st <= S_END; end
				default: begin fetch(S_MRM); if (m_q[7:4] != 1 && m_q[7:0] != 8'h28 && m_q[7:0] != 8'h2A && m_q[7:0] != 8'h2D && m_q[7:0] != 8'h94 && m_q[7:0] != 8'h95) odd <= 1; end
			endcase
		end

		//--------------------------------------------- operands
		S_MRM: begin
			mrm <= m_q[7:0]; eo <= 0; imm <= 0; is_mem <= ~&m_q[7:6];
			if (&m_q[7:6]) st <= S_IMMGOT;             // "ik" of F6 and F7 needs the new mrm
			else begin
				ndisp <= m_q[7:6] == 0 ? (m_q[2:0] == 6 ? 2'd2 : 2'd0) : m_q[7:6];
				st <= S_DISP;
			end
		end
		S_DISP: begin
			if (ndisp == 0) begin
				if (mod == 0 && rm3 == 6) rd2(DS0, seg_ovr ? seg_sel : DS0, S_EA2);
				else case (rm3)
					0: rd2(BW, IX, S_EA); 1: rd2(BW, IY, S_EA); 2: rd2(BP, IX, S_EA); 3: rd2(BP, IY, S_EA);
					4: rd2(IX, IX, S_EA); 5: rd2(IY, IY, S_EA); 6: rd2(BP, BP, S_EA); 7: rd2(BW, BW, S_EA);
				endcase
			end else begin step <= 0; fetch(S_EA3); end
		end
		S_EA3: begin
			if (step == 0) begin
				imm <= {{8{m_q[7]}}, m_q[7:0]};
				if (ndisp == 2) begin step <= 1; fetch(S_EA3); end else begin ndisp <= 0; st <= S_DISP; end
			end else begin imm[15:8] <= m_q[7:0]; ndisp <= 0; st <= S_DISP; end
		end
		S_EA: begin
			eo <= rm3[2] ? qa : qa + qb;
			rd2(DS0, seg_ovr ? seg_sel : (rm3 == 2 || rm3 == 3 || rm3 == 6) ? SS : DS0, S_EA2);
		end
		S_EA2: begin segv <= qb; eo <= eo_n; st <= S_EA4; end
		S_EA4: begin ea <= sbase + {4'd0, eo}; st <= S_IMMGOT; end

		S_IMMGOT: begin                                // address done, now the constant
			step <= 0;
			if (ik != 0) fetch(S_IMM); else st <= S_REG;
		end
		S_IMM: begin
			if (step == 0) begin
				imm <= {ik == 3 ? {8{m_q[7]}} : 8'd0, m_q[7:0]};
				if (ik == 2 || ik == 4) begin step <= 1; fetch(S_IMM); end else begin step <= 0; st <= S_REG; end
			end
			else if (step == 1) begin imm[15:8] <= m_q[7:0]; if (ik == 4) begin step <= 2; fetch(S_IMM); end else begin step <= 0; st <= S_REG; end end
			else if (step == 2) begin imm2 <= {8'd0, m_q[7:0]}; if (op != 8'hC8) begin step <= 3; fetch(S_IMM); end else begin step <= 0; st <= S_REG; end end
			else begin imm2[15:8] <= m_q[7:0]; step <= 0; st <= S_REG; end
		end
		// registers: the one of "rm" and the one of "reg", then the accumulator and CW
		S_REG:
			if (has_mrm) rd2(opw ? wreg(rm3) : breg(rm3), (op == 8'h8C && ~x0f) ? 4'd7 - {2'd0, reg3[1:0]} : opw ? wreg(reg3) : breg(reg3), S_REG2);
			else rd2(AW, CW, S_X1);
		S_REG2: begin
			rmv <= opw ? qa : {8'd0, lane(qa, rm3[2])}; rgv <= opw ? qb : {8'd0, lane(qb, reg3[2])};
			rd2(AW, CW, S_RM);
		end
		S_RM: begin
			acc <= x0f && op2[7:4] == 1 ? qb : qa; cx <= qb;  // the bit instructions take the number from CL
			if (is_mem & ~norm) mem(0, opw, ea, 0, S_RMGOT); else st <= S_EX;
			if (~x0f) add = {3'd0, is_mem ? clks[6:0] : clks[13:7]};
		end
		S_RMGOT: begin rmv <= opw ? m_q : {8'd0, m_q[7:0]}; st <= S_EX; end

		//--------------------------------------------- instructions with ModR/M
		S_EX: begin
			st <= S_END;
			if (x0f) begin
				casez (op2)
				8'h1?: begin
					case (op2[2:1])
						0: begin zf <= (rmv & bitw) == 0; cf <= 0; of <= 0; add = op2[3] ? 6 : 7; end
						1: begin wbrm(opw, rmv & ~bitw); add = op2[3] ? 7 : 8; end
						2: begin wbrm(opw, rmv | bitw); add = op2[3] ? 6 : 7; end
						3: begin wbrm(opw, rmv ^ bitw); add = op2[3] ? 6 : 7; end
					endcase
				end
				8'h28: begin wrb(0, {al[7:4], rmv[7:4]}); pv <= {8'd0, rmv[3:0], al[3:0]}; st <= S_WB; add = is_mem ? 21 : 17; end
				8'h2A: begin wrb(0, {al[7:4], rmv[3:0]}); pv <= {8'd0, al[3:0], rmv[7:4]}; st <= S_WB; add = is_mem ? 27 : 21; end
				8'h2D: begin add = 15; step <= rmv[2:0]; st <= S_BANK; end
				8'h94: begin add = 20; step <= rmv[2:0]; wrw(PSWS, psw); st <= S_X6; end
				8'h95: begin add = 11; step <= rmv[2:0]; rd2(SS, SP, S_SPB); end
				default: ;
				endcase
			end
			else casez (op)
				8'b00??_?0??, 8'b1000_00??, 8'b1000_010?: begin
					alu_f <= op[7:2] == 6'b100001 ? 3'd4 : op[7] ? reg3 : op[5:3]; alu_w <= opw;
					alu_a <= ~op[7] & op[1] ? rgv : rmv; alu_b <= op[7:2] == 6'b100001 ? rgv : op[7] ? imm : op[1] ? rmv : rgv;
					if (op[7:2] == 6'b1000_00 && reg3 == 7 && is_mem) add = op[0] ? 10'h3FC : 10'h3FE;     // 4 or 2 less
					st <= S_X2;
				end
				8'b1000_011?: begin if (opw) wrw(wreg(reg3), rmv); else wrb(reg3, rmv[7:0]); pv <= rgv; st <= S_WB; end
				8'b1000_100?, 8'h8C: wbrm(opw, rgv);
				8'b1000_101?: if (opw) wrw(wreg(reg3), rmv); else wrb(reg3, rmv[7:0]);
				8'h8D: wrw(wreg(reg3), eo);
				8'h8E: begin wrw(4'd7 - {2'd0, reg3[1:0]}, rmv); noint <= 1; end
				8'h8F: begin pret <= S_X3; st <= S_POP; end
				8'hC4, 8'hC5: begin wrw(wreg(reg3), rmv); mem(0, 1, sbase + {4'd0, eo + 16'd2}, 0, S_X3); end
				8'b1100_011?: wbrm(opw, imm);
				8'b1100_000?, 8'b1101_00??: begin
					cnt <= op[4] ? (op[1] ? cx[7:0] : 8'd1) : imm[7:0]; st <= S_SHIFT; step <= 0;
				end
				8'h69, 8'h6B: begin ma <= $signed(rmv); mb <= $signed(imm); st <= S_MUL; end
				8'b1111_011?: case (reg3)
					0, 1: begin alu_f <= 4; alu_w <= opw; alu_a <= rmv; alu_b <= imm; add = opw ? (is_mem ? 11 : 4) : (is_mem ? 14 : 7); st <= S_X2; end
					2: begin wbrm(opw, ~rmv); add = is_mem ? (opw ? 18 : 14) : 5; end
					3: begin alu_f <= 5; alu_w <= opw; alu_a <= 0; alu_b <= rmv; add = is_mem ? (opw ? 18 : 14) : 5; st <= S_X2; end
					4: begin ma <= $signed({1'b0, opw ? acc : {8'd0, al}}); mb <= $signed({1'b0, rmv}); add = opw ? (is_mem ? 37 : 32) : (is_mem ? 29 : 24); st <= S_MUL; end
					5: begin ma <= opw ? $signed(acc) : $signed(al); mb <= opw ? $signed(rmv) : $signed(rmv[7:0]); add = opw ? (is_mem ? 46 : 39) : (is_mem ? 36 : 31); st <= S_MUL; end
					default: begin add = reg3[0] ? (opw ? (is_mem ? 61 : 54) : (is_mem ? 51 : 46)) : (opw ? (is_mem ? 46 : 39) : (is_mem ? 36 : 31)); rd2(DW, DW, S_DIV); end
				endcase
				8'b1111_111?: case (reg3)
					0, 1: begin
						res <= reg3[0] ? rmv - 1'd1 : rmv + 1'd1; add = is_mem ? (opw ? 18 : 14) : (opw ? 2 : 5); st <= S_X4;
					end
					2: begin add = is_mem ? 29 : 22; pv <= ip; ip <= rmv; flush <= 1; pret <= S_END; st <= S_PUSH; end
					3: begin add = is_mem ? 39 : 38; pv <= ps; pret <= S_X5; st <= S_PUSH; end
					4: begin add = 13; ip <= rmv; flush <= 1; end
					5: begin add = 15; ip <= rmv; flush <= 1; mem(0, 1, sbase + {4'd0, eo + 16'd2}, 0, S_X5); end
					default: begin add = 4; pv <= rmv; pret <= S_END; st <= S_PUSH; end
				endcase
				default: ;                             // D8 to DF: no coprocessor
			endcase
		end
		S_WB: wbrm(opw, pv);
		S_X2: begin                                    // result of the arithmetic unit
			if (alu_f == 7 || op[7:1] == 7'h42 || op[7:1] == 7'h7B && reg3[2:1] == 0 || op[7:1] == 7'h54) st <= S_END;
			else if (op[7:6] == 0 && op[2]) begin if (alu_w) wrw(AW, alu_r); else wrb(0, alu_r[7:0]); st <= S_END; end
			else if (op[7:6] == 0 && op[1]) begin if (alu_w) wrw(wreg(reg3), alu_r); else wrb(reg3, alu_r[7:0]); st <= S_END; end
			else wbrm(alu_w, alu_r);
			cf <= alu_c; af <= alu_ac; of <= alu_o; szp(alu_w, alu_r);
		end
		S_X3:
			if (op == 8'h8F) wbrm(1, m_q);
			else begin wrw(op[0] ? DS0 : DS1, m_q); st <= S_END; end
		S_X4: begin                                    // inc and dec of FE, FF
			wbrm(opw, res); szp(opw, res); af <= rmv[4] ^ res[4];
			of <= opw ? rmv == (reg3[0] ? 16'h8000 : 16'h7FFF) : rmv[7:0] == (reg3[0] ? 8'h80 : 8'h7F);
		end
		S_X5:                                          // far call and jump through memory
			if (op == 8'hFF && reg3 == 3) begin
				if (step == 0) begin step <= 1; pv <= ip; pret <= S_X5; st <= S_PUSH; end
				else if (step == 1) begin step <= 2; ip <= rmv; flush <= 1; mem(0, 1, sbase + {4'd0, eo + 16'd2}, 0, S_X5); end
				else begin wrw(PS, m_q); st <= S_END; end
			end else begin wrw(PS, m_q); st <= S_END; end
		S_X6: begin wrw(PCS, ip); st <= S_X6B; end

		//--------------------------------------------- shifts, multiply, divide
		S_SHIFT:
			if (cnt == 0) begin if (step[0]) begin if (reg3[2]) szp(opw, rmv); wbrm(opw, rmv); end else st <= S_END; end
			else begin
				cnt <= cnt - 1'd1; step <= 1; rmv <= opw ? sh[15:0] : {8'd0, sh[7:0]}; cf <= sh[16];
				if (~reg3[2]) add = op[7:1] == 7'h68 ? 10'd0 : 10'd2; else add = 1;
				if (op[7:1] == 7'h68) of <= reg3 == 7 ? 1'b0 : opw ? rmv[15] ^ sh[15] : rmv[7] ^ sh[7];
			end
		S_MUL: st <= S_MUL2;                           // mp is ready one clock later
		S_MUL2: begin
			st <= S_END;
			if (op[7:4] == 6) begin wrw(wreg(reg3), mp[15:0]); cf <= mp[31:15] != {17{mp[15]}}; of <= mp[31:15] != {17{mp[15]}}; end
			else begin
				wrw(AW, mp[15:0]);
				if (opw) begin
					cf <= reg3[0] ? mp[31:15] != {17{mp[15]}} : mp[31:16] != 0; of <= reg3[0] ? mp[31:15] != {17{mp[15]}} : mp[31:16] != 0;
					pv <= mp[31:16]; st <= S_DIV3; step <= 7;
				end else begin cf <= reg3[0] ? mp[15:7] != {9{mp[7]}} : mp[15:8] != 0; of <= reg3[0] ? mp[15:7] != {9{mp[7]}} : mp[15:8] != 0; end
			end
		end
		S_DIV: begin : div
			reg [31:0] n; reg [15:0] d;
			n = opw ? {qa, acc} : {{16{reg3[0] & acc[15]}}, acc}; d = opw ? rmv : {{8{reg3[0] & rmv[7]}}, rmv[7:0]};
			dneg <= reg3[0] & (n[31] ^ d[15]); rneg <= reg3[0] & n[31];
			dv <= reg3[0] & n[31] ? -n : n; dd <= reg3[0] & d[15] ? -d : d; dr <= 0; cnt <= 32; st <= S_DIV2;
			if (d == 0) begin cf <= 0; of <= 0; imm <= 0; st <= S_INT; end
		end
		S_DIV2: begin
			cnt <= cnt - 1'd1; dv <= {dv[30:0], ~dsub[16]}; dr <= dsub[16] ? {dr[15:0], dv[31]} : dsub;
			if (cnt == 1) begin step <= 0; st <= S_DIV3; end
		end
		S_DIV3:
			if (step == 7) begin wrw(DW, pv); st <= S_END; end
			else if (opw ? (reg3[0] ? dv > 32'h7FFF : dv > 32'hFFFF) : (reg3[0] ? dv > 32'h7F : dv > 32'hFF)) begin cf <= 0; of <= 0; imm <= 0; st <= S_INT; end
			else begin
				cf <= 1; of <= 1;                       // as MAME has it for this chip
				if (opw) begin wrw(AW, dneg ? -dv[15:0] : dv[15:0]); pv <= rneg ? -dr[15:0] : dr[15:0]; step <= 7; end
				else begin wrw(AW, {rneg ? -dr[7:0] : dr[7:0], dneg ? -dv[7:0] : dv[7:0]}); st <= S_END; end
			end

		//--------------------------------------------- stack
		S_PUSH: rd2(SP, SS, S_PUSH2);
		S_PUSH2: begin wrw(SP, qa - 16'd2); mem(1, 1, {qb, 4'h0} + {4'h0, qa - 16'd2}, pv, pret); end
		S_POP: rd2(SP, SS, S_POP2);
		S_POP2: begin wrw(SP, qa + 16'd2); mem(0, 1, {qb, 4'h0} + {4'h0, qa}, 0, pret); end

		//--------------------------------------------- instructions without ModR/M
		S_X1: begin
			acc <= qa; cx <= qb; add = {3'd0, clks[13:7]}; st <= S_END;
			casez (op)
				8'b00??_?10?: begin alu_f <= op[5:3]; alu_w <= op[0]; alu_a <= qa; alu_b <= imm; st <= S_X2; end
				8'b000?_?110: rd2(4'd7 - {2'd0, op[4:3]}, SP, S_ALL);             // push segment
				8'b000?_?111: begin pret <= S_ALL2; st <= S_POP; if (op == 8'h17) noint <= 1; end
				8'h27, 8'h2F, 8'h37, 8'h3F: st <= S_ALL;
				8'h4?, 8'b0101_0???: rd2(wreg(op[2:0]), wreg(op[2:0]), S_ALL);
				8'b0101_1???: begin pret <= S_ALL2; st <= S_POP; end
				8'h60, 8'h61: begin step <= 0; st <= S_ALL; end
				8'h68, 8'h6A: begin pv <= imm; pret <= S_END; st <= S_PUSH; end
				8'h7?: if (cond) begin ip <= ip + imm; add = 15; flush <= 1; end else flush <= 1;
				8'h90: ;
				8'b1001_0???: rd2(wreg(op[2:0]), wreg(op[2:0]), S_ALL);
				8'h98: wrb(4, {8{qa[7]}});
				8'h99: wrw(DW, {16{qa[15]}});
				8'h9A: begin pv <= ps; pret <= S_ALL2; step <= 0; st <= S_PUSH; end
				8'h9C: begin pv <= psw; pret <= S_END; st <= S_PUSH; end
				8'h9D: begin pret <= S_ALL2; st <= S_POP; end
				8'h9E: begin cf <= qa[8]; pf <= qa[10]; af <= qa[12]; zf <= qa[14]; sf <= qa[15]; end
				8'h9F: wrb(4, psw[7:0]);
				8'b1010_00??: rd2(seg_ovr ? seg_sel : DS0, AW, S_ALL);
				8'b1010_100?: begin alu_f <= 4; alu_w <= op[0]; alu_a <= qa; alu_b <= imm; st <= S_X2; end
				8'b1011_0???: wrb(op[2:0], imm[7:0]);
				8'b1011_1???: wrw(wreg(op[2:0]), imm);
				8'hC2, 8'hC3, 8'hCA, 8'hCB, 8'hCF: begin step <= 0; pret <= S_ALL2; st <= S_POP; end
				8'hC8: begin pv <= 0; rd2(BP, SP, S_ALL); if (imm2 != 0) odd <= 1; end
				8'hC9: rd2(BP, SS, S_ALL);
				8'hCC: begin imm <= 16'd12; st <= S_INT; end
				8'hCD: begin imm <= {6'd0, imm[7:0], 2'b00}; st <= S_INT; end
				8'hCE: if (of) begin imm <= 16'd16; add = 55; st <= S_INT; end
				8'hD4: begin dv <= {16'd0, qa[7:0], 8'd0}; dv[31:24] <= 0; cnt <= 0; st <= S_ALL; step <= 0; rmv <= {8'd0, qa[7:0]}; res <= 0; end
				8'hD5: begin wrw(AW, {8'd0, qa[7:0] + {qa[12:8], 3'd0} + {qa[14:8], 1'b0}}); szp(0, {8'd0, qa[7:0] + {qa[12:8], 3'd0} + {qa[14:8], 1'b0}}); end
				8'hD6: wrb(0, {8{cf}});
				8'hD7: rd2(BW, seg_ovr ? seg_sel : DS0, S_ALL);
				8'b1110_000?, 8'hE2: begin
					wrw(CW, qb - 1'd1);
					if (qb != 1 && (op[1] || zf == op[0])) begin ip <= ip + imm; add = 17; end
				end
				8'hE3: if (qb == 0) begin ip <= ip + imm; add = 15; end
				8'hE8: begin pv <= ip; ip <= ip + imm; flush <= 1; pret <= S_END; st <= S_PUSH; end
				8'hE9: begin ip <= ip + imm; flush <= 1; end
				8'hEA: begin ip <= imm; wrw(PS, imm2); flush <= 1; end
				8'hEB: ip <= ip + imm;
				8'hF4: halted <= 1;
				8'hF5: cf <= ~cf;
				8'hF8: cf <= 0; 8'hF9: cf <= 1; 8'hFA: ief <= 0; 8'hFB: ief <= 1; 8'hFC: df <= 0; 8'hFD: df <= 1;
				8'hE4, 8'hEC: wrb(0, 8'hFF);
				8'hE5, 8'hED: wrw(AW, 16'hFFFF);
				default: ;
			endcase
		end
		S_ALL: begin
			st <= S_END;
			casez (op)
				8'b000?_?110, 8'b0101_0???: begin pv <= op == 8'h54 ? qa - 16'd2 : qa; pret <= S_END; st <= S_PUSH; end
				8'h27, 8'h2F: begin wrb(0, adj2); szp(0, {8'd0, adj2}); if (lowadj) af <= 1; cf <= adjc; end
				8'h37, 8'h3F: begin
					af <= lowadj; cf <= lowadj;
					if (lowadj) wrw(AW, {ah + (op[3] ? 8'hFF : 8'h01), 4'd0, op[3] ? al[3:0] - 4'd6 : al[3:0] + 4'd6}); else wrw(AW, {ah, 4'd0, al[3:0]});
				end
				8'h4?: begin
					res = op[3] ? qa - 1'd1 : qa + 1'd1;
					wrw(wreg(op[2:0]), res); szp(1, res); af <= qa[4] ^ res[4]; of <= qa == (op[3] ? 16'h8000 : 16'h7FFF);
				end
				8'b1001_0???: begin wrw(AW, qa); pv <= acc; st <= S_ALL3; end
				8'b1010_00??: begin
					ea <= {qa, 4'h0} + {4'd0, imm};
					if (op[1]) mem(1, op[0], {qa, 4'h0} + {4'd0, imm}, qb, S_END); else mem(0, op[0], {qa, 4'h0} + {4'd0, imm}, 0, S_ALL2);
				end
				8'h60: begin                            // the SP pushed is the one before
					if (step == 0) begin rd2(SP, SP, S_ALL3); end
				end
				8'h61: begin pret <= S_ALL2; st <= S_POP; end
				8'hC8: begin pv <= qa; res <= qb - 16'd2; pret <= S_ALL3; st <= S_PUSH; end
				8'hC9: begin wrw(SP, qa + 16'd2); mem(0, 1, {qb, 4'h0} + {4'd0, qa}, 0, S_ALL2); end
				8'hD4: if (rmv[7:0] >= 10) begin rmv[7:0] <= rmv[7:0] - 8'd10; res <= res + 1'd1; st <= S_ALL; end
					else begin wrw(AW, {res[7:0], rmv[7:0]}); szp(1, {res[7:0], rmv[7:0]}); end
				8'hD7: mem(0, 0, {qb, 4'h0} + {4'd0, qa + {8'd0, al}}, 0, S_ALL2);
				default: ;
			endcase
		end
		S_ALL2: begin                                  // m_q is there
			st <= S_END;
			casez (op)
				8'b000?_?111: wrw(4'd7 - {2'd0, op[4:3]}, m_q);
				8'b0101_1???: wrw(wreg(op[2:0]), m_q);
				8'h61: begin
					if (step != 3) wrw(wreg(3'd7 - step), m_q);
					step <= step + 1'd1; if (step != 7) begin pret <= S_ALL2; st <= S_ALL3; end
				end
				8'h9A: if (step == 0) begin step <= 1; pv <= ip; st <= S_PUSH; end else begin ip <= imm; wrw(PS, imm2); flush <= 1; end
				8'h9D: setpsw(m_q);
				8'hA0, 8'hD7: wrb(0, m_q[7:0]);
				8'hA1: wrw(AW, m_q);
				8'hC9: wrw(BP, m_q);
				8'hC2, 8'hC3, 8'hCA, 8'hCB, 8'hCF:
					if (step == 0) begin ip <= m_q; flush <= 1; step <= 1; if (op[3]) st <= S_ALL3; else if (~op[0]) rd2(SP, SP, S_SP); end
					else if (step == 1) begin wrw(PS, m_q); step <= 2; if (op == 8'hCF) st <= S_ALL3; else if (~op[0]) rd2(SP, SP, S_SP); end
					else setpsw(m_q);
				default: ;
			endcase
		end
		S_ALL3: begin
			st <= S_END;
			casez (op)
				8'b1001_0???: wrw(wreg(op[2:0]), pv);
				8'h60:
					begin
						if (step == 0) res <= qa;
						st <= S_P1;
					end
				8'hC8: begin wrw(BP, res); pv <= res - imm; st <= S_P3; end
				default: st <= S_POP;                   // the next word from the stack
			endcase
		end
		S_P1: rd2(wreg(step), wreg(step), S_P2);
		S_P2: begin pv <= step == 4 ? res : qa; step <= step + 1'd1; pret <= step == 7 ? S_END : S_P1; st <= S_PUSH; end
		S_P3: begin wrw(SP, pv); st <= S_END; end
		S_SP: begin wrw(SP, qa + imm); st <= S_END; end

		//--------------------------------------------- strings
		S_STR: rd2(CW, AW, S_STR1);
		S_STR1: begin cx <= qa; acc <= qb; if (rep && qa == 0) st <= S_END; else rd2(IX, IY, S_STR2); end
		S_STR2: begin six <= qa; siy <= qb; rd2(seg_ovr ? seg_sel : DS0, DS1, S_STR3); end
		S_STR3: begin
			sseg <= qa; es <= qb; pv <= acc;
			if (s_load) mem(0, op[0], {qa, 4'h0} + {4'd0, six}, 0, S_STR4);
			else begin m_q <= acc; st <= S_STR4; end
		end
		S_STR4: begin
			pv <= m_q;
			if (s_cmp) mem(0, op[0], {es, 4'h0} + {4'd0, siy}, 0, S_STR5);
			else if (s_dst) mem(1, op[0], {es, 4'h0} + {4'd0, siy}, m_q, S_STR6);
			else begin if (op[0]) wrw(AW, m_q); else wrb(0, m_q[7:0]); st <= S_STR6; end
		end
		S_STR5: begin alu_f <= 7; alu_w <= op[0]; alu_a <= pv; alu_b <= m_q; st <= S_STR6; end
		S_STR6: begin
			if (s_cmp) begin cf <= alu_c; af <= alu_ac; of <= alu_o; szp(op[0], alu_r); end
			if (s_load) wrw(IX, six + delta);
			add = {3'd0, clks[13:7]}; st <= S_STR7;
		end
		S_STR7: begin if (s_dst) wrw(IY, siy + delta); cx <= cx1; st <= rep ? S_STR8 : S_END; end
		S_STR8: begin
			wrw(CW, cx); st <= S_STR8B; cnt <= 0;
		end
		S_STR8B: begin                                 // go on?
			cnt[0] <= 1;
			if (cx == 0 || (repk == 0 && cf) || (repk == 1 && ~cf) || (repk == 2 && zf && s_cmp) || (repk == 3 && ~zf && s_cmp)) st <= S_END;
			else if (paid && cnt[0]) begin
				if (irq & ief) begin ip <= ip0; flush <= 1; st <= S_END; end else st <= S_STR;
			end
		end

		//--------------------------------------------- register banks
		S_BANK: begin res <= psw; tf <= 0; ief <= 0; mf <= 0; bank <= step; st <= S_BANK2; end
		S_BANK2: begin wrw(PSWS, res); st <= S_BANK3; end
		S_BANK3: begin wrw(PCS, ip); rd2(VPC, VPC, S_BANK4); end
		S_BANK4: begin ip <= qa; flush <= 1; st <= S_END; end
		S_RETB: begin add = 12; ip <= qb; setpsw(qa); bank <= qa[14:12]; flush <= 1; st <= S_END; end
		S_X6B: begin bank <= step; st <= S_X6C; end
		S_X6C: rd2(PSWS, PCS, S_X6D);
		S_X6D: begin ip <= qb; setpsw(qa); flush <= 1; st <= S_END; end
		S_SPA: begin ra <= {qa[14:12], SS}; rb <= {qa[14:12], SP}; ret <= S_SPA2; st <= S_WAIT; end
		S_SPA2: begin wrw(SS, qa); pv <= qb; st <= S_SPA3; end
		S_SPA3: begin wrw(SP, pv); st <= S_END; end
		S_SPB: begin we <= 2'b11; wa <= {step, SS}; wd <= qa; pv <= qb; st <= S_SPB2; end
		S_SPB2: begin we <= 2'b11; wa <= {step, SP}; wd <= pv; st <= S_END; end

		//--------------------------------------------- interrupt through the table at 0, imm = its address
		S_INT: begin pv <= psw; tf <= 0; ief <= 0; mf <= 0; pret <= S_INT2; st <= S_PUSH; end
		S_INT2: begin mem(0, 1, {4'd0, imm}, 0, S_INT3); end
		S_INT3: begin res <= m_q; mem(0, 1, {4'd0, imm + 16'd2}, 0, S_INT4); end
		S_INT4: begin imm <= m_q; rd2(PS, PS, S_INT5); end
		S_INT5: begin pv <= qa; pret <= S_INT6; st <= S_PUSH; end
		S_INT6: begin pv <= ip; pret <= S_INT7; st <= S_PUSH; end
		S_INT7: begin ip <= res; wrw(PS, imm); flush <= 1; st <= S_END; end

		//--------------------------------------------- jump and clear if a bit of a special register is set
		S_BT: begin res[7:0] <= m_q[7:0]; fetch(S_BT2); end
		S_BT2: begin cnt <= 8'd1 << m_q[2:0]; fetch(S_BT3); end
		S_BT3: begin pv <= {{8{m_q[7]}}, m_q[7:0]}; mem(0, 0, {idb, 4'hF, res[7:0]}, 0, S_BT4); end
		S_BT4: begin
			add = 21; st <= S_END;
			if (|(m_q[7:0] & cnt)) begin add = 29; ip <= ip + pv; flush <= 1; mem(1, 0, {idb, 4'hF, res[7:0]}, {8'd0, m_q[7:0] & ~cnt}, S_END); end
		end

		S_END: begin
			if (~qrun) begin
				qrun <= 1; qcur <= cur; qn <= qn - $signed({4'd0, nb}); qflush <= flush; flush <= 0; irq_v <= 0; st <= S_POLL;
			end
		end
		default: st <= S_RESET;
	endcase
	cur <= cur + add;
	if (st == S_POLL && paid && ~qrun && irq_v) cur <= 0;

	// what the queue costs, as MAME counts it
	if (qrun) begin
		if (qn < 0) begin
			qn <= qn + 1'd1;
			if (qcur > 2) qcur <= qcur - 2'd2; else add = add + 2'd2;
		end
		else if (qflush) begin qn <= 0; qrun <= 0; end
		else if (qcur >= 2 && qn < 6) begin qcur <= qcur - 2'd2; qn <= qn + 1'd1; end
		else qrun <= 0;
	end
	debt <= debt + $signed({{6{add[9]}}, add}) - ((tick && debt > -16'sd64) ? 16'sd1 : 16'sd0);

	//------------------------------------------------------------- timers
	if (ce16) pdiv <= tick ? 3'd0 : pdiv + 1'd1;
	if (tick) begin
		pre0 <= pre0 == (tmc0[6] ? 7'd127 : 7'd5) ? 7'd0 : pre0 + 1'd1;
		if (tmc0[7] && ~tmc0[0] && pre0 == (tmc0[6] ? 7'd127 : 7'd5)) begin
			if (tm0 == 0) begin tm0 <= md0; pset[TU0] = 1; end else tm0 <= tm0 - 1'd1;
		end
		pre1 <= pre1 == (tmc1[6] ? 7'd127 : 7'd5) ? 7'd0 : pre1 + 1'd1;
		if (tmc1[7] && pre1 == (tmc1[6] ? 7'd127 : 7'd5)) begin
			if (tm1 == 0) begin tm1 <= md1; pset[TU2] = 1; if (~tmc0[0]) pset[TU1] = 1; end else tm1 <= tm1 - 1'd1;
		end
		for (k = 0; k < 2; k = k + 1) if (scnt[k] != 0) begin
			stm[k] <= stm[k] - 1'd1;
			if (stm[k] == 1) begin
				stm[k] <= k == 0 ? bit0 : bit1; scnt[k] <= scnt[k] - 1'd1;
				if (scnt[k] == 1) pset[k == 0 ? ST0 : ST1] = 1;
			end
		end
	end
	for (k = 0; k < 2; k = k + 1) if (stx[k] && scnt[k] == 0 && scm[k][7] && scm[k][0]) begin
		stx[k] <= 0; stm[k] <= k == 0 ? bit0 : bit1; scnt[k] <= 4'd9 + (scm[k][3] ? 4'd1 : 4'd0) + (scm[k][5:4] != 0 ? 4'd1 : 4'd0) + (scm[k][2] ? 4'd1 : 4'd0);
	end
	p0_old <= intp0;
	if (intp0 & ~p0_old) pset[P0] = 1;

	if (st == S_POLL && paid && ~qrun && irq_v && ~halted && irq && ief && ~noint) pend <= (pend | pset) & ~(13'd1 << q_src);
	else pend <= pend | pset;

	//------------------------------------------------------------- special function registers
	if (sfr_rd) case (sfr_a)
		8'h00: sfr_q <= 8'hFF;
		8'h08: sfr_q <= {p1_in[7:4], 2'b11, ~intp0, 1'b1};
		8'h10: sfr_q <= p2_in;
		8'h38: sfr_q <= pt_in;
		8'h4C: sfr_q <= {pend[P0], mask[P0], macro[P0], bsw[P0], 1'b0, pr_p};
		8'h4D: sfr_q <= {pend[P1], mask[P1], macro[P1], bsw[P1], 4'd7};
		8'h4E: sfr_q <= {pend[P2], mask[P2], macro[P2], bsw[P2], 4'd7};
		8'h68: sfr_q <= scm[0]; 8'h78: sfr_q <= scm[1];
		8'h69: sfr_q <= scc[0]; 8'h79: sfr_q <= scc[1];
		8'h6A: sfr_q <= brg[0]; 8'h7A: sfr_q <= brg[1];
		8'h6B, 8'h7B: sfr_q <= 8'h80;
		8'h6C: sfr_q <= {pend[SER0], mask[SER0], macro[SER0], bsw[SER0], 1'b0, pr_s0};
		8'h6D: sfr_q <= {pend[SR0], mask[SR0], macro[SR0], bsw[SR0], 4'd7};
		8'h6E: sfr_q <= {pend[ST0], mask[ST0], macro[ST0], bsw[ST0], 4'd7};
		8'h7C: sfr_q <= {pend[SER1], mask[SER1], macro[SER1], bsw[SER1], 1'b0, pr_s1};
		8'h7D: sfr_q <= {pend[SR1], mask[SR1], macro[SR1], bsw[SR1], 4'd7};
		8'h7E: sfr_q <= {pend[ST1], mask[ST1], macro[ST1], bsw[ST1], 4'd7};
		8'h80: sfr_q <= tm0[7:0]; 8'h81: sfr_q <= tm0[15:8]; 8'h82: sfr_q <= md0[7:0]; 8'h83: sfr_q <= md0[15:8];
		8'h88: sfr_q <= tm1[7:0]; 8'h89: sfr_q <= tm1[15:8]; 8'h8A: sfr_q <= md1[7:0]; 8'h8B: sfr_q <= md1[15:8];
		8'h90: sfr_q <= tmc0; 8'h91: sfr_q <= tmc1;
		8'h9C: sfr_q <= {pend[TU0], mask[TU0], macro[TU0], bsw[TU0], 1'b0, pr_tu};
		8'h9D: sfr_q <= {pend[TU1], mask[TU1], macro[TU1], bsw[TU1], 4'd7};
		8'h9E: sfr_q <= {pend[TU2], mask[TU2], macro[TU2], bsw[TU2], 4'd7};
		8'hEA: sfr_q <= {2'd0, f1, 1'b0, f0, 3'd0};
		8'hEB: sfr_q <= {1'b0, ramen, 4'b0011, pck == 2 ? 2'd0 : pck == 4 ? 2'd1 : 2'd2};
		8'hEC: sfr_q <= {pend[TB], mask[TB], 6'd7};
		8'hEF: sfr_q <= irqs;
		8'hFC: sfr_q <= ispr;
		8'hFF: sfr_q <= idb;
		default: sfr_q <= 0;                            // also the receive buffers
	endcase
	if (sfr_wr) case (sfr_a)
		8'h00: p0_out <= sfr_d;
		8'h08: p1_out <= {sfr_d[7:4], 4'd0};
		8'h10: begin p2_out <= sfr_d; p2_wr <= 1; end
		8'h4C: begin {pend[P0], mask[P0], macro[P0], bsw[P0]} <= sfr_d[7:4]; pr_p <= sfr_d[2:0]; end
		8'h4D: {pend[P1], mask[P1], macro[P1], bsw[P1]} <= sfr_d[7:4];
		8'h4E: {pend[P2], mask[P2], macro[P2], bsw[P2]} <= sfr_d[7:4];
		8'h62: stx[0] <= 1; 8'h72: stx[1] <= 1;
		8'h68, 8'h78: begin
			scm[sfr_a[4]] <= sfr_d;
			if (sfr_d[0] & sfr_d[7] & ~scm[sfr_a[4]][7] & ~stx[sfr_a[4]] & scnt[sfr_a[4]] == 0) pend[sfr_a[4] ? ST1 : ST0] <= 1;
			if (sfr_d[0] & ~sfr_d[7] & scm[sfr_a[4]][7]) begin scnt[sfr_a[4]] <= 0; stx[sfr_a[4]] <= 0; end
		end
		8'h69, 8'h79: scc[sfr_a[4]] <= {4'd0, sfr_d[3:0]};
		8'h6A, 8'h7A: brg[sfr_a[4]] <= sfr_d;
		8'h6C: begin {pend[SER0], mask[SER0], macro[SER0], bsw[SER0]} <= {sfr_d[7:6], 1'b0, sfr_d[4]}; pr_s0 <= sfr_d[2:0]; end
		8'h6D: {pend[SR0], mask[SR0], macro[SR0], bsw[SR0]} <= sfr_d[7:4];
		8'h6E: {pend[ST0], mask[ST0], macro[ST0], bsw[ST0]} <= sfr_d[7:4];
		8'h7C: begin {pend[SER1], mask[SER1], macro[SER1], bsw[SER1]} <= {sfr_d[7:6], 1'b0, sfr_d[4]}; pr_s1 <= sfr_d[2:0]; end
		8'h7D: {pend[SR1], mask[SR1], macro[SR1], bsw[SR1]} <= sfr_d[7:4];
		8'h7E: {pend[ST1], mask[ST1], macro[ST1], bsw[ST1]} <= sfr_d[7:4];
		8'h80: tm0[7:0] <= sfr_d; 8'h81: tm0[15:8] <= sfr_d; 8'h82: md0[7:0] <= sfr_d; 8'h83: md0[15:8] <= sfr_d;
		8'h88: tm1[7:0] <= sfr_d; 8'h89: tm1[15:8] <= sfr_d; 8'h8A: md1[7:0] <= sfr_d; 8'h8B: md1[15:8] <= sfr_d;
		8'h90: begin tmc0 <= sfr_d; if (sfr_d[7] & ~sfr_d[0]) begin tm0 <= md0; pre0 <= 0; end if (sfr_d[0] & (sfr_d[7] | sfr_d[5])) odd <= 1; end
		8'h91: begin tmc1 <= {sfr_d[7:6], 6'd0}; if (sfr_d[7]) begin tm1 <= md1; pre1 <= 0; end end
		8'h9C: begin {pend[TU0], mask[TU0], macro[TU0], bsw[TU0]} <= sfr_d[7:4]; pr_tu <= sfr_d[2:0]; end
		8'h9D: {pend[TU1], mask[TU1], macro[TU1], bsw[TU1]} <= sfr_d[7:4];
		8'h9E: {pend[TU2], mask[TU2], macro[TU2], bsw[TU2]} <= sfr_d[7:4];
		8'hA1, 8'hA3: if (sfr_d[3]) odd <= 1;
		8'hEA: begin f0 <= sfr_d[3]; f1 <= sfr_d[5]; end
		8'hEB: begin ramen <= sfr_d[6]; pck <= sfr_d[1:0] == 0 ? 4'd2 : sfr_d[1:0] == 1 ? 4'd4 : 4'd8; pdiv <= 0; end
		8'hFF: idb <= sfr_d;
		default: ;
	endcase

	if (reset) begin
		st <= S_RESET; mst <= M_IDLE; x_req <= 0; debt <= 0; qn <= 0; qrun <= 0; cur <= 0; pck <= 8; pdiv <= 0; idb <= 8'hFF; ramen <= 1;
		pend <= 0; mask <= '1; macro <= 0; bsw <= 0; pr_tu <= 7; pr_p <= 7; pr_s0 <= 7; pr_s1 <= 7; p0_old <= 0;
		tmc0 <= 0; tmc1 <= 0; tm0 <= 0; md0 <= 0; tm1 <= 0; md1 <= 0; pre0 <= 0; pre1 <= 0;
		for (k = 0; k < 2; k = k + 1) begin scm[k] <= 0; scc[k] <= 0; brg[k] <= 0; scnt[k] <= 0; stx[k] <= 0; stm[k] <= 0; end
		p0_out <= 0; p1_out <= 0; p2_out <= 0; we <= 0; sfr_wr <= 0; sfr_rd <= 0; m_req <= 0; m_ok <= 0;
	end
end
endmodule

// 128 words with byte enables, one writer, one reader. The processor never uses a word that is written in the same clock.
module v25_ram
(
	input             clk, run,
	input       [1:0] we,
	input       [6:0] wa, ra,
	input      [15:0] d,
	output reg [15:0] q
);
reg [1:0][7:0] mem[0:127];
always @(posedge clk) if (run) begin
	if (we[0]) mem[wa][0] <= d[7:0];
	if (we[1]) mem[wa][1] <= d[15:8];
	q <= mem[ra];
`ifdef VERILATOR
	if (|we && wa == ra) q <= $urandom;
`endif
end
endmodule
