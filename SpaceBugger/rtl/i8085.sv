//============================================================================
//  8085A processor, exact to the clock (T state).
//
//  Written from Intel's MCS-80/85 data: machine cycles of 3 clocks, opcode
//  fetch of 4 or 6. One bus access per machine cycle, done in its third
//  clock. RST 7.5 is the only interrupt input; no HOLD, READY or serial
//  lines. The ten undocumented opcodes do nothing.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module i8085
(
	input             clk,
	input             ce,         // one clk per T state
	input             reset,
	input             rst75,      // rising edge asks for an interrupt

	output reg [15:0] a,
	output reg  [7:0] dout,
	input       [7:0] din,
	output            rd,         // one clk: din is taken
	output            wr,         // one clk: dout is valid
	output            io,         // the access is IN or OUT
	output            m1          // opcode fetch
);

reg  [7:0] r[8];                  // B C D E H L - A
reg [15:0] pc, sp;
reg        fs, fz, fk, fh, fp, fv, fc;
reg  [7:0] ir, z, w;              // opcode, low and high operand byte
reg  [2:0] m, t;                  // machine cycle 0-5, clock 1-6
reg        halted;

// interrupts
reg        ie, i75, m75, m65, m55, old75;
reg        intr;                  // the machine cycles of an interrupt are running

