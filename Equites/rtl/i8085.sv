//============================================================================
//  Intel 8085A processor
//
//  Machine cycles take the number of clock states given in Intel's MCS-80/85
//  family user's manual. Flags follow MAME's i8085 (BSD-3-Clause).
//  The undocumented instructions are not here: they run as NOP and set `undoc`.
//  RST5.5 and RST6.5 are not wired on this board and are left out.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module i8085
(
	input             clk,
	input             cen,          // one clock state
	input             rst,

	output reg [15:0] addr,
	output reg  [7:0] dout,
	input       [7:0] din,          // must be valid two states after the address
	output reg        rd,           // one clk pulse when din has been taken
	output reg        wr,           // one clk pulse, addr and dout valid
	output reg        io,

	input             trap,
	input             rst75,        // rising edge
	input             intr,         // level; the instruction is RST 7
	output reg        inta,         // one clk pulse
	output reg        undoc
);

reg [15:0] pc, sp;
reg  [7:0] a, b, c, d, e, h, l, w, z;
reg        fs, fz, fk, fh, fp, fv, fc;

wire [7:0] f = {fs, fz, fk, fh, 1'b0, fp, fv, fc};

// ---------------------------------------------------------------- interrupts
reg        ie, m75, m65, m55, i75, trap_p, trap_l, r75_l;

reg        trap_ie_v, trap_ie;      // first RIM after a TRAP shows the old IE
reg        halt;

// ---------------------------------------------------------------- machine cycles
localparam [4:0]
	M1 = 0, IMM1 = 1, IMM2 = 2, RDM = 3, WRM = 4, RDZ = 5, RDZ1 = 6, WRZ = 7, WRZ1 = 8,
	PUH = 9, PUL = 10, POL = 11, POH = 12, IOR = 13, IOW = 14, IDLE = 15, IDLE2 = 16,
	XRL = 17, XRH = 18, XWH = 19, XWL = 20, INTM = 21, HLT = 22;

reg [4:0] mc;
reg [2:0] t;
reg [7:0] op;
reg [1:0] itype;                    // 0 RST 7 from INTR, 1 RST7.5, 2 TRAP

function [7:0] reg8(input [2:0] n);
	case (n)
		0: reg8 = b; 1: reg8 = c; 2: reg8 = d; 3: reg8 = e;
		4: reg8 = h; 5: reg8 = l; 6: reg8 = z; 7: reg8 = a;
	endcase
endfunction

wire [15:0] rp = (op[5:4] == 0) ? {b, c} : (op[5:4] == 1) ? {d, e} : (op[5:4] == 2) ? {h, l} : sp;
wire [15:0] hl = {h, l};
wire [15:0] wz = {w, z};

reg cond;
always @(*) case (op[5:3])
	0: cond = ~fz; 1: cond = fz; 2: cond = ~fc; 3: cond = fc;
	4: cond = ~fp; 5: cond = fp; 6: cond = ~fs; 7: cond = fs;
endcase

// ---------------------------------------------------------------- arithmetic
wire is_imm = (op[7:6] == 2'b11);
wire [7:0] v   = is_imm ? z : reg8(op[2:0]);
wire       cin = fc & op[3];
wire [8:0] sum = {1'b0, a} + {1'b0, v} + {8'd0, cin};
wire       cinb = fc & (op[5:3] == 3);
wire [8:0] dif = {1'b0, a} - {1'b0, v} - {8'd0, cinb};
reg  [7:0] res;
reg        rc, rh, rv;
always @(*) begin
	rc = 0; rh = 0; rv = 0;
	case (op[5:3])
		0, 1:    begin res = sum[7:0]; rc = sum[8]; rh = a[4] ^ v[4] ^ sum[4]; end
		2, 3, 7: begin res = dif[7:0]; rc = dif[8]; rh = ~(a[4] ^ v[4] ^ dif[4]); rv = 1; end
		4:       begin res = a & v; rh = 1; end
		5:       res = a ^ v;
		default: res = a | v;
	endcase
end

wire [7:0] iv  = reg8(op[5:3]);
wire [7:0] inc = iv + 8'd1;
wire [7:0] dec = iv - 8'd1;
wire [7:0] idr = op[0] ? dec : inc;

wire [7:0] daa_r = a + (((fh || a[3:0] > 9) ? 8'h06 : 8'h00) + ((fc || a > 8'h99) ? 8'h60 : 8'h00));
wire [16:0] dad  = {1'b0, hl} + {1'b0, rp};
wire [15:0] rpx  = op[3] ? rp - 16'd1 : rp + 16'd1;

task set8(input [2:0] n, input [7:0] x);
	case (n)
		0: b <= x; 1: c <= x; 2: d <= x; 3: e <= x;
		4: h <= x; 5: l <= x; 6: z <= x; 7: a <= x;
	endcase
endtask

task szp(input [7:0] x);
	fs <= x[7]; fz <= (x == 0); fp <= ~^x;
endtask

task alu;
	if (op[5:3] != 7) a <= res;
	szp(res); fc <= rc; fh <= rh; fv <= rv; fk <= 0;
endtask

// states of the first machine cycle
wire six = (op ==? 8'b00??_?011) || (op ==? 8'b11??_?000) || (op ==? 8'b11??_?100) || (op ==? 8'b11??_0101)
         || (op ==? 8'b11??_?111) || (op == 8'hCD) || (op == 8'hE9) || (op == 8'hF9);

// ---------------------------------------------------------------- sequencer
reg       fin;                      // the instruction ends at this state
reg [4:0] nx;                       // next machine cycle
reg [15:0] npc;

task start(input [4:0] n);
	mc <= n; t <= 0; io <= 0;
	case (n)
		IMM1, IMM2: addr <= npc;
		RDM:        addr <= (op ==? 8'b000?_1010) ? rp : hl;
		WRM:        begin
		            addr <= (op ==? 8'b000?_0010) ? rp : hl;
		            dout <= (op ==? 8'b000?_0010) ? a : (op ==? 8'b0011_010?) ? idr : (op[7:6] == 1) ? reg8(op[2:0]) : z;
		            end
		default:;
	endcase
endtask

wire int_ok = ie;
// the enable bit after the instruction that ends now: EI and DI change it at the same clock
// at which a TRAP is taken, and RIM has to show the new value in the TRAP routine
wire ie_now = (mc == M1 && op == 8'hFB) ? 1'b1 : (mc == M1 && op == 8'hF3) ? 1'b0 : ie;
wire int_any = trap_p | (int_ok & ((i75 & ~m75) | intr));

always @(posedge clk) begin
	rd <= 0; wr <= 0; inta <= 0;
	trap_l <= trap; r75_l <= rst75;
	if (rst) begin
		pc <= 0; sp <= 0; {a, b, c, d, e, h, l, w, z} <= 0;
		{fs, fz, fk, fh, fp, fv, fc} <= 0;
		ie <= 0; {m75, m65, m55} <= '1; i75 <= 0; trap_p <= 0;
		trap_ie_v <= 0; trap_ie <= 0; halt <= 0;
		mc <= M1; t <= 0; op <= 0; itype <= 0; addr <= 0; dout <= 0; io <= 0; undoc <= 0;
	end
	else begin
		if (cen) begin
			t   <= t + 1'd1;
			fin = 0; nx = M1; npc = pc;
			// addr and dout stay as they are for one state after this
			if (t == 1 && (mc == WRM || mc == WRZ || mc == WRZ1 || mc == PUH || mc == PUL || mc == IOW || mc == XWH || mc == XWL)) wr <= 1;

			case (mc)
			M1: begin
				if (t == 0) begin addr <= pc; io <= 0; end
				if (t == 2) begin op <= din; rd <= 1; pc <= pc + 16'd1; end
				if (t == (six ? 5 : 3) && t >= 3) begin
					nx = M1; fin = 1;
					casez (op)
						8'b00??_0001: begin nx = IMM1; fin = 0; end                               // LXI
						8'b000?_0010: begin nx = WRM;  fin = 0; end                               // STAX
						8'b000?_1010: begin nx = RDM;  fin = 0; end                               // LDAX
						8'b001?_?010: begin nx = IMM1; fin = 0; end                               // SHLD LHLD STA LDA
						8'b00??_?011: begin                                                      // INX DCX
								case (op[5:4]) 0: {b, c} <= rpx; 1: {d, e} <= rpx; 2: {h, l} <= rpx; 3: sp <= rpx; endcase
								fk <= op[3] ? &rpx : ~|rpx;
							end
						8'b0011_010?: begin nx = RDM; fin = 0; end                                // INR M, DCR M
						8'b00??_?10?: begin                                                      // INR DCR
								set8(op[5:3], idr); szp(idr); fk <= 0;
								fh <= op[0] ? |iv[3:0] : &iv[3:0]; fv <= op[0];
							end
						8'b00??_?110: begin nx = IMM1; fin = 0; end                               // MVI
						8'b00??_1001: begin nx = IDLE; fin = 0; end                               // DAD
						8'h07: begin a <= {a[6:0], a[7]}; fc <= a[7]; end
						8'h0F: begin a <= {a[0], a[7:1]}; fc <= a[0]; end
						8'h17: begin a <= {a[6:0], fc};   fc <= a[7]; end
						8'h1F: begin a <= {fc, a[7:1]};   fc <= a[0]; end
						8'h27: begin                                                             // DAA
								a <= daa_r; szp(daa_r); fh <= a[4] ^ daa_r[4]; fc <= fc | (a > 8'h99);
							end
						8'h2F: begin a <= ~a; fv <= 1; end
						8'h37: fc <= 1;
						8'h3F: fc <= ~fc;
						8'h20: begin                                                             // RIM
								a <= {1'b0, i75, 2'b00, trap_ie_v ? trap_ie : ie, m75, m65, m55};
								trap_ie_v <= 0;
							end
						8'h30: begin                                                             // SIM
								if (a[3]) {m75, m65, m55} <= a[2:0];
								if (a[4]) i75 <= 0;
							end
						8'h00: ;
						8'h76: begin fin = 0; nx = HLT; end
						8'b01??_?110: begin nx = RDM; fin = 0; end                                // MOV r,M
						8'b0111_0???: begin nx = WRM; fin = 0; end                                // MOV M,r
						8'b01??_????: set8(op[5:3], reg8(op[2:0]));
						8'b10??_?110: begin nx = RDM; fin = 0; end                                // ALU M
						8'b10??_????: alu;
						8'b11??_?000: if (cond) begin nx = POL; fin = 0; end                      // Rcc
						8'b11??_0001: begin nx = POL; fin = 0; end                                // POP
						8'hC9:        begin nx = POL; fin = 0; end                                // RET
						8'b11??_?010, 8'hC3: begin nx = IMM1; fin = 0; end                        // Jcc JMP
						8'b11??_?100, 8'hCD: begin nx = IMM1; fin = 0; end                        // Ccc CALL
						8'b11??_0101: begin nx = PUH; fin = 0; end                                // PUSH
						8'b11??_?110: begin nx = IMM1; fin = 0; end                               // ALU imm
						8'b11??_?111: begin nx = PUH; fin = 0; end                                // RST
						8'hD3, 8'hDB: begin nx = IMM1; fin = 0; end                               // OUT IN
						8'hE3:        begin nx = XRL; fin = 0; end                                // XTHL
						8'hEB:        begin {d, e} <= hl; {h, l} <= {d, e}; end
						8'hE9:        begin npc = hl; pc <= hl; end
						8'hF9:        sp <= hl;
						8'hF3:        ie <= 0;
						8'hFB:        ie <= 1;
						default:      undoc <= 1;
					endcase
					if (!fin) start(nx);
				end
			end

			IMM1: if (t == 2) begin
				z <= din; rd <= 1; npc = pc + 16'd1; pc <= npc;
				casez (op)
					8'b00??_0001, 8'b001?_?010: start(IMM2);
					8'h36: begin mc <= WRM; t <= 0; addr <= hl; dout <= din; end
					8'b00??_?110: begin set8(op[5:3], din); fin = 1; end
					8'b11??_?110: begin mc <= IDLE2; t <= 0; fin = 1; end                         // done below
					8'hD3: begin mc <= IOW; t <= 0; addr <= {din, din}; io <= 1; dout <= a; end
					8'hDB: begin mc <= IOR; t <= 0; addr <= {din, din}; io <= 1; end
					8'hC3, 8'hCD: start(IMM2);
					default: if (cond) start(IMM2);                                               // Jcc Ccc
					         else begin npc = pc + 16'd2; pc <= npc; fin = 1; end
				endcase
			end

			IMM2: if (t == 2) begin
				w <= din; rd <= 1; npc = pc + 16'd1; pc <= npc;
				casez (op)
					8'b00??_0001: begin
							case (op[5:4]) 0: {b, c} <= {din, z}; 1: {d, e} <= {din, z}; 2: {h, l} <= {din, z}; 3: sp <= {din, z}; endcase
							fin = 1;
						end
					8'b001?_1010: begin mc <= RDZ; t <= 0; addr <= {din, z}; end
					8'b001?_0010: begin mc <= WRZ; t <= 0; addr <= {din, z}; dout <= op[4] ? a : l; end
					8'b11??_?010, 8'hC3: begin npc = {din, z}; pc <= npc; fin = 1; end
					default: begin mc <= PUH; t <= 0; end
				endcase
			end

			RDM: if (t == 2) begin
				rd <= 1; z <= din;
				casez (op)
					8'b000?_1010: begin a <= din; fin = 1; end
					8'b01??_????: begin set8(op[5:3], din); fin = 1; end
					8'b0011_010?: begin mc <= XWL; t <= 0; end                                    // INR M: write below
					default: fin = 1;                                                             // ALU M: done below
				endcase
			end

			WRM: if (t == 2) begin fin = 1; end

			RDZ: if (t == 2) begin
				rd <= 1;
				if (op[4]) begin a <= din; fin = 1; end
				else begin l <= din; mc <= RDZ1; t <= 0; addr <= wz + 16'd1; end
			end
			RDZ1: if (t == 2) begin rd <= 1; h <= din; fin = 1; end

			WRZ: if (t == 2) begin if (op[4]) fin = 1; else begin mc <= WRZ1; t <= 0; end end
			WRZ1: begin
				if (t == 0) begin addr <= wz + 16'd1; dout <= h; end
				if (t == 2) begin fin = 1; end
			end

			PUH: begin
				if (t == 0) begin
					addr <= sp - 16'd1; sp <= sp - 16'd1;
					if (op ==? 8'b11??_0101) case (op[5:4]) 0: dout <= b; 1: dout <= d; 2: dout <= h; 3: dout <= a; endcase
					else dout <= pc[15:8];
				end
				if (t == 2) begin mc <= PUL; t <= 0; end
			end
			PUL: begin
				if (t == 0) begin
					addr <= sp - 16'd1; sp <= sp - 16'd1;
					if (op ==? 8'b11??_0101) case (op[5:4]) 0: dout <= c; 1: dout <= e; 2: dout <= l; 3: dout <= f; endcase
					else dout <= pc[7:0];
				end
				if (t == 2) begin
					fin = 1;
					casez (op)
						8'b11??_0101: ;
						8'b11??_?111: begin
								npc = {10'd0, op[5:3], 3'd0};
								if (itype == 1) npc = 16'h003C;
								if (itype == 2) npc = 16'h0024;
								pc <= npc;
							end
						default: begin npc = wz; pc <= wz; end
					endcase
				end
			end

			POL: begin
				if (t == 0) addr <= sp;
				if (t == 2) begin rd <= 1; z <= din; sp <= sp + 16'd1; mc <= POH; t <= 0; end
			end
			POH: begin
				if (t == 0) addr <= sp;
				if (t == 2) begin
					rd <= 1; sp <= sp + 16'd1; fin = 1;
					if (op ==? 8'b11??_0001) case (op[5:4])
						0: {b, c} <= {din, z};
						1: {d, e} <= {din, z};
						2: {h, l} <= {din, z};
						3: begin a <= din; {fs, fz, fk, fh} <= z[7:4]; {fp, fv, fc} <= z[2:0]; end
					endcase
					else begin npc = {din, z}; pc <= npc; end
				end
			end

			IOR: if (t == 2) begin rd <= 1; a <= din; fin = 1; end
			IOW: if (t == 2) begin fin = 1; end

			IDLE:  if (t == 5) begin {h, l} <= dad[15:0]; fc <= dad[16]; fin = 1; end             // DAD

			XRL: begin
				if (t == 0) addr <= sp;
				if (t == 2) begin rd <= 1; z <= din; mc <= XRH; t <= 0; end
			end
			XRH: begin
				if (t == 0) addr <= sp + 16'd1;
				if (t == 2) begin rd <= 1; w <= din; mc <= XWH; t <= 0; end
			end
			XWH: begin
				if (t == 0) begin addr <= sp + 16'd1; dout <= h; end
				if (t == 2) begin mc <= XWL; t <= 0; end
			end
			XWL: begin
				if (op == 8'hE3) begin
					if (t == 0) begin addr <= sp; dout <= l; end
					if (t == 2) begin {h, l} <= wz; fin = 1; end
				end
				else begin                                                                       // INR M, DCR M
					if (t == 0) begin
						addr <= hl; dout <= idr; szp(idr); fk <= 0;
						fh <= op[0] ? |z[3:0] : &z[3:0]; fv <= op[0];
					end
					if (t == 2) begin fin = 1; end
				end
			end

			INTM: if (t == 5) begin mc <= PUH; t <= 0; end

			HLT: begin halt <= 1; t <= 0; if (int_any) fin = 1; end
			default: fin = 1;
			endcase

			if (fin) begin
				// the ALU instructions with a memory or immediate operand
				if ((mc == RDM && op[7:6] == 2) || (mc == IMM1 && op ==? 8'b11??_?110)) do_alu <= 1;
				mc <= M1; t <= 0; io <= 0; halt <= 0;
				itype   <= 0;
				addr    <= npc;
				if (trap_p | (((mc == M1 && op == 8'hF3) ? 1'b0 : int_ok) & ~(mc == M1 && op == 8'hFB) & ((i75 & ~m75) | intr))) begin
					mc <= INTM; op <= 8'hFF; ie <= 0;
					if (trap_p) begin itype <= 2; trap_p <= 0; trap_ie <= ie_now; trap_ie_v <= 1; end
					else if (i75 & ~m75) begin itype <= 1; i75 <= 0; end
					else inta <= 1;
				end
			end
		end

		if (trap & ~trap_l) trap_p <= 1;
		if (~trap) trap_p <= 0;
		if (rst75 & ~r75_l) i75 <= 1;

		if (do_alu) begin
			do_alu <= 0;
			alu_l;
		end
	end
	op_l <= op;
end

// Operand from memory: z is ready one clk after the last state
reg       do_alu = 0;
reg [7:0] op_l;
wire [8:0] sum2 = {1'b0, a} + {1'b0, z} + {8'd0, fc & op_l[3]};
wire [8:0] dif2 = {1'b0, a} - {1'b0, z} - {8'd0, fc & (op_l[5:3] == 3)};
reg  [7:0] res2;
reg        rc2, rh2, rv2;
always @(*) begin
	rc2 = 0; rh2 = 0; rv2 = 0;
	case (op_l[5:3])
		0, 1:    begin res2 = sum2[7:0]; rc2 = sum2[8]; rh2 = a[4] ^ z[4] ^ sum2[4]; end
		2, 3, 7: begin res2 = dif2[7:0]; rc2 = dif2[8]; rh2 = ~(a[4] ^ z[4] ^ dif2[4]); rv2 = 1; end
		4:       begin res2 = a & z; rh2 = 1; end
		5:       res2 = a ^ z;
		default: res2 = a | z;
	endcase
end
task alu_l;
	if (op_l[5:3] != 7) a <= res2;
	szp(res2); fc <= rc2; fh <= rh2; fv <= rv2; fk <= 0;
endtask

endmodule
