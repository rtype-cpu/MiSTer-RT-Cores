//============================================================================
//  TMS9980A CPU
//
//  Micro-programmed, one micro-operation per machine state, with the clock
//  counts of the TI data manual (two clocks per ALU step, four per 16 bit
//  memory access because of the 8 bit bus).
//
//  clk    : fast clock.  ce : one pulse per CPU clock (CKIN / 4).
//  Bus    : addr is stable for a full CPU clock before din is sampled.
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//============================================================================

module tms9980
#(
	parameter MAME_INT = 0      // tests only: 1 = interrupts as in MAME 0.276, with an entry of 36 clocks
	                            // that can also break off the fetch of the next instruction
)
(
	input             clk,
	input             ce,
	input             reset,

	output reg [13:0] addr,
	input       [7:0] din,
	output reg  [7:0] dout,
	output reg        we,       // one clk wide
	output reg        rd,       // one clk wide, when din is sampled

	output reg [10:0] cru_addr, // bit number
	output reg        cru_out,
	output reg        cru_we,   // one clk wide
	input             cru_in,

	input             irq,      // request, level sensitive
	input       [2:0] irq_level,

	output            iaq,      // an instruction word is being fetched
	output     [15:0] dbg_pc,
	output     [15:0] dbg_wp,
	output     [15:0] dbg_st,
	output reg [15:0] dbg_ir,
	output reg        dbg_fetch // one clk wide: new instruction in dbg_ir, dbg_pc is its address
);

// ---------------------------------------------------------------- micro ops
localparam [5:0]
	U_END=0,  U_NOP=1,  U_MRD=2,  U_MWR=3,  U_RRD=4,  U_RWR=5,  U_CIN=6,  U_COUT=7,
	U_DD=8,   U_RET=9,  U_CLR=10, U_SETA=11,U_ADD1=12,U_SETA1=13,U_PCA=14,U_SRC=15,
	U_ADDR=16,U_IMM=17, U_REG=18, U_F1=19,  U_COMP=20,U_F3=21,  U_MPY=22, U_DIV=23,
	U_XOP=24, U_SGL=25, U_ABS=26, U_X=27,   U_B=28,   U_BLWP=29,U_LDCR=30,U_STCR=31,
	U_SB=32,  U_TB=33,  U_JMP=34, U_SHF=35, U_AI=36,  U_CI=37,  U_LI=38,  U_LWPI=39,
	U_LIMI=40,U_STWP=41,U_EXT=42, U_RTWP=43,U_INT=44;

// program start addresses
localparam [7:0]
	P_DD=0,   P_F1=48,  P_COMP=55, P_F3=62,  P_XOR=69, P_MPY=76, P_DIV=85, P_XOP=97,
	P_SGL=113,P_ABS=118,P_X=124,   P_B=128,  P_BL=132, P_BLWP=138,P_LDCR=151,P_STCR=163,
	P_SB=176, P_TB=182, P_JMP=188, P_SHF=193,P_AI=202, P_CI=209, P_LI=216, P_LWPI=222,
	P_LIMI=227,P_STWP=234,P_EXT=238,P_RTWP=244,P_NONE=255;
// interrupt program lives in a second page
reg        page;
reg  [7:0] upc;
reg  [5:0] uop;

