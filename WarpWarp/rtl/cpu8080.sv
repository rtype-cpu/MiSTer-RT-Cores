//============================================================================
//  8080A processor
//
//  Written from Intel's 8080A data sheet: the same machine cycles, clock
//  states, status words and flags. HOLD and its answer are left out, because
//  the boards of this core don't use them.
//
//  f1 and f2 are clock enables for the two phases of the processor clock.
//  Address and status come with f2 of T1, SYNC lasts until f2 of T2, data is
//  read with f1 of T3, and WR is low from f1 of T3 to the next f1.
//
//  READY is looked at with f2 of T2 and of every wait state, as in the data sheet.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module cpu8080
(
	input             clk,
	input             f1,
	input             f2,
	input             reset,

	output reg [15:0] a,
	output reg  [7:0] dout,       // status word during SYNC
	input       [7:0] din,
	output reg        sync,
	output reg        wr_n,
	input             ready,
	output reg        waiting,    // the WAIT pin

	input             irq,
	output reg        inte
);

// Status words
localparam [7:0] ST_FETCH = 8'hA2, ST_READ = 8'h82, ST_WRITE = 8'h00, ST_POP = 8'h86,
                 ST_PUSH  = 8'h04, ST_IN   = 8'h42, ST_OUT   = 8'h10, ST_INTA = 8'h23,
                 ST_HALT  = 8'h8A, ST_INTA_HALT = 8'h2B;

// Register numbers as in the instructions; 6 is the memory operand
localparam B = 0, C = 1, D = 2, E = 3, H = 4, L = 5, A = 7;
reg  [7:0] r[0:7];
reg [15:0] pc, sp;
reg  [7:0] w, z;                  // address or data on the way
reg        fs, fz, fh, fp, fc;    // sign, zero, half carry, parity, carry

reg  [7:0] ir;                    // instruction
reg  [7:0] data;                  // last byte read
reg  [2:0] m, t;                  // machine cycle and state, from 1

// The machine cycle in progress
reg [15:0] m_addr;
reg  [7:0] m_status, m_data;
reg        m_write;
reg        m_idle;                // DAD works inside the processor, without SYNC
reg        ready_s;

// ---------------------------------------------------------------- decoding