wire  [7:0] flags = {fs, fz, fk, fh, 1'b0, fp, fv, fc};
wire [15:0] bc = {r[0], r[1]}, de = {r[2], r[3]}, hl = {r[4], r[5]};
wire [15:0] wz = {w, z};

//////////////////////////// decode

wire [2:0] rd3 = ir[5:3], rs3 = ir[2:0];
wire       g0 = ir[7:6] == 0, g1 = ir[7:6] == 1, g2 = ir[7:6] == 2, g3 = ir[7:6] == 3;

wire i_hlt   = ir == 8'h76;
wire i_lxi   = g0 & ir[3:0] == 4'h1;
wire i_dad   = g0 & ir[3:0] == 4'h9;
wire i_inx   = g0 & ir[2:0] == 3'd3;              // INX and DCX
wire i_stax  = g0 & ~ir[5] & ir[3:0] == 4'h2;
wire i_ldax  = g0 & ~ir[5] & ir[3:0] == 4'hA;
wire i_shld  = ir == 8'h22;
wire i_lhld  = ir == 8'h2A;
wire i_sta   = ir == 8'h32;
wire i_lda   = ir == 8'h3A;
wire i_inr   = g0 & ir[2:1] == 2'b10;             // INR and DCR
wire i_inrm  = i_inr & rd3 == 6;
wire i_mvi   = g0 & rs3 == 6;
wire i_mvim  = i_mvi & rd3 == 6;
wire i_rdm   = g1 & rs3 == 6 & ~i_hlt;            // MOV r,M
wire i_wrm   = g1 & rd3 == 6 & ~i_hlt;            // MOV M,r
wire i_alum  = g2 & rs3 == 6;
wire i_alui  = g3 & rs3 == 6;
wire i_rcc   = g3 & rs3 == 0;
wire i_ret   = ir == 8'hC9;
wire i_jcc   = g3 & rs3 == 2;
wire i_jmp   = ir == 8'hC3;
wire i_ccc   = g3 & rs3 == 4;
wire i_call  = ir == 8'hCD;
wire i_rst   = g3 & rs3 == 7;
wire i_push  = g3 & ir[3:0] == 4'h5;
wire i_pop   = g3 & ir[3:0] == 4'h1;
wire i_io    = ir == 8'hD3 | ir == 8'hDB;
wire i_sim   = ir == 8'h30;
wire i_rim   = ir == 8'h20;
wire i_xthl  = ir == 8'hE3;
wire i_pchl  = ir == 8'hE9;
wire i_sphl  = ir == 8'hF9;

reg cond;
always @(*) begin
	case(rd3[2:1])
		0: cond = fz;
		1: cond = fc;
		2: cond = fp;
		3: cond = fs;
	endcase
	if(~rd3[0]) cond = ~cond;
end

wire f6 = i_inx | i_rcc | i_push | i_rst | i_ccc | i_call | i_pchl | i_sphl;

// last machine cycle of the instruction
reg [2:0] last;
always @(*) begin
	last = 0;
	if(i_mvi | i_alui | i_rdm | i_wrm | i_alum | i_stax | i_ldax) last = 1;
	if(i_lxi | i_dad | i_mvim | i_inrm | i_jmp | i_push | i_pop | i_rst | i_io | i_ret) last = 2;
	if(i_jcc) last = cond ? 3'd2 : 3'd1;
	if(i_rcc) last = cond ? 3'd2 : 3'd0;
	if(i_sta | i_lda) last = 3;
	if(i_shld | i_lhld | i_xthl | i_call) last = 4;
	if(i_ccc) last = cond ? 3'd4 : 3'd1;
end

`ifdef SIM_FAST
localparam INT_T = 3'd5;           // the reference simulator counts 11 clocks for an interrupt
`else
localparam INT_T = 3'd6;           // Intel: 12
`endif
wire [2:0] tlast = m != 0 ? 3'd3 : intr ? INT_T : i_hlt ? 3'd5 : f6 ? 3'd6 : 3'd4;

// Looked at in the last clock of an instruction. The one after EI always runs.
wire edge75 = rst75 & ~old75;
wire take   = ie & (i75 | edge75) & ~m75 & ir != 8'hFB & ir != 8'hF3 & ~i_sim;

//////////////////////////// bus: address, direction and write data of each machine cycle

reg bus_wr, bus_idle, bus_imm;
wire is_call = i_call | i_ccc;
always @(*) begin
	a        = pc;
	dout     = r[7];
	bus_wr   = 0;
	bus_idle = intr & m == 0;
	bus_imm  = 0;                  // operand byte from the program
	if(m != 0) begin
		if(i_lxi | i_jmp | i_jcc | i_alui)          bus_imm = 1;
		if((i_mvi | i_sta | i_lda | i_io) & m == 1) bus_imm = 1;
		if((i_sta | i_lda) & m == 2)                bus_imm = 1;
		if((i_shld | i_lhld | is_call) & m <= 2)    bus_imm = 1;
		if(i_dad)                      bus_idle = 1;
		if(i_rdm | i_alum | i_inrm)    a = hl;
		if(i_inrm & m == 2)            begin bus_wr = 1; dout = z; end
		if(i_wrm)                      begin a = hl; bus_wr = 1; dout = r[rs3]; end
		if(i_mvim & m == 2)            begin a = hl; bus_wr = 1; dout = z; end
		if(i_stax | i_ldax)            begin a = ir[4] ? de : bc; bus_wr = i_stax; end
		if((i_sta | i_lda) & m == 3)   begin a = wz; bus_wr = i_sta; end
		if((i_shld | i_lhld) & m >= 3) begin a = m == 3 ? wz : wz + 1'd1; bus_wr = i_shld; dout = m == 3 ? r[5] : r[4]; end
		if(i_io & m == 2)              begin a = {z, z}; bus_wr = ~ir[3]; end
		if(i_pop | i_ret | i_rcc)      a = sp;
		if(i_push | i_rst | (is_call & m >= 3)) begin
			a      = sp - 1'd1;
			bus_wr = 1;
			if(i_push) case(ir[5:4])
				0: dout = m == 1 ? r[0] : r[1];
				1: dout = m == 1 ? r[2] : r[3];
				2: dout = m == 1 ? r[4] : r[5];
				3: dout = m == 1 ? r[7] : flags;
			endcase
			else dout = (m == 1 || m == 3) ? pc[15:8] : pc[7:0];
		end
		if(i_xthl) begin               // read low, read high, write high, write low
			a      = (m == 1 || m == 4) ? sp : sp + 1'd1;
			bus_wr = m >= 3;
			dout   = m == 3 ? r[4] : r[5];
		end
	end
end

wire act = ce & t == 3 & ~halted & ~reset;
assign rd = act & ~bus_wr & ~bus_idle;
assign wr = act & bus_wr;
assign io = i_io & m == 2;
assign m1 = m == 0;

//////////////////////////// arithmetic

wire [7:0] opb = g2 & ~i_alum ? r[rs3] : din;     // register form runs in the fetch cycle
wire [7:0] acc = r[7];
reg  [8:0] q;
reg  [4:0] qh;
reg        qhf, qv;
always @(*) begin
	q = 0; qh = 0; qhf = 0; qv = 0;
	case(rd3)
		0, 1: begin
			q   = acc + opb + (rd3[0] & fc);
			qh  = acc[3:0] + opb[3:0] + (rd3[0] & fc);
			qhf = qh[4];
			qv  = (acc[7] == opb[7]) & (q[7] != acc[7]);
		end
		2, 3, 7: begin
			q   = acc - opb - (rd3 == 3 & fc);
			qh  = acc[3:0] - opb[3:0] - (rd3 == 3 & fc);
			qhf = ~qh[4];
			qv  = (acc[7] != opb[7]) & (q[7] != acc[7]);
		end
		4: begin q = acc & opb; qhf = 1; end
		5: q = acc ^ opb;
		6: q = acc | opb;
	endcase
end

wire [7:0] inc_s = i_inrm ? din : r[rd3];
wire [7:0] inc_q = ir[0] ? inc_s - 1'd1 : inc_s + 1'd1;

reg [15:0] rp;
always @(*) case(ir[5:4])
	0: rp = bc;
	1: rp = de;
	2: rp = hl;
	3: rp = sp;
endcase
wire [15:0] rpq = ir[3] ? rp - 1'd1 : rp + 1'd1;
wire [16:0] dad = hl + rp;

wire       daa_l = fh | acc[3:0] > 9;
wire       daa_h = fc | acc > 8'h99;
wire [7:0] daa   = acc + {1'b0, daa_h, daa_h, 2'b00, daa_l, daa_l, 1'b0};

//////////////////////////// sequence

always @(posedge clk) begin
	old75 <= rst75;
	if(edge75) i75 <= 1;

	if(reset) begin
		pc <= 0;
		m  <= 0;
		t  <= 1;
		ir <= 0;
		halted <= 0;
		intr   <= 0;
		ie     <= 0;
		i75    <= 0;
		{m75, m65, m55} <= '1;
	end
	else if(ce & halted) begin
		if(take) begin
			halted <= 0;
			intr   <= 1;
			i75    <= 0;
			ie     <= 0;
		end
	end
	else if(ce) begin
		t <= t + 1'd1;
		if(t >= 4 || (m != 0 && t == 3)) if(t == tlast) begin
			t <= 1;
			m <= m == last ? 3'd0 : m + 1'd1;
			if(i_hlt) halted <= 1;
			if(m == last) begin
				intr <= 0;
				if(take & ~i_hlt & ~intr) begin
					intr <= 1;
					i75  <= 0;
					ie   <= 0;
				end
			end
		end

		if(t == 3) begin
			if(m == 0) begin
				ir <= intr ? 8'hFF : din;          // an interrupt runs like RST, without a fetch
				if(~intr) pc <= pc + 1'd1;
			end
			else if(bus_imm) begin
				pc <= pc + 1'd1;
				if(m == 1) z <= din; else w <= din;
			end
		end

		// one byte instructions
		if(m == 0 && t == 4) begin
			if(g1 & ~i_hlt & rs3 != 6 & rd3 != 6) r[rd3] <= r[rs3];
			if(g2 & rs3 != 6) begin
				if(rd3 != 7) r[7] <= q[7:0];
				fs <= q[7]; fz <= q[7:0] == 0; fp <= ~^q[7:0]; fc <= q[8]; fh <= qhf; fv <= qv; fk <= qv ^ q[7];
			end
			if(i_inr & ~i_inrm) begin
				r[rd3] <= inc_q;
				fs <= inc_q[7]; fz <= inc_q == 0; fp <= ~^inc_q;
				fh <= ir[0] ? inc_s[3:0] != 0 : inc_s[3:0] == 15;
				fv <= inc_q == (ir[0] ? 8'h7F : 8'h80); fk <= inc_q[7] ^ (inc_q == (ir[0] ? 8'h7F : 8'h80));
			end
			case(ir)
				8'h07: begin r[7] <= {acc[6:0], acc[7]}; fc <= acc[7]; end
				8'h0F: begin r[7] <= {acc[0], acc[7:1]}; fc <= acc[0]; end
				8'h17: begin r[7] <= {acc[6:0], fc};     fc <= acc[7]; end
				8'h1F: begin r[7] <= {fc, acc[7:1]};     fc <= acc[0]; end
				8'h27: begin
					r[7] <= daa;
					fs <= daa[7]; fz <= daa == 0; fp <= ~^daa; fc <= daa_h; fh <= acc[4] ^ daa[4];
				end
				8'h20: r[7] <= {1'b0, i75, 2'b00, ie, m75, m65, m55};
				8'h30: begin
					if(acc[3]) {m75, m65, m55} <= acc[2:0];
					if(acc[4]) i75 <= 0;
				end
				8'hF3: ie <= 0;
				8'hFB: ie <= 1;
				8'h2F: r[7] <= ~acc;
				8'h37: fc <= 1;
				8'h3F: fc <= ~fc;
				8'hEB: begin {r[2], r[3]} <= hl; {r[4], r[5]} <= de; end
				default: ;
			endcase
		end

		if(m == 0 && t == 6) begin
			if(i_inx) begin
				case(ir[5:4])
					0: {r[0], r[1]} <= rpq;
					1: {r[2], r[3]} <= rpq;
					2: {r[4], r[5]} <= rpq;
					3: sp <= rpq;
				endcase
				fk <= rpq == {16{ir[3]}};
			end
			if(i_pchl) pc <= hl;
			if(i_sphl) sp <= hl;
		end

		// machine cycles after the fetch
		if(m != 0 && t == 3) begin
			if(i_mvi & ~i_mvim) r[rd3] <= din;
			if(i_rdm)           r[rd3] <= din;
			if(i_ldax | (i_lda & m == 3) | (i_io & ir[3] & m == 2)) r[7] <= din;
			if(i_alum | i_alui) begin
				if(rd3 != 7) r[7] <= q[7:0];
				fs <= q[7]; fz <= q[7:0] == 0; fp <= ~^q[7:0]; fc <= q[8]; fh <= qhf; fv <= qv; fk <= qv ^ q[7];
			end
			if(i_inrm & m == 1) begin
				z <= inc_q;
				fs <= inc_q[7]; fz <= inc_q == 0; fp <= ~^inc_q;
				fh <= ir[0] ? inc_s[3:0] != 0 : inc_s[3:0] == 15;
				fv <= inc_q == (ir[0] ? 8'h7F : 8'h80); fk <= inc_q[7] ^ (inc_q == (ir[0] ? 8'h7F : 8'h80));
			end
			if(i_lxi & m == 2) case(ir[5:4])
				0: {r[0], r[1]} <= {din, z};
				1: {r[2], r[3]} <= {din, z};
				2: {r[4], r[5]} <= {din, z};
				3: sp <= {din, z};
			endcase
			if(i_dad & m == 2) begin
				{r[4], r[5]} <= dad[15:0];
				fc <= dad[16];
			end
			if(i_lhld & m == 3) r[5] <= din;
			if(i_lhld & m == 4) r[4] <= din;
			if((i_jmp | i_jcc) & m == 2) pc <= {din, z};
			if((i_jcc | i_ccc) & ~cond)  pc <= pc + 2'd2;      // the second byte is skipped
			if(i_push | i_rst | (is_call & m >= 3)) sp <= sp - 1'd1;
			if(i_rst & m == 2)          pc <= intr ? 16'h003C : {10'd0, rd3, 3'd0};
			if(is_call & m == 4)        pc <= wz;
			if(i_pop | i_ret | i_rcc) begin
				sp <= sp + 1'd1;
				if(m == 1) z <= din;
				else if(i_pop) case(ir[5:4])
					0: {r[0], r[1]} <= {din, z};
					1: {r[2], r[3]} <= {din, z};
					2: {r[4], r[5]} <= {din, z};
					3: begin r[7] <= din; {fs, fz, fk, fh} <= z[7:4]; {fp, fv, fc} <= z[2:0]; end
				endcase
				else pc <= {din, z};
			end
			if(i_xthl) begin
				if(m == 1) z <= din;
				if(m == 2) w <= din;
				if(m == 4) {r[4], r[5]} <= wz;
			end
		end
	end
end

endmodule
