//============================================================================
//  Signetics 2650A
//
//  Every bus cycle of the original is one bus cycle here: 3 clocks (ce), one
//  access at most. Reads are taken and writes are given on the last clock of
//  the cycle (rd, wr). Instruction lengths are those of the Signetics manual.
//  Behaviour checked against MAME's s2650.cpp.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module s2650 #(parameter RETC_LONG = 0)    // MAME counts 5 cycles for a return that is taken, the manual 3
(
	input             clk,
	input             reset,
	input             ce,          // CPU clock

	output reg [14:0] addr,
	output reg  [7:0] dout,
	input       [7:0] din,         // must be valid on the last clock of a cycle
	output            rd,          // one clk long
	output            wr,
	output            reading,     // this cycle is a read, from its first clock on
	output reg        mem,         // memory, else I/O
	output reg        ext,         // I/O with a port number in addr[7:0]
	output reg        dc,          // I/O without one: 1 data, 0 control
	output            opcode,      // this is the first byte of an instruction

	input             int_req,
	output            inta,        // din is the interrupt vector
	input             sense,
	output            flag
);

localparam [3:0] S_OP = 0, S_A1 = 1, S_A2 = 2, S_I1 = 3, S_I2 = 4, S_D = 5, S_X = 6, S_X2 = 7, S_V = 8, S_HALT = 9, S_X3 = 10;
reg  [3:0] state;

reg  [1:0] page;
reg [12:0] iar;
reg [14:0] ea;
reg  [7:0] ir, hr;
reg  [7:0] r[0:6];
reg [14:0] ras[0:7];
reg  [2:0] sp;
reg        ii, fo;
reg  [7:0] psl;                    // CC1 CC0 IDC RS WC OVF COM C
reg        taken;
reg        r0_dest;                // indexed: the other operand is register 0

assign flag   = fo;
assign inta   = (state == S_V);
assign opcode = (state == S_OP);

reg  [1:0] t;
wire       last = ce && t == 2'd2;
wire       bus  = (state <= S_D) || (state == S_V);
assign rd = last & bus & ~write_op;
assign wr = last & bus &  write_op;
assign reading = bus & ~write_op;

// ---------------------------------------------------------------- decoding