always @(*) begin
	uop = U_END;
	if (page) case (upc)
		0:uop=U_NOP; 1:uop=U_INT; 2:uop=U_MRD; 3:uop=U_INT; 4:uop=U_MWR; 5:uop=U_INT; 6:uop=U_MWR;
		7:uop=U_INT; 8:uop=U_MWR; 9:uop=U_INT; 10:uop=U_MRD; 11:uop=U_INT;
		default: uop=U_END;
	endcase
	else case (upc)
	// operand derivation, 8 steps for each mode
	0:uop=U_RRD; 1:uop=U_RET;                                                          // Rx
	8:uop=U_RRD; 9:uop=U_SETA; 10:uop=U_MRD; 11:uop=U_RET;                             // *Rx
	16:uop=U_CLR; 17:uop=U_PCA; 18:uop=U_MRD; 19:uop=U_ADDR; 20:uop=U_MRD; 21:uop=U_RET; // @sym
	24:uop=U_RRD; 25:uop=U_PCA; 26:uop=U_MRD; 27:uop=U_ADDR; 28:uop=U_MRD; 29:uop=U_RET; // @sym(Rx)
	32:uop=U_RRD; 33:uop=U_SETA1;34:uop=U_ADD1;35:uop=U_RWR; 36:uop=U_MRD; 37:uop=U_RET; // *Rx+ word
	40:uop=U_RRD; 41:uop=U_SETA1;42:uop=U_RWR; 43:uop=U_MRD; 44:uop=U_RET;             // *Rx+ byte
	// two operand, write back
	48:uop=U_NOP; 49:uop=U_DD; 50:uop=U_SRC; 51:uop=U_DD; 52:uop=U_F1; 53:uop=U_MWR;
	// compare
	55:uop=U_NOP; 56:uop=U_DD; 57:uop=U_SRC; 58:uop=U_DD; 59:uop=U_COMP; 60:uop=U_NOP;
	// COC, CZC
	62:uop=U_NOP; 63:uop=U_DD; 64:uop=U_F3; 65:uop=U_MRD; 66:uop=U_F3; 67:uop=U_NOP;
	// XOR
	69:uop=U_NOP; 70:uop=U_DD; 71:uop=U_F3; 72:uop=U_MRD; 73:uop=U_F3; 74:uop=U_MWR;
	// MPY
	76:uop=U_NOP; 77:uop=U_DD; 78:uop=U_MPY; 79:uop=U_MRD; 80:uop=U_MPY; 81:uop=U_MWR; 82:uop=U_MPY; 83:uop=U_MWR;
	// DIV  (step 89 is only reached on overflow and ends the instruction)
	85:uop=U_NOP; 86:uop=U_DD; 87:uop=U_DIV; 88:uop=U_MRD; 89:uop=U_DIV; 90:uop=U_END; 91:uop=U_MRD;
	92:uop=U_DIV; 93:uop=U_MWR; 94:uop=U_DIV; 95:uop=U_MWR;
	// XOP
	97:uop=U_NOP; 98:uop=U_DD; 99:uop=U_XOP; 100:uop=U_MRD; 101:uop=U_XOP; 102:uop=U_MWR; 103:uop=U_XOP; 104:uop=U_MWR;
	105:uop=U_XOP; 106:uop=U_MWR; 107:uop=U_XOP; 108:uop=U_MWR; 109:uop=U_XOP; 110:uop=U_MRD; 111:uop=U_XOP;
	// CLR SETO INV NEG INC INCT DEC DECT SWPB
	113:uop=U_NOP; 114:uop=U_DD; 115:uop=U_SGL; 116:uop=U_MWR;
	// ABS
	118:uop=U_NOP; 119:uop=U_DD; 120:uop=U_ABS; 121:uop=U_MWR; 122:uop=U_NOP;
	// X
	124:uop=U_NOP; 125:uop=U_DD; 126:uop=U_X;
	// B, BL
	128:uop=U_NOP; 129:uop=U_DD; 130:uop=U_B;
	132:uop=U_NOP; 133:uop=U_DD; 134:uop=U_B; 135:uop=U_NOP; 136:uop=U_MWR;
	// BLWP
	138:uop=U_NOP; 139:uop=U_DD; 140:uop=U_BLWP; 141:uop=U_NOP; 142:uop=U_MWR; 143:uop=U_BLWP; 144:uop=U_MWR;
	145:uop=U_BLWP; 146:uop=U_MWR; 147:uop=U_BLWP; 148:uop=U_MRD; 149:uop=U_BLWP;
	// LDCR
	151:uop=U_NOP; 152:uop=U_DD; 153:uop=U_SRC; 154:uop=U_NOP; 155:uop=U_LDCR; 156:uop=U_NOP; 157:uop=U_MRD;
	158:uop=U_LDCR; 159:uop=U_COUT; 160:uop=U_NOP;
	// STCR
	163:uop=U_NOP; 164:uop=U_DD; 165:uop=U_SRC; 166:uop=U_STCR; 167:uop=U_MRD; 168:uop=U_STCR; 169:uop=U_NOP;
	170:uop=U_CIN; 171:uop=U_STCR; 172:uop=U_NOP; 173:uop=U_NOP; 174:uop=U_NOP; 175:uop=U_MWR;
	// SBO, SBZ
	177:uop=U_SB; 178:uop=U_NOP; 179:uop=U_MRD; 180:uop=U_SB; 181:uop=U_COUT;
	// TB
	183:uop=U_TB; 184:uop=U_MRD; 185:uop=U_TB; 186:uop=U_CIN; 187:uop=U_TB;
	// jumps
	189:uop=U_NOP; 190:uop=U_JMP; 191:uop=U_JMP; 192:uop=U_NOP;
	// shifts
	194:uop=U_SHF; 195:uop=U_MRD; 196:uop=U_SHF; 197:uop=U_MRD; 198:uop=U_SHF; 199:uop=U_SHF; 200:uop=U_MWR; 201:uop=U_NOP;
	// AI ANDI ORI
	203:uop=U_REG; 204:uop=U_MRD; 205:uop=U_IMM; 206:uop=U_MRD; 207:uop=U_AI; 208:uop=U_MWR;
	// CI
	210:uop=U_REG; 211:uop=U_MRD; 212:uop=U_IMM; 213:uop=U_MRD; 214:uop=U_CI; 215:uop=U_NOP;
	// LI
	217:uop=U_IMM; 218:uop=U_MRD; 219:uop=U_LI; 220:uop=U_REG; 221:uop=U_MWR;
	// LWPI
	223:uop=U_IMM; 224:uop=U_MRD; 225:uop=U_NOP; 226:uop=U_LWPI;
	// LIMI
	228:uop=U_IMM; 229:uop=U_MRD; 230:uop=U_NOP; 231:uop=U_LIMI; 232:uop=U_NOP; 233:uop=U_NOP;
	// STWP STST
	235:uop=U_STWP; 236:uop=U_REG; 237:uop=U_MWR;
	// external instructions
	239:uop=U_NOP; 240:uop=U_NOP; 241:uop=U_EXT; 242:uop=U_NOP; 243:uop=U_NOP;
	// RTWP
	245:uop=U_NOP; 246:uop=U_RTWP; 247:uop=U_MRD; 248:uop=U_RTWP; 249:uop=U_MRD; 250:uop=U_RTWP; 251:uop=U_MRD; 252:uop=U_RTWP;
	default: uop=U_END;
	endcase