wire [2:0] dst  = ir[5:3];
wire [2:0] src  = ir[2:0];
wire       halt = (ir == 8'h76);

wire [15:0] hl = {r[H], r[L]};
reg  [15:0] rp;
always @(*) case (ir[5:4])
	2'd0: rp = {r[B], r[C]};
	2'd1: rp = {r[D], r[E]};
	2'd2: rp = hl;
	2'd3: rp = sp;
endcase

reg cond;
always @(*) begin
	case (ir[5:4])
		2'd0: cond = fz;
		2'd1: cond = fc;
		2'd2: cond = fp;
		2'd3: cond = fs;
	endcase
	if (!ir[3]) cond = ~cond;
end

// Instructions whose first machine cycle has five states
reg five;
always @(*) casez (ir)
	8'b00???011: five = 1;                                    // INX, DCX
	8'b00???10?: five = (dst != 6);                           // INR, DCR
	8'b01??????: five = (dst != 6) && (src != 6);             // MOV r,r
	8'b11???000, 8'b11???100, 8'b11??1101,                    // Rcc, Ccc, CALL
	8'b11??0101, 8'b11???111, 8'hE9, 8'hF9: five = 1;         // PUSH, RST, PCHL, SPHL
	default:     five = 0;
endcase

wire xthl_end = (ir == 8'hE3) && (m == 5);
wire last = (m == 1) ? (t == (five ? 3'd5 : 3'd4)) : (t == (xthl_end ? 3'd5 : 3'd3));

// ---------------------------------------------------------------- arithmetic
//
// The inputs are stable from T3 on, and the results are used at the end of the
// machine cycle, so there is time for a register in between.

function parity(input [7:0] x);
	parity = ~^x;
endfunction

wire [7:0] op1 = r[A];
wire [7:0] op2 = (ir[6] || src == 6) ? data : r[src];         // immediate, memory or register

reg  [7:0] alu;
reg        alu_c, alu_h;
reg        half;
wire       sub   = (dst[2:1] == 2'b01) || (dst == 7);         // SUB, SBB, CMP
wire [7:0] op2x  = op2 ^ {8{sub}};
wire       cin   = (dst == 1 || dst == 3) ? fc ^ sub : sub;
wire [4:0] lo    = {1'b0, op1[3:0]} + {1'b0, op2x[3:0]} + {4'd0, cin};
wire [4:0] hi    = {1'b0, op1[7:4]} + {1'b0, op2x[7:4]} + {4'd0, lo[4]};
always @(posedge clk) case (dst)
	3'd4:    begin alu <= op1 & op2; alu_c <= 0; alu_h <= op1[3] | op2[3]; end
	3'd5:    begin alu <= op1 ^ op2; alu_c <= 0; alu_h <= 0; end
	3'd6:    begin alu <= op1 | op2; alu_c <= 0; alu_h <= 0; end
	default: begin alu <= {hi[3:0], lo[3:0]}; alu_c <= hi[4] ^ sub; alu_h <= lo[4]; end
endcase

// INR, DCR
wire [7:0] cnt_in = (dst == 6) ? data : r[dst];
reg  [7:0] cnt;
always @(posedge clk) cnt <= ir[0] ? cnt_in - 1'd1 : cnt_in + 1'd1;
wire       cnt_h  = ir[0] ? (cnt[3:0] != 4'hF) : (cnt[3:0] == 4'h0);

// DAA
wire       daa_l  = fh || (r[A][3:0] > 4'd9);
wire       daa_hi = fc || (r[A][7:4] > 4'd9) || (r[A][7:4] == 4'd9 && r[A][3:0] > 4'd9);
reg  [7:0] daa;
always @(posedge clk) daa <= r[A] + {1'b0, {2{daa_hi}}, 2'b00, {2{daa_l}}, 1'b0};

reg [16:0] dad;
always @(posedge clk) dad <= {1'b0, hl} + {1'b0, rp};

// ---------------------------------------------------------------- sequencer

wire [15:0] rp_next = ir[3] ? rp - 1'd1 : rp + 1'd1;
wire  [7:0] psw     = {fs, fz, 1'b0, fh, 1'b0, fp, 1'b1, fc};
wire [15:0] wz      = {w, z};

reg irq_s, irq_s1, irq_s2;       // HLT sees an interrupt two states later
reg done;                         // the instruction ends with this machine cycle
reg [15:0] npc;

task read(input [15:0] addr, input [7:0] status);
	begin m_addr <= addr; m_status <= status; done = 0; end
endtask
task write(input [15:0] addr, input [7:0] value, input [7:0] status);
	begin m_addr <= addr; m_data <= value; m_status <= status; m_write <= 1; done = 0; end
endtask
task immediate;
	begin read(npc, ST_READ); npc = npc + 1'd1; end
endtask
task push(input [7:0] value);
	begin write(sp - 1'd1, value, ST_PUSH); sp <= sp - 1'd1; end
endtask
task pop;
	begin read(sp, ST_POP); sp <= sp + 1'd1; end
endtask
task set_szp(input [7:0] x);
	begin fs <= x[7]; fz <= (x == 0); fp <= parity(x); end
endtask
task set_alu;
	begin
		if (dst != 7) r[A] <= alu;
		set_szp(alu); fc <= alu_c; fh <= alu_h;
	end
endtask
task set_pair(input [1:0] n, input [15:0] x);
	case (n)
		2'd0: begin r[B] <= x[15:8]; r[C] <= x[7:0]; end
		2'd1: begin r[D] <= x[15:8]; r[E] <= x[7:0]; end
		2'd2: begin r[H] <= x[15:8]; r[L] <= x[7:0]; end
		2'd3: sp <= x;
	endcase
endtask

always @(posedge clk) begin
	if (f2) begin
		irq_s  <= irq;
		irq_s1 <= irq_s;
		irq_s2 <= irq_s1;
		ready_s <= ready;
		if (t == 1 && !m_idle) begin
			a    <= m_addr;
			dout <= m_status;
			sync <= 1;
		end
		if (t == 2) begin
			sync <= 0;
			if (m_write) dout <= m_data;
		end
	end

	if (f1 && t == 2 && !ready_s && !m_idle) waiting <= 1;
	else if (f1) begin
		waiting <= 0;
		wr_n <= !(t == 2 && m_write);
		t    <= t + 1'd1;
		if (t == 2 && !m_write && !m_idle) begin
			data <= din;
			if (m == 1) ir <= din;
		end

		if (halt && m == 2) begin
			if (t == 4) t <= 3'd4;                 // waits here for an interrupt
			if (t == 4 && irq_s2 && inte) begin
				m <= 1; t <= 1;
				m_addr   <= pc;
				m_status <= ST_INTA_HALT;
				inte <= 0;
			end
		end
		else if (last) begin
			t       <= 1;
			m       <= m + 1'd1;
			m_write <= 0;
			m_idle  <= 0;
			done     = 1;
			npc      = pc;

			case (m)
			1: casez (ir)
				8'b00??0001: immediate;                                      // LXI
				8'b00??1001: begin m_idle <= 1; done = 0; end                // DAD
				8'b000?0010: write(rp, r[A], ST_WRITE);                      // STAX
				8'b000?1010: read(rp, ST_READ);                              // LDAX
				8'b001??010: immediate;                                      // SHLD, LHLD, STA, LDA
				8'b00???011: set_pair(ir[5:4], rp_next);                     // INX, DCX
				8'b0011010?: read(hl, ST_READ);                              // INR M, DCR M
				8'b00???10?: begin r[dst] <= cnt; set_szp(cnt); fh <= cnt_h; end
				8'b00???110: immediate;                                      // MVI
				8'h07: begin r[A] <= {r[A][6:0], r[A][7]}; fc <= r[A][7]; end   // RLC
				8'h0F: begin r[A] <= {r[A][0], r[A][7:1]}; fc <= r[A][0]; end   // RRC
				8'h17: begin r[A] <= {r[A][6:0], fc};      fc <= r[A][7]; end   // RAL
				8'h1F: begin r[A] <= {fc, r[A][7:1]};      fc <= r[A][0]; end   // RAR
				8'h27: begin                                                 // DAA
					r[A] <= daa; set_szp(daa); fc <= daa_hi;
					fh <= daa_l && (r[A][3:0] > 4'd9);
				end
				8'h2F: r[A] <= ~r[A];                                        // CMA
				8'h37: fc <= 1;                                              // STC
				8'h3F: fc <= ~fc;                                            // CMC

				8'h76: read(m_addr, ST_HALT);                                // HLT
				8'b01???110: read(hl, ST_READ);                              // MOV r,M
				8'b01110???: write(hl, r[src], ST_WRITE);                    // MOV M,r
				8'b01??????: r[dst] <= r[src];                               // MOV r,r
				8'b10???110: read(hl, ST_READ);
				8'b10??????: set_alu;

				8'b11???000: if (cond) pop;                                  // Rcc
				8'b11??0001, 8'b110?1001, 8'hE3: pop;                        // POP, RET, XTHL
				8'hE9: npc = hl;                                             // PCHL
				8'hF9: sp <= hl;                                             // SPHL
				8'hEB: begin                                                 // XCHG
					r[H] <= r[D]; r[L] <= r[E];
					r[D] <= r[H]; r[E] <= r[L];
				end
				8'hF3: inte <= 0;                                            // DI
				8'hFB: inte <= 1;                                            // EI
				8'b11??0101: push(ir[5:4] == 3 ? r[A] : rp[15:8]);           // PUSH
				8'b11???111: push(npc[15:8]);                                // RST
				8'b11??????: immediate;                                      // JMP, CALL, IN, OUT, ADI...
				default: ;                                                   // NOP
			endcase

			2: casez (ir)
				8'b00??0001: begin z <= data; immediate; end
				8'b00??1001: begin m_idle <= 1; done = 0; end
				8'b000?1010: r[A] <= data;
				8'b001??010: begin z <= data; immediate; end
				8'b0011010?: begin write(hl, cnt, ST_WRITE); set_szp(cnt); fh <= cnt_h; end
				8'b00110110: write(hl, data, ST_WRITE);
				8'b00???110: r[dst] <= data;
				8'b01???110: r[dst] <= data;
				8'b10???110, 8'b11???110: set_alu;
				8'b11???000, 8'b11??0001, 8'b110?1001, 8'hE3: begin z <= data; pop; end
				8'b11??0101: push(ir[5:4] == 3 ? psw : rp[7:0]);
				8'b11???111: push(npc[7:0]);
				8'hD3: write({data, data}, r[A], ST_OUT);
				8'hDB: read({data, data}, ST_IN);
				8'b11???01?, 8'b11???10?: begin z <= data; immediate; end
				default: ;                                                   // STAX, MOV M,r
			endcase

			3: casez (ir)
				8'b00??0001: set_pair(ir[5:4], {data, z});
				8'b00??1001: begin set_pair(2'd2, dad[15:0]); fc <= dad[16]; end
				8'h22: begin w <= data; write({data, z}, r[L], ST_WRITE); end
				8'h2A: begin w <= data; read({data, z}, ST_READ); end
				8'h32: write({data, z}, r[A], ST_WRITE);
				8'h3A: read({data, z}, ST_READ);
				8'b11??0001: if (ir[5:4] == 3) begin                         // POP
					r[A] <= data;
					{fs, fz} <= z[7:6]; fh <= z[4]; fp <= z[2]; fc <= z[0];
				end
				else set_pair(ir[5:4], {data, z});
				8'b11???000, 8'b110?1001: npc = {data, z};
				8'hE3: begin                                                 // SP is two up
					w <= data;
					write(sp - 1'd1, r[H], ST_PUSH);
					sp <= sp - 1'd1;
				end
				8'hDB: r[A] <= data;
				8'b1100?011, 8'b11???010: if (ir[0] || cond) npc = {data, z};
				8'b11???100, 8'b11??1101: begin
					w <= data;
					if (ir[0] || cond) push(npc[15:8]);
				end
				8'b11???111: npc = {10'd0, dst, 3'd0};
				default: ;                                                   // PUSH, OUT, MVI M, INR M
			endcase

			4: casez (ir)
				8'h22: write(wz + 1'd1, r[H], ST_WRITE);
				8'h2A: begin r[L] <= data; read(wz + 1'd1, ST_READ); end
				8'h3A: r[A] <= data;
				8'hE3: push(r[L]);
				8'b11??????: push(npc[7:0]);                                 // CALL
				default: ;                                                   // STA
			endcase

			default: casez (ir)
				8'h2A: r[H] <= data;
				8'hE3: begin r[H] <= w; r[L] <= z; end
				8'b11??????: npc = wz;
				default: ;                                                   // SHLD
			endcase
			endcase

			// An interrupt waits for one more instruction after EI
			if (done) begin
				m      <= 1;
				m_addr <= npc;
				if (irq_s && inte && ir != 8'hFB && ir != 8'hF3) begin
					m_status <= ST_INTA;
					inte     <= 0;
				end
				else begin
					m_status <= ST_FETCH;
					npc = npc + 1'd1;
				end
			end
			pc <= npc;
		end
	end

	if (reset) begin
		m        <= 1;
		t        <= 3'd7;          // the first fetch starts with the second f1
		pc       <= 16'd1;
		m_addr   <= 16'd0;
		m_status <= ST_FETCH;
		m_write  <= 0;
		m_idle   <= 0;
		ir       <= 8'h00;
		inte     <= 0;
		irq_s    <= 0;
		irq_s1   <= 0;
		irq_s2   <= 0;
		sync     <= 0;
		wr_n     <= 1;
		waiting  <= 0;
	end
end

endmodule
