//============================================================================
//  Intel 8085A
//
//  One step per T state (cen). Machine cycles have the lengths of the data
//  sheet: opcode fetch 4 or 6 T states, every other cycle 3. The ten
//  undocumented instructions and the K and V flags are there as well.
//  Not there: INTR/INTA, HOLD and READY, which this board does not use.
//
//  The flags of undocumented bits (K, V) after arithmetic follow MAME, not the
//  real chip: V is set by subtractions, K is cleared. Only INX/DCX set K right.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module i8085
(
	input             clk,
	input             cen,          // one T state
	input             reset_n,

	output reg [15:0] addr,
	output reg  [7:0] dout,
	input       [7:0] din,          // taken at the end of the third T state
	output reg        rd,
	output reg        wr,
	output reg        io,
	output            wr_stb,       // one clock, at the end of a write

	input             trap,
	input             rst75,        // rising edge
	input             rst65,
	input             rst55,
	input             sid,
	output reg        sod,

	output            fetch         // simulation: a new instruction starts
);

localparam SF = 7, ZF = 6, KF = 5, HF = 4, PF = 2, VF = 1, CF = 0;

reg  [7:0] rb, rc, rd_, re, rh, rl, ra, f;
reg [15:0] pc, sp;
reg  [7:0] w, z, op;
reg  [2:0] m, t;
reg        ie, halt, ack;
reg  [2:0] mask;                    // 7.5, 6.5, 5.5
reg        p75, ptrap, old75, oldtrap;
reg        trap_ie, trap_ie_valid;
reg  [6:0] vec;

wire [15:0] bc = {rb, rc}, de = {rd_, re}, hl = {rh, rl}, wz = {w, z};

assign wr_stb = cen & wr & (t == 3'd2);
assign fetch  = cen & (m == 0) & (t == 3'd2) & ~ack & ~halt;

function [7:0] szp(input [7:0] v);
	szp = {v[7], v == 8'd0, 3'b000, ~^v, 2'b00};
endfunction

// {flags, result}
function [15:0] alu(input [2:0] k, input [7:0] a, input [7:0] b, input c);
	reg [8:0] q; reg [7:0] fl;
	begin
		q = 9'd0; fl = 8'd0;
		case (k)
			3'd0: q = {1'b0, a} + {1'b0, b};
			3'd1: q = {1'b0, a} + {1'b0, b} + {8'd0, c};
			3'd2, 3'd7: q = {1'b0, a} - {1'b0, b};
			3'd3: q = {1'b0, a} - {1'b0, b} - {8'd0, c};
			3'd4: q = {1'b0, a & b};
			3'd5: q = {1'b0, a ^ b};
			3'd6: q = {1'b0, a | b};
		endcase
		fl = szp(q[7:0]);
		case (k)
			3'd0, 3'd1: begin fl[CF] = q[8]; fl[HF] = a[4] ^ b[4] ^ q[4]; end
			3'd2, 3'd3, 3'd7: begin fl[CF] = q[8]; fl[HF] = ~(a[4] ^ b[4] ^ q[4]); fl[VF] = 1'b1; end
			3'd4: fl[HF] = 1'b1;
			default: ;
		endcase
		alu = {fl, q[7:0]};
	end
endfunction

function [15:0] incdec(input dec, input [7:0] v, input c);
	reg [7:0] q, fl;
	begin
		q  = dec ? v - 8'd1 : v + 8'd1;
		fl = szp(q);
		fl[CF] = c;
		fl[HF] = dec ? (v[3:0] != 4'd0) : (v[3:0] == 4'hF);
		fl[VF] = dec;
		incdec = {fl, q};
	end
endfunction

reg [7:0] src;                      // register sss
always @* case (op[2:0])
	3'd0: src = rb; 3'd1: src = rc; 3'd2: src = rd_; 3'd3: src = re;
	3'd4: src = rh; 3'd5: src = rl; 3'd6: src = din; 3'd7: src = ra;
endcase
reg [7:0] dst;                      // register ddd
always @* case (op[5:3])
	3'd0: dst = rb; 3'd1: dst = rc; 3'd2: dst = rd_; 3'd3: dst = re;
	3'd4: dst = rh; 3'd5: dst = rl; 3'd6: dst = din; 3'd7: dst = ra;
endcase
reg [15:0] rp;
always @* case (op[5:4])
	2'd0: rp = bc; 2'd1: rp = de; 2'd2: rp = hl; 2'd3: rp = sp;
endcase
reg cond;
always @* case (op[5:3])
	3'd0: cond = ~f[ZF]; 3'd1: cond = f[ZF]; 3'd2: cond = ~f[CF]; 3'd3: cond = f[CF];
	3'd4: cond = ~f[PF]; 3'd5: cond = f[PF]; 3'd6: cond = ~f[SF]; 3'd7: cond = f[SF];