wire [1:0] rn    = ir[1:0];
wire       alu   = ~ir[4];
wire [2:0] fn    = ir[7:5];                    // LOD EOR AND IOR ADD SUB STR COM
wire       is_abs = (ir[3:2] == 2'b11);
wire       is_rel = (ir[3:2] == 2'b10);
wire       branch = ir[4] & ir[3];
wire       zrel   = (ir == 8'h9B) || (ir == 8'hBB);
wire       bxa    = (ir == 8'h9F) || (ir == 8'hBF);
wire       call   = branch & ir[5] & ~(ir[7] & ir[6]);   // BST BSN BSF ZBSR BSXA
wire       store  = alu && fn == 3'd6;
wire       io_op  = ir[4] && ir[5] && ir[3:2] == 2'b00 || ir[4] && ir[6] && ~ir[5] && ir[3:2] == 2'b01;
wire       io_wr  = ir[7];
wire       write_op = (state == S_D) && (alu ? store : io_wr);

function [2:0] bank(input [1:0] n);
	bank = (n == 0) ? 3'd0 : {1'b0, n} + (psl[4] ? 3'd3 : 3'd0);
endfunction

wire [2:0] rs  = bank(rn);
wire [7:0] rv  = r[rs];
wire [2:0] rd_n = r0_dest ? 3'd0 : rs;
wire [7:0] rinc = rv + 8'd1;
wire [7:0] rdec = rv - 8'd1;

reg cond;
always @(*) case (ir[7:5])
	3'd0, 3'd1: cond = (psl[7:6] == rn) || (rn == 2'd3);      // BCT BST RETC RETE
	3'd2, 3'd3: cond = (rv != 0);                             // BRN BSN
	3'd4, 3'd5: cond = (psl[7:6] != rn) || (rn == 2'd3);      // BCF BSF ZBRR ZBSR BXA BSXA
	3'd6:       cond = (rinc != 0);
	3'd7:       cond = (rdec != 0);
endcase

// ---------------------------------------------------------------- arithmetic

function [1:0] cc(input [7:0] v);
	cc = {v[7], ~v[7] & (v != 0)};
endfunction

reg  [7:0] a, b, q;
reg  [7:0] fl;
reg  [8:0] sum;
reg  [8:0] diff;
always @(*) begin
	// Z form: register 0 is the destination, except in STRZ
	a = (ir[3:2] == 2'b00) ? r[0] : r[rd_n];
	b = (ir[3:2] == 2'b00) ? rv : din;
	q = a; fl = psl; sum = 0; diff = 0;
	case (fn)
		3'd0: q = b;
		3'd1: q = a ^ b;
		3'd2: q = a & b;
		3'd3: q = a | b;
		3'd4: begin
			sum = a + b + {8'd0, psl[3] & psl[0]};
			q = sum[7:0];
			fl[0] = sum[8];
			fl[5] = q[4] ^ a[4] ^ b[4];
			fl[2] = (a[7] ^ q[7]) & (b[7] ^ q[7]);
		end
		3'd5: begin
			sum = {1'b0, a} - {1'b0, b} - {8'd0, psl[3] & ~psl[0]};
			q = sum[7:0];
			fl[0] = ~sum[8];
			fl[5] = ~(q[4] ^ a[4] ^ b[4]);
			fl[2] = (a[7] ^ b[7]) & (a[7] ^ q[7]);
		end
		3'd6: q = r[0];                            // STRZ
		3'd7: diff = psl[1] ? {1'b0, a} - {1'b0, b} : {a[7], a} - {b[7], b};
	endcase
	fl[7:6] = (fn == 3'd7) ? {diff[8], ~diff[8] & (diff != 0)} : cc(q);
end

task alu_write;
	begin
		psl <= fl;
		if (fn != 3'd7) r[(ir[3:2] == 2'b00) ? (store ? rs : 3'd0) : rd_n] <= q;
	end
endtask

wire [7:0] rol = {rv[6:0], psl[3] ? psl[0] : rv[7]};
wire [7:0] ror = {psl[3] ? psl[0] : rv[0], rv[7:1]};
wire [7:0] rot = ir[7] ? rol : ror;
wire [7:0] dar_hi = psl[0] ? rv : rv + 8'hA0;
wire [7:0] psu = {sense, fo, ii, 2'b00, sp};

// ---------------------------------------------------------------- addresses

function [14:0] inc(input [14:0] x);
	inc = {x[14:13], x[12:0] + 13'd1};
endfunction

wire [12:0] iar1  = iar + 13'd1;
wire [12:0] disp  = {{6{din[6]}}, din[6:0]};
wire [14:0] rel   = {zrel | inta ? 2'd0 : page, (zrel | inta ? 13'd0 : iar1) + disp};
wire [14:0] abs_a = branch ? {hr[6:0], din} : {page, hr[4:0], din};
wire [14:0] ind_a = {hr[6:0], din};

// index register, only for instructions that are not branches
wire [7:0]  xr    = (hrx[6:5] == 2'b01) ? rinc : (hrx[6:5] == 2'b10) ? rdec : rv;
reg  [7:0]  hrx;                               // second byte of an absolute instruction
wire [14:0] base  = (state == S_I2) ? ind_a : abs_a;
wire [14:0] indexed = (hrx[6:5] == 2'b00) ? base : {base[14:13], base[12:0] + {5'd0, xr}};

task go(input [14:0] target);                  // branch or call
	begin
		{page, iar} <= target;
		if (call) begin sp <= sp + 3'd1; ras[sp + 3'd1] <= {page, (state == S_A1 || state == S_A2) ? iar1 : iar}; end
	end
endtask

task finish;
	state <= (int_req & ~ii) ? S_V : S_OP;
endtask

task data_cycle(input [14:0] where);
	begin
		ea <= where;
		state <= S_D;
	end
endtask

task index_regs;
	begin
		r0_dest <= (hrx[6:5] != 2'b00);
		if (hrx[6:5] == 2'b01) r[rs] <= rinc;
		if (hrx[6:5] == 2'b10) r[rs] <= rdec;
	end
endtask

// ---------------------------------------------------------------- bus

always @(*) begin
	mem = 1; ext = 0; dc = 0;
	addr = {page, iar};
	dout = r[rd_n];
	case (state)
		S_I1, S_I2: addr = ea;
		S_D: begin
			addr = ea;
			if (~alu) begin
				mem = 0;
				ext = (ir[3:2] == 2'b01);
				dc  = ir[6];
				addr = {7'd0, hr};
			end
		end
		default: ;
	endcase
end

// ---------------------------------------------------------------- sequence

integer i;
always @(posedge clk) begin
	if (ce) t <= last ? 2'd0 : t + 2'd1;

	if (last) case (state)
		S_OP: begin
			ir <= din;
			iar <= iar1;
			r0_dest <= 0;
			taken <= 0;
			hrx <= 0;
			casez (din)
				8'b0100_0000: state <= S_HALT;
				8'b???0_00??: state <= S_X;                     // register to register
				8'b???0_????: state <= S_A1;
				8'b???1_1???: state <= S_A1;                    // branches
				8'b00?1_01??: state <= S_X2;                    // returns
				8'b?011_00??, 8'b?111_00??: state <= S_D;       // REDC REDD WRTC WRTD
				8'b1001_01??: state <= S_X2;                    // DAR
				8'b?101_01??, 8'b?111_01??, 8'b1011_01??: state <= S_A1;   // REDE WRTE, PSW, TMI
				default: state <= S_X;
			endcase
		end

		S_A1: begin
			hr <= din;
			iar <= iar1;
			if (alu) begin
				if (is_abs) begin hrx <= din; state <= S_A2; end
				else if (is_rel) begin
					if (din[7]) begin ea <= rel; state <= S_I1; end
					else data_cycle(rel);
				end
				else begin alu_write; finish; end                // immediate
			end
			else if (branch) begin
				taken <= cond;
				if (ir[7:5] == 3'd6) r[rs] <= rinc;
				if (ir[7:5] == 3'd7) r[rs] <= rdec;
				if (is_abs) state <= S_A2;
				else if (!cond) state <= S_X;
				else begin
					ea <= rel;
					state <= din[7] ? S_I1 : S_X;
				end
			end
			else state <= io_op ? S_D : S_X;
		end

		S_A2: begin
			iar <= iar1;
			if (branch) begin
				if (!taken) finish;
				else if (hr[7]) begin ea <= abs_a; state <= S_I1; end
				else begin go(bxa ? abs_a + {7'd0, r[bank(2'd3)]} : abs_a); finish; end
			end
			else if (hr[7]) begin ea <= abs_a; state <= S_I1; end
			else begin index_regs; data_cycle(indexed); end
		end

		S_I1: begin
			hr <= din;
			ea <= inc(ea);
			state <= S_I2;
		end

		S_I2: begin
			if (branch) begin
				if (is_abs) begin go(bxa ? ind_a + {7'd0, r[bank(2'd3)]} : ind_a); finish; end
				else begin ea <= ind_a; state <= S_X; end
			end
			else begin index_regs; data_cycle(indexed); end
		end

		S_D: begin
			if (alu) begin if (!store) alu_write; end
			else if (!io_wr) begin r[rs] <= din; psl[7:6] <= cc(din); end
			finish;
		end

		S_X3: state <= S_X2;
		S_X2: begin
			state <= S_X;
			if (RETC_LONG != 0 && ir[7:2] == 6'b000101 && cond && !taken) begin taken <= 1; state <= S_X3; end
		end

		S_X: begin
			finish;
			if (alu) begin if (ir != 8'hC0) alu_write; end
			else if (branch) begin if (taken) go(ea); end
			else casez (ir)
				8'h12: begin r[0] <= psu; psl[7:6] <= cc(psu); end                 // SPSU
				8'h13: begin r[0] <= psl; psl[7:6] <= cc(psl); end                 // SPSL
				8'b0001_01??: if (cond) begin {page, iar} <= ras[sp]; sp <= sp - 3'd1; end
				8'b0011_01??: if (cond) begin
					{page, iar} <= ras[sp]; sp <= sp - 3'd1; ii <= 0;
					state <= int_req ? S_V : S_OP;
				end
				8'b?101_00??: begin                                                // RRR RRL
					r[rs] <= rot;
					psl[7:6] <= cc(rot);
					psl[2] <= rot[7] ^ rv[7];
					if (psl[3]) begin psl[0] <= ir[7] ? rv[7] : rv[0]; psl[5] <= rot[5]; end
				end
				8'h74: begin                                                       // CPSU
					if (hr[6]) fo <= 0;
					sp <= sp & ~hr[2:0];
					if (hr[5]) begin ii <= 0; state <= int_req ? S_V : S_OP; end
				end
				8'h75: psl <= psl & ~hr;
				8'h76: begin
					if (hr[6]) fo <= 1;
					sp <= sp | hr[2:0];
					if (hr[5]) begin ii <= 1; state <= S_OP; end
				end
				8'h77: psl <= psl | hr;
				8'h92: begin
					fo <= r[0][6]; ii <= r[0][5]; sp <= r[0][2:0];
					state <= (int_req & ~r[0][5]) ? S_V : S_OP;
				end
				8'h93: psl <= r[0];
				8'b1001_01??: r[rs] <= {dar_hi[7:4], psl[5] ? dar_hi[3:0] : dar_hi[3:0] + 4'd10};
				8'hB4: psl[7:6] <= {(psu & hr) != hr, 1'b0};
				8'hB5: psl[7:6] <= {(psl & hr) != hr, 1'b0};
				8'b1111_01??: psl[7:6] <= {(rv & hr) != hr, 1'b0};
				default: ;
			endcase
		end

		// Interrupt: the vector is the second byte of a ZBSR
		S_V: begin
			ir <= 8'hBB;
			hr <= din;
			ii <= 1;
			ea <= rel;
			taken <= 1;
			state <= din[7] ? S_I1 : S_X2;
		end

		S_HALT: if (int_req & ~ii) state <= S_V;

		default: state <= S_OP;
	endcase

	if (reset) begin
		state <= S_OP;
		t <= 0;
		{page, iar} <= 0;
		sp <= 0; ii <= 0; fo <= 0;
		psl <= 8'h0A;
		ir <= 0;
		taken <= 0;
		r0_dest <= 0;
		hrx <= 0;
		for (i = 0; i < 7; i = i + 1) r[i] <= 0;
	end
end

endmodule