end

// ------------------------------------------------------------------ decoding
// Returns the start address of the micro program, P_NONE for illegal opcodes.
// Programs from SB on start one step later than their constant.
function [7:0] start(input [15:0] i);
	casez (i)
		16'b01??????????????,
		16'b101?????????????,
		16'b11??????????????: start = P_F1;
		16'b100?????????????: start = P_COMP;
		16'b00100???????????: start = P_F3;
		16'b001010??????????: start = P_XOR;
		16'b001011??????????: start = P_XOP;
		16'b001100??????????: start = P_LDCR;
		16'b001101??????????: start = P_STCR;
		16'b001110??????????: start = P_MPY;
		16'b001111??????????: start = P_DIV;
		16'h1D??, 16'h1E??  : start = P_SB  + 8'd1;
		16'h1F??            : start = P_TB  + 8'd1;
		16'h1???            : start = P_JMP + 8'd1;
		16'b000010??????????: start = P_SHF + 8'd1;
		16'b0000010000??????: start = P_BLWP;
		16'b0000010001??????: start = P_B;
		16'b0000010010??????: start = P_X;
		16'b0000011010??????: start = P_BL;
		16'b0000011101??????: start = P_ABS;
		16'b000001111???????: start = P_NONE;
		16'b000001??????????: start = P_SGL;
		16'h020?            : start = P_LI  + 8'd1;
		16'h022?, 16'h024?,
		16'h026?            : start = P_AI  + 8'd1;
		16'h028?            : start = P_CI  + 8'd1;
		16'h02A?, 16'h02C?  : start = P_STWP+ 8'd1;
		16'h02E?            : start = P_LWPI+ 8'd1;
		16'h030?            : start = P_LIMI+ 8'd1;
		16'h0380            : start = P_RTWP+ 8'd1;
		16'h0340, 16'h0360, 16'h03A0,
		16'h03C0, 16'h03E0  : start = P_EXT + 8'd1;
		default             : start = P_NONE;
	endcase
endfunction