endcase

wire six = (op[7:6] == 2'd3 && (op[2:0] == 3'd0 || op[2:0] == 3'd4 || op[2:0] == 3'd7 || op[3:0] == 4'h5)) ||
           op == 8'hCD || op == 8'hE9 || op == 8'hF9 || op == 8'hCB || (op[7:6] == 2'd0 && op[2:0] == 3'd3);
wire last = (m != 0) ? (t == 3'd2) : six ? (t == 3'd5) : (op == 8'h76) ? (t == 3'd4) : (t == 3'd3);

reg  [15:0] q;                      // {flags, result}, worked out when an instruction needs it
wire [16:0] dad   = {1'b0, hl} + {1'b0, rp};
wire [15:0] rp_n  = op[3] ? rp - 16'd1 : rp + 16'd1;
wire  [8:0] dsl   = {1'b0, rl} - {1'b0, rc};
wire  [8:0] dsh   = {1'b0, rh} - {1'b0, rb} - {8'd0, dsl[8]};
wire        daa_l = f[HF] | (ra[3:0] > 4'd9);
wire        daa_h = f[CF] | (ra > 8'h99);
wire  [7:0] daa   = ra + {1'b0, {2{daa_h}}, 2'b00, {2{daa_l}}, 1'b0};

// ---------------------------------------------------------------- interrupts

wire [2:0] mask_now = (op == 8'h30 && !ack && ra[3]) ? ra[2:0] : mask;
wire       p75_now  = p75 & ~(op == 8'h30 && !ack && ra[4]);
wire       can      = ie & (op != 8'hFB) & (op != 8'hF3);
wire       take75   = can & p75_now & ~mask_now[2];
wire       take65   = can & rst65 & ~mask_now[1];
wire       take55   = can & rst55 & ~mask_now[0];
wire       take     = ptrap | take75 | take65 | take55;

task put_reg(input [2:0] n, input [7:0] v);
	case (n)
		3'd0: rb <= v; 3'd1: rc <= v; 3'd2: rd_ <= v; 3'd3: re <= v;
		3'd4: rh <= v; 3'd5: rl <= v; 3'd7: ra <= v;
		default: ;
	endcase
endtask
task put_rp(input [1:0] n, input [15:0] v);
	case (n)
		2'd0: {rb, rc} <= v; 2'd1: {rd_, re} <= v; 2'd2: {rh, rl} <= v; 2'd3: sp <= v;
	endcase
endtask
task rdm(input [15:0] a);
	begin addr <= a; rd <= 1; wr <= 0; m <= m + 1'd1; t <= 0; end
endtask
task rdpc;
	begin rdm(pc); pc <= pc + 1'd1; end
endtask
task wrm(input [15:0] a, input [7:0] v);
	begin addr <= a; dout <= v; rd <= 0; wr <= 1; m <= m + 1'd1; t <= 0; end
endtask
task idle;
	begin rd <= 0; wr <= 0; m <= m + 1'd1; t <= 0; end
endtask
task push1(input [7:0] v);
	begin wrm(sp - 16'd1, v); sp <= sp - 16'd1; end
endtask
task pop1;
	begin rdm(sp); sp <= sp + 16'd1; end
endtask
// the instruction is over, p is the next address
task done(input [15:0] p);
	begin
		m <= 0; t <= 0; pc <= p; addr <= p; rd <= 1; wr <= 0; io <= 0; ack <= 0;
		if (take) begin
			ack <= 1; op <= 8'hFF; ie <= 0; rd <= 0; halt <= 0;
			if (ptrap) begin vec <= 7'h24; ptrap <= 0; trap_ie <= ie; trap_ie_valid <= 1; end
			else if (take75) begin vec <= 7'h3C; p75 <= 0; end
			else if (take65) vec <= 7'h34;
			else             vec <= 7'h2C;
		end
	end
endtask

always @(posedge clk) begin
	if (cen) begin
		if (halt) begin
			if (take) done(pc);
		end
		else begin
			t <= t + 1'd1;
			if (m == 0 && t == 3'd2 && !ack) begin op <= din; pc <= pc + 1'd1; end
			if (last) casez (op)
				// ------------------------------------------------ 00-3F
				8'b00??0001: case (m)                                       // LXI
					0, 1: begin if (m == 1) z <= din; rdpc; end
					default: begin put_rp(op[5:4], {din, z}); done(pc); end
				endcase
				8'b00??1001: case (m)                                       // DAD
					0, 1: idle;
					default: begin {rh, rl} <= dad[15:0]; f[CF] <= dad[16]; done(pc); end
				endcase
				8'b00???011: begin                                          // INX, DCX
					put_rp(op[5:4], rp_n); f[KF] <= op[3] ? (&rp_n) : ~(|rp_n); done(pc);
				end
				8'b000?0010: if (m == 0) wrm(rp, ra); else done(pc);        // STAX
				8'b000?1010: if (m == 0) rdm(rp);                           // LDAX
				             else begin ra <= din; done(pc); end
				8'h22: case (m)                                             // SHLD
					0, 1: begin if (m == 1) z <= din; rdpc; end
					2: begin w <= din; wrm({din, z}, rl); end
					3: wrm(wz + 16'd1, rh);
					default: done(pc);
				endcase
				8'h2A: case (m)                                             // LHLD
					0, 1: begin if (m == 1) z <= din; rdpc; end
					2: begin w <= din; rdm({din, z}); end
					3: begin rl <= din; rdm(wz + 16'd1); end
					default: begin rh <= din; done(pc); end
				endcase
				8'h32: case (m)                                             // STA
					0, 1: begin if (m == 1) z <= din; rdpc; end
					2: wrm({din, z}, ra);
					default: done(pc);
				endcase
				8'h3A: case (m)                                             // LDA
					0, 1: begin if (m == 1) z <= din; rdpc; end
					2: rdm({din, z});
					default: begin ra <= din; done(pc); end
				endcase
				8'b0011010?: case (m)                                       // INR M, DCR M
					0: rdm(hl);
					1: begin q = incdec(op[0], dst, f[CF]); f <= q[15:8]; wrm(hl, q[7:0]); end
					default: done(pc);
				endcase
				8'b00???10?: begin q = incdec(op[0], dst, f[CF]); put_reg(op[5:3], q[7:0]); f <= q[15:8]; done(pc); end
				8'h36: case (m)                                             // MVI M
					0: rdpc;
					1: wrm(hl, din);
					default: done(pc);
				endcase
				8'b00???110: if (m == 0) rdpc;                              // MVI
				             else begin put_reg(op[5:3], din); done(pc); end
				8'h07: begin ra <= {ra[6:0], ra[7]}; f[CF] <= ra[7]; done(pc); end
				8'h0F: begin ra <= {ra[0], ra[7:1]}; f[CF] <= ra[0]; done(pc); end
				8'h17: begin ra <= {ra[6:0], f[CF]}; f[CF] <= ra[7]; done(pc); end
				8'h1F: begin ra <= {f[CF], ra[7:1]}; f[CF] <= ra[0]; done(pc); end
				8'h27: begin                                                // DAA
					ra <= daa;
					f  <= szp(daa) | {2'b00, f[KF], ra[4] ^ daa[4], 2'b00, f[VF], daa_h};
					done(pc);
				end
				8'h2F: begin ra <= ~ra; f[VF] <= 1; done(pc); end
				8'h37: begin f[CF] <= 1; done(pc); end
				8'h3F: begin f[CF] <= ~f[CF]; done(pc); end
				8'h08: if (m != 2) idle;                                    // DSUB
				       else begin
				           {rh, rl} <= {dsh[7:0], dsl[7:0]};
				           f <= {dsh[7], ({dsh[7:0], dsl[7:0]} == 16'd0), 1'b0, rh[4] ^ rb[4] ^ dsh[4], 1'b0,
				                 (rb[7] ^ rh[7]) & (rh[7] ^ dsh[7]), 1'b1, dsh[8]};
				           done(pc);
				       end
				8'h10: if (m == 0) idle;                                    // ARHL
				       else begin {rh, rl} <= {rh[7], rh, rl[7:1]}; f[CF] <= rl[0]; done(pc); end
				8'h18: if (m != 2) idle;                                    // RDEL
				       else begin {rd_, re} <= {rd_[6:0], re, rd_[7]}; f[CF] <= rd_[7]; f[VF] <= rd_[7] ^ rd_[6]; done(pc); end
				8'h28, 8'h38: case (m)                                      // LDHI, LDSI
					0: rdpc;
					1: begin z <= din; idle; end
					default: begin {rd_, re} <= (op[4] ? sp : hl) + {8'd0, z}; done(pc); end
				endcase
				8'h20: begin                                                // RIM
					ra <= {sid, p75, rst65, rst55, trap_ie_valid ? trap_ie : ie, mask};
					trap_ie_valid <= 0; done(pc);
				end
				8'h30: begin                                                // SIM
					if (ra[3]) mask <= ra[2:0];
					if (ra[4]) p75 <= 0;
					if (ra[6]) sod <= ra[7];
					done(pc);
				end
				// ------------------------------------------------ 40-BF
				8'h76: begin halt <= 1; rd <= 0; m <= 0; t <= 0; if (take) done(pc); end
				8'b01???110: if (m == 0) rdm(hl);                           // MOV r,M
				             else begin put_reg(op[5:3], din); done(pc); end
				8'b01110???: if (m == 0) wrm(hl, src); else done(pc);       // MOV M,r
				8'b01??????: begin put_reg(op[5:3], src); done(pc); end
				8'b10??????: if (op[2:0] == 3'd6 && m == 0) rdm(hl);        // ALU
				             else begin q = alu(op[5:3], ra, src, f[CF]); if (op[5:3] != 3'd7) ra <= q[7:0]; f <= q[15:8]; done(pc); end
				// ------------------------------------------------ C0-FF
				8'b11???110: if (m == 0) rdpc;
				             else begin q = alu(op[5:3], ra, din, f[CF]); if (op[5:3] != 3'd7) ra <= q[7:0]; f <= q[15:8]; done(pc); end
				8'b11???000, 8'hC9: case (m)                                // Rcc, RET
					0: if (cond || op[0]) pop1; else done(pc);
					1: begin z <= din; pop1; end
					default: done({din, z});
				endcase
				8'b11??0001: case (m)                                       // POP
					0: pop1;
					1: begin z <= din; pop1; end
					default: begin
						if (op[5:4] == 2'd3) {ra, f} <= {din, z}; else put_rp(op[5:4], {din, z});
						done(pc);
					end
				endcase
				8'b11???010, 8'hC3, 8'hDD, 8'hFD: case (m)                  // jumps
					0: rdpc;
					1: begin
						z <= din;
						if (op == 8'hC3 || (op == 8'hDD && !f[KF]) || (op == 8'hFD && f[KF]) || (op[2:0] == 3'd2 && cond)) rdpc;
						else done(pc + 16'd1);
					end
					default: done({din, z});
				endcase
				8'b11???100, 8'hCD: case (m)                                // calls
					0: rdpc;
					1: begin z <= din; if (cond || op[0]) rdpc; else done(pc + 16'd1); end
					2: begin w <= din; push1(pc[15:8]); end
					3: push1(pc[7:0]);
					default: done(wz);
				endcase
				8'b11??0101: case (m)                                       // PUSH
					0: push1(op[5:4] == 2'd3 ? ra : rp[15:8]);
					1: push1(op[5:4] == 2'd3 ? {f[7:4], 1'b0, f[2:0]} : rp[7:0]);
					default: done(pc);
				endcase
				8'b11???111, 8'hCB: case (m)                                // RST, RSTV, interrupts
					0: if (op != 8'hCB || f[VF]) push1(pc[15:8]); else done(pc);
					1: push1(pc[7:0]);
					default: done(ack ? {9'd0, vec} : op == 8'hCB ? 16'h0040 : {10'd0, op[5:3], 3'd0});
				endcase
				8'hE3: case (m)                                             // XTHL
					0: rdm(sp);
					1: begin z <= din; rdm(sp + 16'd1); end
					2: begin w <= din; wrm(sp + 16'd1, rh); end
					3: wrm(sp, rl);
					default: begin {rh, rl} <= wz; done(pc); end
				endcase
				8'hD9: case (m)                                             // SHLX
					0: wrm(de, rl);
					1: wrm(de + 16'd1, rh);
					default: done(pc);
				endcase
				8'hED: case (m)                                             // LHLX
					0: rdm(de);
					1: begin rl <= din; rdm(de + 16'd1); end
					default: begin rh <= din; done(pc); end
				endcase
				8'hDB, 8'hD3: case (m)                                      // IN, OUT
					0: rdpc;
					1: begin io <= 1; if (op[3]) rdm({din, din}); else wrm({din, din}, ra); end
					default: begin if (op[3]) ra <= din; done(pc); end
				endcase
				8'hE9: done(hl);
				8'hF9: begin sp <= hl; done(pc); end
				8'hEB: begin {rd_, re} <= hl; {rh, rl} <= de; done(pc); end
				8'hF3: begin ie <= 0; done(pc); end
				8'hFB: begin ie <= 1; done(pc); end
				default: done(pc);                                          // NOP
			endcase
		end
	end

	old75   <= rst75;
	oldtrap <= trap;
	if (rst75 & ~old75) p75 <= 1;
	if (trap & ~oldtrap) ptrap <= 1;
	if (~trap) ptrap <= 0;

	if (!reset_n) begin
		{rb, rc, rd_, re, rh, rl, ra, f} <= 0;
		pc <= 0; sp <= 0; w <= 0; z <= 0; op <= 0; m <= 0; t <= 0;
		addr <= 0; dout <= 0; rd <= 1; wr <= 0; io <= 0;
		ie <= 0; halt <= 0; ack <= 0; mask <= 3'b111; vec <= 0;
		p75 <= 0; ptrap <= 0; trap_ie <= 0; trap_ie_valid <= 0; sod <= 0;
	end
end

endmodule