// ----------------------------------------------------------------- registers
reg [15:0] PC, WP, ST, IR;
reg [15:0] ma;          // memory address
reg [15:0] cur;         // data register
reg [15:0] src, src_a;  // source operand and its address
reg [15:0] cpy, acpy;   // temporaries
reg [15:0] regc;        // index register contents
reg [15:0] crua;
reg  [3:0] rn;
reg  [2:0] step;        // progress within the ALU steps of an instruction
reg  [7:0] ret;
reg        dstn;        // operand derivation is for the destination
reg        noint;       // no interrupt after BLWP, XOP
reg        idle;
reg        fetching, running, pend_int, is_reset;
reg  [1:0] mph;         // memory phase
reg  [6:0] wait_n;      // CPU clocks still to spend
reg  [4:0] ccnt;        // CRU bits / shifts left
reg        cact;

reg [15:0] dbg_pc_r;
assign iaq    = fetching;
assign dbg_pc = dbg_pc_r;
assign dbg_wp = WP;
assign dbg_st = ST;

localparam LH=15, AGT=14, EQ=13, CY=12, OV=11, OP=10, XB=9;

wire        f1       = |IR[15:14];
wire        byte_f1  = f1 & IR[12];
wire        crushort = (IR[15:11]==5'b00110) && (IR[9:6]>=1) && (IR[9:6]<=8);
wire        byteop   = byte_f1 | crushort;
wire [4:0]  ccount   = {IR[9:6]==0, IR[9:6]};
wire [15:0] regaddr  = WP + {11'd0, rn, 1'b0};
wire [15:0] r3addr   = WP + {11'd0, IR[9:6], 1'b0};
wire [15:0] disp     = {{7{IR[7]}}, IR[7:0], 1'b0};

function [15:0] lae(input [15:0] st, input [15:0] a, input [15:0] b);
	lae = {a > b, $signed(a) > $signed(b), a == b, st[12:0]};
endfunction

// ---- two operand ALU
wire [15:0] s_al = byte_f1 ? {src_a[0] ? src[7:0] : src[15:8], 8'd0} : src;
wire [15:0] d_al = byte_f1 ? {ma[0]    ? cur[7:0] : cur[15:8], 8'd0} : cur;
reg  [16:0] f1r;
always @(*) case (IR[15:13])
	3'b101:  f1r = {1'b0,d_al} + {1'b0,s_al};             // A
	3'b011:  f1r = {1'b0,d_al} + {1'b0,~s_al} + 17'd1;    // S
	3'b111:  f1r = {1'b0,d_al | s_al};                    // SOC
	3'b010:  f1r = {1'b0,d_al & ~s_al};                   // SZC
	default: f1r = {1'b0,s_al};                           // MOV
endcase

// ---- single operand ALU
reg [16:0] sgr; reg sg_st, sg_cy, sg_ov;
always @(*) begin
	sg_st = 1; sg_cy = 1; sg_ov = 0; sgr = 0;
	case (IR[9:6])
		4'h3: begin sgr = 17'h00000; sg_st = 0; end                                              // CLR
		4'h4: begin sgr = {1'b0,~cur} + 17'd1; sg_ov = (cur == 16'h8000); end                    // NEG
		4'h5: begin sgr = {1'b0,~cur}; sg_cy = 0; end                                            // INV
		4'h6: begin sgr = {1'b0,cur} + 17'd1; sg_ov = ~cur[15] & sgr[15]; end                    // INC
		4'h7: begin sgr = {1'b0,cur} + 17'd2; sg_ov = ~cur[15] & sgr[15]; end                    // INCT
		4'h8: begin sgr = {1'b0,cur} + 17'h0FFFF; sg_ov = cur[15] & ~sgr[15]; end                // DEC
		4'h9: begin sgr = {1'b0,cur} + 17'h0FFFE; sg_ov = cur[15] & ~sgr[15]; end                // DECT
		4'hB: begin sgr = {1'b0,cur[7:0],cur[15:8]}; sg_st = 0; end                              // SWPB
		default: begin sgr = 17'h0FFFF; sg_st = 0; end                                           // SETO
	endcase
end

// ---- immediate ALU
wire [16:0] air = {1'b0,cur} + {1'b0,cpy};

// ---- jump conditions
reg jc;
always @(*) case (IR[11:8])
	4'h0: jc = 1;                      // JMP
	4'h1: jc = ~ST[AGT] & ~ST[EQ];     // JLT
	4'h2: jc = ~ST[LH] | ST[EQ];       // JLE
	4'h3: jc = ST[EQ];                 // JEQ
	4'h4: jc = ST[LH] | ST[EQ];        // JHE
	4'h5: jc = ST[AGT];                // JGT
	4'h6: jc = ~ST[EQ];                // JNE
	4'h7: jc = ~ST[CY];                // JNC
	4'h8: jc = ST[CY];                 // JOC
	4'h9: jc = ~ST[OV];                // JNO
	4'hA: jc = ~ST[LH] & ~ST[EQ];      // JL
	4'hB: jc = ST[LH] & ~ST[EQ];       // JH
	4'hC: jc = ST[OP];                 // JOP
	default: jc = 0;
endcase

// ---- multiplier, divider
reg [31:0] prod;
always @(posedge clk) prod <= src * cpy;
reg  [4:0] dcnt; reg dact;
reg [15:0] drem, dquo;
wire [16:0] dsh = {drem, dquo[15]};
wire [16:0] dsb = dsh - {1'b0,src};
function [4:0] bits(input [15:0] v);
	integer k; begin bits = 0; for (k=0;k<16;k=k+1) if (v[k]) bits = k[4:0] + 5'd1; end
endfunction

// ---- shifter
wire shc = (IR[9:8] == 2'd2) ? cur[15] : cur[0];
reg [15:0] shr1;
always @(*) case (IR[9:8])
	2'd0: shr1 = {cur[15], cur[15:1]};  // SRA
	2'd1: shr1 = {1'b0,    cur[15:1]};  // SRL
	2'd2: shr1 = {cur[14:0], 1'b0};     // SLA
	2'd3: shr1 = {cur[0],  cur[15:1]};  // SRC
endcase
reg shov;

wire [15:0] ldv = (ccount <= 8 && !src_a[0]) ? {8'd0, src[15:8]} : src;
wire        idone = irq && ({1'b0,irq_level} <= ST[3:0]) && !noint;

task decode(input [15:0] i, input [15:0] at);
	begin
		IR   <= i;
		upc  <= start(i);
		page <= 0;
		step <= 0;
		dstn <= 0;
		running <= (start(i) != P_NONE);
		if (start(i) != P_NONE) noint <= (start(i) == P_BLWP) || (start(i) == P_XOP);
		dbg_ir <= i; dbg_pc_r <= at; dbg_fetch <= 1;
	end
endtask

wire [15:0] daddr = (uop == U_RRD || uop == U_RWR) && running ? regaddr : ma;
wire        is_rd = !running || uop == U_MRD || uop == U_RRD;
wire        is_mem = !running || uop == U_MRD || uop == U_RRD || uop == U_MWR || uop == U_RWR;
reg   [7:0] hi;

always @(posedge clk) begin
	we <= 0; rd <= 0; cru_we <= 0; dbg_fetch <= 0;

	// serial divider, 16 fast clocks
	if (dact) begin
		drem <= dsb[16] ? dsh[15:0] : dsb[15:0];
		dquo <= {dquo[14:0], ~dsb[16]};
		dcnt <= dcnt - 1'd1;
		if (dcnt == 1) dact <= 0;
	end

	if (reset) begin
		PC <= 0; WP <= 0; ST <= 0; IR <= 0;
		running <= 1; page <= 1; upc <= 0; step <= 0; is_reset <= 1;
		mph <= 0; wait_n <= 0; noint <= 0; idle <= 0; dact <= 0; cact <= 0; fetching <= 0;
		addr <= 0; ma <= 0; cur <= 0; dstn <= 0;
	end
	else if (wait_n != 0) begin
		if (ce) wait_n <= wait_n - 1'd1;
	end
	else if (MAME_INT != 0 && !running && mph != 0 && idone) begin
		mph <= 0; fetching <= 0; wait_n <= 2;
		running <= 1; page <= 1; upc <= 0; step <= 0; is_reset <= 0; idle <= 0; noint <= 0;
	end
	else if (mph != 0) begin
		// remaining phases of a 16 bit access
		if (mph == 1) begin
			if (is_rd) begin hi <= din; rd <= 1; end
			mph <= 2; wait_n <= 1;
		end
		else if (mph == 2) begin
			addr <= {addr[13:1], 1'b1};
			if (!is_rd) begin dout <= cur[7:0]; we <= 1; end
			mph <= 3; wait_n <= 1;
		end
		else begin
			mph <= 0; wait_n <= 1; fetching <= 0;
			if (is_rd) begin cur <= {hi, din}; rd <= 1; end
			if (!running) begin
				decode({hi, din}, PC);
				PC <= (PC + 16'd2) & 16'h3FFE;
			end
			else begin
				if (uop == U_RRD) regc <= {hi, din};
				upc <= upc + 1'd1;
			end
		end
	end
	else if (!running && idone) begin
		// TI data book: 6 ALU and 5 memory cycles, 32 clocks. The extra ALU cycle at 0 is for reset only.
		running <= 1; page <= 1; step <= 0; is_reset <= 0; idle <= 0; noint <= 0;
		if (MAME_INT) begin upc <= 0; wait_n <= 2; end else upc <= 1;
	end
	else if (!running && idle) wait_n <= 1;
	else if (is_mem) begin
		// first phase
		if (!running) begin addr <= {PC[13:1], 1'b0}; fetching <= 1; end
		else          addr <= {daddr[13:1], 1'b0};
		if (running && uop == U_RRD) ma <= regaddr;
		if (!is_rd) begin dout <= cur[15:8]; we <= 1; end
		mph <= 1; wait_n <= 1;
	end
	else begin
		upc <= upc + 1'd1;
		wait_n <= 2;
		case (uop)
		U_END: begin running <= 0; wait_n <= 0; end
		U_NOP: ;
		U_DD: begin
			ret <= upc + 1'd1; wait_n <= 0; dstn <= 1;
			rn  <= dstn ? IR[9:6] : IR[3:0];
			case (dstn ? IR[11:10] : IR[5:4])
				0: upc <= P_DD;
				1: upc <= P_DD + 8'd8;
				2: upc <= P_DD + ((dstn ? IR[9:6] : IR[3:0]) != 0 ? 8'd24 : 8'd16);
				3: upc <= P_DD + (byteop ? 8'd40 : 8'd32);
			endcase
		end
		U_RET:   begin upc <= ret; wait_n <= 0; end
		U_CLR:   regc <= 0;
		U_SETA:  ma <= cur;
		U_ADD1:  cur <= cur + 1'd1;
		U_SETA1: begin ma <= cur; cur <= cur + 1'd1; end
		U_PCA:   begin ma <= PC; PC <= (PC + 16'd2) & 16'h3FFE; end
		U_ADDR:  ma <= cur + regc;
		U_SRC:   begin src <= cur; src_a <= ma; end
		U_IMM:   begin cpy <= cur; acpy <= ma; ma <= PC; PC <= (PC + 16'd2) & 16'h3FFE; end
		U_REG:   ma <= WP + {11'd0, IR[3:0], 1'b0};
		U_F1: begin
			ST[15:13] <= {f1r[15:0] != 0, ~f1r[15] & (f1r[15:0] != 0), f1r[15:0] == 0};
			if (IR[15:13] == 3'b101) begin ST[CY] <= f1r[16]; ST[OV] <= (f1r[15]^d_al[15]) & (f1r[15]^s_al[15]); end
			if (IR[15:13] == 3'b011) begin ST[CY] <= f1r[16]; ST[OV] <= (d_al[15]^s_al[15]) & (d_al[15]^f1r[15]); end
			if (byte_f1) begin
				ST[OP] <= ^f1r[15:8];
				cur <= ma[0] ? {cur[15:8], f1r[15:8]} : {f1r[15:8], cur[7:0]};
			end
			else cur <= f1r[15:0];
		end
		U_COMP: begin
			ST <= lae(ST, s_al, d_al);
			if (byte_f1) ST[OP] <= ^s_al[15:8];
		end
		U_F3: begin
			step <= step + 1'd1;
			if (step == 0) begin ma <= r3addr; src <= cur; end
			else case (IR[11:10])
				0: ST[EQ] <= (cur & src) == src;   // COC
				1: ST[EQ] <= (~cur & src) == src;  // CZC
				default: begin cur <= cur ^ src; ST <= lae(ST, cur ^ src, 16'd0); end
			endcase
		end
		U_MPY: begin
			step <= step + 1'd1;
			case (step)
				0: begin src <= cur; ma <= r3addr; end
				1: begin cpy <= cur; wait_n <= 36; upc <= upc; end
				// product is ready, this extra step takes no time
				2: begin cur <= prod[31:16]; wait_n <= 0; end
				default: begin cur <= prod[15:0]; ma <= ma + 16'd2; end
			endcase
		end
		U_DIV: begin
			step <= step + 1'd1;
			case (step)
				0: begin src <= cur; ma <= r3addr; acpy <= r3addr; end
				1: begin
					ST[OV] <= !(cur < src);
					if (cur < src) upc <= upc + 8'd2;
					cpy <= cur; ma <= ma + 16'd2;
				end
				2: begin drem <= cpy; dquo <= cur; dcnt <= 16; dact <= 1; ma <= acpy; wait_n <= 64; upc <= upc; end
				// quotient is ready; bigger remainders take longer
				3: begin cur <= dquo; wait_n <= {1'b0, bits(drem), 1'b0}; end
				default: begin cur <= drem; ma <= ma + 16'd2; end
			endcase
		end
		U_XOP: begin
			step <= step + 1'd1;
			case (step)
				0: begin acpy <= ma; ma <= 16'h0040 + {10'd0, IR[9:6], 2'b00}; wait_n <= 6; end
				1: begin cpy <= WP; WP <= cur & 16'h3FFE; cur <= acpy; ma <= (cur & 16'h3FFE) + 16'd22; end
				2: begin ma <= WP + 16'd30; cur <= ST; end
				3: begin ma <= WP + 16'd28; cur <= PC; end
				4: begin ma <= WP + 16'd26; cur <= cpy; end
				5: begin ma <= 16'h0042 + {10'd0, IR[9:6], 2'b00}; ST[XB] <= 1; end
				default: PC <= cur & 16'h3FFE;
			endcase
		end
		U_SGL: begin
			cur <= sgr[15:0];
			if (sg_st) begin
				ST[15:13] <= {sgr[15:0] != 0, ~sgr[15] & (sgr[15:0] != 0), sgr[15:0] == 0};
				if (sg_cy) begin ST[CY] <= sgr[16]; ST[OV] <= sg_ov; end
			end
		end
		U_ABS: begin
			ST <= lae(ST, cur, 16'd0);
			ST[CY] <= 0; ST[OV] <= (cur == 16'h8000);
			if (cur[15]) begin cur <= ~cur + 16'd1; wait_n <= 4; end
			else upc <= upc + 8'd2;
		end
		U_X: decode(cur, ma);
		U_B: begin cur <= PC; PC <= ma & 16'h3FFE; ma <= WP + 16'd22; end
		U_BLWP: begin
			step <= step + 1'd1;
			case (step)
				0: begin cpy <= WP; WP <= cur & 16'h3FFE; acpy <= ma + 16'd2; ma <= (cur & 16'h3FFE) + 16'd30; cur <= ST; end
				1: begin cur <= PC;  ma <= ma - 16'd2; end
				2: begin cur <= cpy; ma <= ma - 16'd2; end
				3: ma <= acpy;
				default: PC <= cur & 16'h3FFE;
			endcase
		end
		U_LDCR: begin
			step <= step + 1'd1;
			if (step == 0) ma <= WP + 16'd24;
			else begin
				crua <= cur; ccnt <= ccount; cpy <= ldv;
				ST <= (ccount <= 8) ? lae(ST, {ldv[7:0], 8'd0}, 16'd0) : lae(ST, ldv, 16'd0);
				if (ccount <= 8) ST[OP] <= ^ldv[7:0];
			end
		end
		U_STCR: begin
			step <= step + 1'd1;
			case (step)
				0: begin ma <= WP + 16'd24; wait_n <= 0; end
				1: begin crua <= cur; ccnt <= ccount; cpy <= 0; end
				default: begin
					ma <= src_a;
					if (ccount <= 8) begin
						ST <= lae(ST, {cpy[7:0], 8'd0}, 16'd0); ST[OP] <= ^cpy[7:0];
						cur <= src_a[0] ? {src[15:8], cpy[7:0]} : {cpy[7:0], src[7:0]};
						wait_n <= 7'd28 - {1'b0, ccount, 1'b0};
					end
					else begin
						ST <= lae(ST, cpy, 16'd0); cur <= cpy;
						wait_n <= 7'd44 - {1'b0, ccount, 1'b0};
					end
				end
			endcase
		end
		U_COUT: begin
			cru_addr <= crua[11:1]; cru_out <= cpy[0]; cru_we <= 1;
			cpy <= {1'b0, cpy[15:1]}; crua <= crua + 16'd2; ccnt <= ccnt - 1'd1;
			if (ccnt != 1) upc <= upc;
		end
		U_CIN: begin
			// address first, sample one CPU clock later
			if (!cact) begin cru_addr <= crua[11:1]; cact <= 1; wait_n <= 1; upc <= upc; end
			else begin
				cact <= 0; wait_n <= 1;
				cpy[ccount - ccnt] <= cru_in;
				crua <= crua + 16'd2; ccnt <= ccnt - 1'd1;
				if (ccnt != 1) upc <= upc;
			end
		end
		U_SB: begin
			step <= step + 1'd1;
			if (step == 0) ma <= WP + 16'd24;
			else begin cpy <= {15'd0, IR[8]}; crua <= cur + disp; ccnt <= 1; end
		end
		U_TB: begin
			step <= step + 1'd1;
			case (step)
				0: ma <= WP + 16'd24;
				1: begin crua <= cur + disp; ccnt <= 1; cpy <= 0; end
				default: ST[EQ] <= cpy[0];
			endcase
		end
		U_JMP: begin
			step <= step + 1'd1;
			if (step == 0) begin if (!jc) upc <= upc + 8'd2; end
			else PC <= (PC + disp) & 16'h3FFE;
		end
		U_SHF: begin
			case (step)
				0: begin ma <= WP + {11'd0, IR[3:0], 1'b0}; step <= 1; end
				1: begin
					cpy <= cur; acpy <= ma; ma <= WP;
					if (IR[7:4] != 0) begin cur <= {12'd0, IR[7:4]}; upc <= upc + 8'd3; step <= 3; end
					else begin wait_n <= 4; step <= 2; end
				end
				2: begin wait_n <= 4; step <= 3; end
				3: begin
					// load, takes no time
					ccnt <= {cur[3:0] == 0, cur[3:0]}; cur <= cpy; ma <= acpy; shov <= 0;
					wait_n <= 0; step <= 4; upc <= upc;
				end
				default: begin
					cur <= shr1; ccnt <= ccnt - 1'd1;
					if (cur[15] ^ cur[14]) shov <= 1;
					if (ccnt != 1) upc <= upc;
					else begin
						ST <= lae(ST, shr1, 16'd0);
						ST[CY] <= shc;
						if (IR[9:8] == 2'd2) ST[OV] <= shov | (cur[15] ^ cur[14]);
					end
				end
			endcase
		end
		U_AI: begin
			ma <= acpy;
			case (IR[6:5])
				2'd1: begin   // AI
					cur <= air[15:0]; ST <= lae(ST, air[15:0], 16'd0);
					ST[CY] <= air[16]; ST[OV] <= (air[15]^cur[15]) & (air[15]^cpy[15]);
				end
				2'd2: begin cur <= cur & cpy; ST <= lae(ST, cur & cpy, 16'd0); end
				default: begin cur <= cur | cpy; ST <= lae(ST, cur | cpy, 16'd0); end
			endcase
		end
		U_CI:   ST <= lae(ST, cpy, cur);
		U_LI:   ST <= lae(ST, cur, 16'd0);
		U_LWPI: WP <= cur & 16'h3FFE;
		U_LIMI: ST[3:0] <= cur[3:0];
		U_STWP: cur <= IR[6] ? ST : WP;
		U_EXT:  if (IR[7:5] == 3'b010) idle <= 1;
		U_RTWP: begin
			step <= step + 1'd1;
			case (step)
				0: ma <= WP + 16'd30;
				1: begin ST <= cur; ma <= ma - 16'd2; wait_n <= 0; end
				2: begin PC <= cur & 16'h3FFE; ma <= ma - 16'd2; wait_n <= 0; end
				default: WP <= cur & 16'h3FFE;
			endcase
		end
		U_INT: begin
			step <= step + 1'd1;
			case (step)
				0: begin ma <= is_reset ? 16'd0 : {11'd0, irq_level, 2'b00}; if (is_reset) wait_n <= 4; end
				1: begin acpy <= ma; cpy <= WP; WP <= cur & 16'h3FFE; cur <= ST; ma <= (cur & 16'h3FFE) + 16'd30; end
				2: begin cur <= PC;  ma <= WP + 16'd28; end
				3: begin cur <= cpy; ma <= WP + 16'd26; end
				4: ma <= acpy + 16'd2;
				default: begin
					PC <= cur & 16'h3FFE;
					if (!is_reset) ST[3:0] <= {1'b0, irq_level} - 4'd1;
				end
			endcase
		end
		default: ;
		endcase
	end
end

endmodule
