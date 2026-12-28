//
// V30 type processor: an 8086, run by its original microcode, one microinstruction per clock,
// with the bit instructions of the V30 and the shifts by a constant of the 80186 added.
// The execution part comes from z8086 by nand2mario (December 2025, Apache License 2.0,
// github.com/nand2mario/z8086). Changed here: clock enable, bus unit (word bus, 6-byte queue,
// bus cycles of 4 clocks), the execution part waits for its bus cycles as the chip does,
// interrupts inside repeated string instructions, HLT.
//
`timescale 1ns/1ns

module cpu8086 #(
`ifdef VERILATOR
    parameter UCODE = "ucode8086.hex"
`else
    parameter UCODE = "rtl/ucode8086.hex"
`endif
) (
    input             clk,
    input             ce,      // CPU clock
    input             reset_n,
    output reg [19:0] addr,    // from T1 to T4
    input      [15:0] din,     // taken at the end of T3
    output reg [15:0] dout,
    output reg  [1:0] be,      // bytes in use, 1 = odd address
    output            rd,      // T2 and T3 of a read, also of a fetch
    output            wr,      // T3 of a write
    output            io,      // with rd or wr: port instead of memory
    output            inta,    // T2 and T3 of an interrupt acknowledge
    output            t1,      // first clock of a bus cycle
    output            t3,
    input             intr,
    input             nmi,

    // for v30_pace
    input             go,          // the next instruction may start
    output            idle,        // nothing to do before go
    output            p_start, p_int, p_pop, p_mrm, p_flush, p_ereq, p_odd,
    output      [7:0] p_byte, p_cl
);

//----------------------------------------------------------------- Global registers and signals

// CAPITALIZED variables like ROME are original ones from Intel documentation
// Lowercase variables are specific to this implementation


// Upper (BIU) register file
reg [15:0] CS = 16'hFFF0;    // segment registers
reg [15:0] DS, ES, SS;       
reg [15:0] IP;               // instruction pointer
reg [15:0] IND, OPR;         // indirect and operand regs for memory access
reg [15:0] IND_pre_update;   // IND after "move" and before "action"
reg [15:0] IND_next;

// Lower (EU) register file
reg [15:0] AX, CX, DX, BX, SP, BP, SI, DI;  // general purpose regs
reg [15:0] F = 16'hF002;      // flags: 15 14 13 12 11 10 9  8  7  6  5  4  3  2  1  0
                             //                    OF DF IF TF SF ZF    AF    PF    CF
reg [15:0] F2;               // new flags from ALU
wire       OF = F[11];
wire       DF = F[10];
wire       SF = F[7];
wire       ZF = F[6];
wire       AF = F[4];
wire       PF = F[2];
wire       CF = F[0];

// ALU signals
reg [15:0] TMPA, TMPB, TMPC; // ALU temp regs
reg  [4:0] ALUOPC;           // operation 110
reg [16:0] SIGMA;            // ALU result
reg [15:0] s_bus;            // source bus
reg        s_bus_rdy;

// Microcode sequencer internal regs and signals
reg [7:0]  IR;               // IR 102: instruction opcode
reg [8:0]  AR;               // AR 112: microcode address prefix
reg [3:0]  CR;               // CR 124: microcode sequence counter
reg [12:0] SR;               // SR 126: microcode saved return address
reg [4:0]  M, M_next;        // M 104: source bus code (r/m or IR[2:0])
reg [4:0]  N, N_next;        // N 106: destination bus code (reg or IR[5:3])
reg [3:0]  X;                // X 108: ALU operation (IR[6:3])
wire       X0 = X[0];     
reg        BPE;              // base prefix enable
reg        BPL;              // base prefix low
reg        BPH;              // base prefix high
reg  [3:0] CNT;              // loop counter for MAXC,NCZ
reg        Z16;              // internal zero flag - NZ tests this for loops
reg        XC;               // extended condition code
     
// Microcode signals     
reg [20:0] uc;               // current 21-bit microcode
wire [8:0] uaddr;            // 9-bit microcode address (512 words)
reg        ROME;             // ROM-enable: `uc` is valid this cycle
wire       stall;            // memory access stalls microcode execution
assign uaddr = uaddr_pack({AR, CR});  // pack 13-bit {AR,CR} into 9 bits

wire [2:0] uc_typ;           // microcode type (LMN)
wire [4:0] uc_s;             // move source location (FGIJH)
wire [4:0] uc_d;             // move destination location (EDCBA)
assign uc_typ = uc[9:7];
assign uc_s = {uc[15:14],uc[12:11],uc[13]};
assign uc_d = {uc[16],uc[17],uc[18],uc[19],uc[20]};
reg [4:0] uc_s_l;

wire       T0 = uc_typ[2:1] == 2'd0;  // short jump
wire       T1 = uc_typ[2:1] == 2'd1;  // ALU operations
wire       T4 = uc_typ == 3'd4;       // bookkeeping
wire       T5 = uc_typ == 3'd5;       // long jump
wire       T6 = uc_typ == 3'd6;       // bus/memory operations
wire       T7 = uc_typ == 3'd7;       // long call
// Short jump
wire       NCZ   = T0 && uc[7:4] == 4'd4;
// ALU operations
wire       LRCY  = T1 && uc[7:3] == 5'b01010;
// Type 4 OPQR
wire       MAXC  = T4 && uc[6:3] == 4'd0;
wire       FLUSH = T4 && uc[6:3] == 4'd1;
wire       CF1   = T4 && uc[6:3] == 4'd2;
wire       CITF  = T4 && uc[6:3] == 4'd3;
wire       RCY   = T4 && uc[6:3] == 4'd4;
wire       CCOF  = T4 && uc[6:3] == 4'd6;
wire       SCOF  = T4 && uc[6:3] == 4'd7;
wire       WAIT  = T4 && uc[6:3] == 4'd8;
// Type 4 STU
// RNI is defined below
wire       WB    = T4 && uc[2:0] == 3'd1;
wire       CORR  = T4 && uc[2:0] == 3'd2;
wire       SUSP  = T4 && uc[2:0] == 3'd3;
wire       RTN   = T4 && uc[2:0] == 3'd4;

// Loader timing signals
wire       FC;               // loader first clock: opcode ready
wire       SC;               // loader second clock: group decode ready
wire       RNI;              // run next instruction
wire       NXT;              // next-to-last micro-instruction
reg        not_halted = 1'b1;// once this becomes 0, microcode execution is disabled

// Instruction decode
// g_* values from: https://static.righto.com/8086/groupRom.html
reg        g_inout;          // in/out instructions
reg        g_modrm_not;      // ModR/M byte exists and performs read/modify/write on its argument.
reg        g_grp345;         // group 3/4/5 opcode
reg        g_prefix;         // instruction prefix
reg        g_2br_not;        // two-byte ROM instruction (similar to out1)
reg        g_alu_top;        // top bit for ALU
reg        g_cond;           // instruction that sets/clears condition code directly
reg        g_axal;           // instruction using AL/AX
reg        g_seg_reg_bits;   // MOV instruction using a segment register
reg        g_d;              // instruction with a `d` bit
reg        g_1bl;            // One-byte logic (1BL) instruction: prefixes, HLT, condition-code instructions.
reg        g_w;              // instruction where bit 0 is byte/word indicator.
reg        g_forcebyte;      // byte operation
reg        g_len1;           // byte operation when bit 1 is set
reg        g_carry, g_carry2;// allows a carry update. 
wire       modrm_present = ~g_2br_not;
reg        g_alu_in_opcode;  // Column 12: an instruction with bits 5-3 specifying the ALU instruction.
reg        ea_uses_bp;       // rm that includes BP uses SS by default; [disp16] (mod==00 && rm==110) uses DS
reg        writes_memory;    // memory destination instruction has to end on a bus ucode (type 6)
reg        cmp_imm_mem;      // CMP or TEST mem,imm: next instruction does not overlap
reg        cmp_mem;          // CMP: result is not written
reg        MOD1;             // jump if 1 byte offset in effective address
reg        L8;               // byte instruction
reg        L8_aux;           // aux L8 for ALU and memory operations
wire       L8_next;  
wire       L8_aux_next;  
reg        F1;               // REP prefix active, and sign in multiplication
reg        F1Z;              // REPZ vs REPNZ (IR[0])

// These are in original 8086 but not currently used in this implementation
// reg        g_imm_move;      // Column 10: immediate move instructions, bit 3 select byte vs word
// reg        g_cmc;           // Column 13: CMC instruction
// reg        g_hlt;           // Column 14: HLT instruction
// reg        g_rep_prefix;    // Column 31: REP prefix
// reg        g_seg_prefix;    // Column 32: segment prefix
// reg        g_lock_prefix;   // Column 33: LOCK prefix
// reg        g_cli;           // Column 34: CLI instruction

// Interrupt
reg        intr_pending;     // INTR with IF set, one clock old
reg        nmi_pending;      // Latched NMI request
reg        nmi_r, nmi_rr;    // NMI synchronizer (edge detection)
wire       interrupt_request = nmi_pending | intr_pending & F[9];
reg        delay_interrupt;  // delay interrupt by one instruction, 
                             // set after prefix / segment register instruction

// Prefetch queue, 6 bytes
reg  [7:0] q_mem [0:7];
reg  [2:0] q_rptr, q_wptr;
reg  [2:0] q_cnt = 3'd0;
wire [7:0] q_bus;
reg        q_suspended;
wire       q_empty;

// Loader
reg [1:0] loader_state = 2'd0;      // patent figure 3 state machine

// Locations
localparam [4:0] LOC_ES  = 5'b00000;    // ES / RA
localparam [4:0] LOC_CS  = 5'b00001;    // CS / RC
localparam [4:0] LOC_SS  = 5'b00010;    // SS / RS
localparam [4:0] LOC_DS  = 5'b00011;    // DS / RD
localparam [4:0] LOC_PC  = 5'b00100;    // PC (IP)
localparam [4:0] LOC_IND = 5'b00101;    // IND (offset)
localparam [4:0] LOC_OPR = 5'b00110;    // OPR (last bus word)

localparam [4:0] LOC_Q = 5'b00111;      // 7
localparam [4:0] LOC_AL = 5'b01000;     // 8
localparam [4:0] LOC_CL = 5'b01001;     // 9
localparam [4:0] LOC_DL = 5'b01010;     // A
localparam [4:0] LOC_BL = 5'b01011;     // B
localparam [4:0] LOC_TMPA = 5'b01100;   // C
localparam [4:0] LOC_TMPB = 5'b01101;   // D
localparam [4:0] LOC_TMPC = 5'b01110;   // E
localparam [4:0] LOC_F = 5'b01111;      // F
localparam [4:0] LOC_AH = 5'b10000;     // 10
localparam [4:0] LOC_CH = 5'b10001;     // 11
localparam [4:0] LOC_DH = 5'b10010;     // 12
localparam [4:0] LOC_BH = 5'b10011;     // 13
localparam [4:0] LOC_M = 5'b10010;      // 12, only in microcode
localparam [4:0] LOC_N = 5'b10011;      // 13, only in microcode
localparam [4:0] LOC_SIGMA = 5'b10100;  // 14
localparam [4:0] LOC_TMPAL = 5'b10100;  // 14, destination
localparam [4:0] LOC_TMPBL = 5'b10101;  // 15, destination
localparam [4:0] LOC_CR    = 5'b10110;  // 16, source
localparam [4:0] LOC_TMPAH = 5'b10110;  // 16, destination
localparam [4:0] LOC_TMPBH = 5'b10111;  // 17, destination
localparam [4:0] LOC_AX = 5'b11000;     // 18
localparam [4:0] LOC_CX = 5'b11001;     // 19
localparam [4:0] LOC_DX = 5'b11010;     // 1A
localparam [4:0] LOC_BX = 5'b11011;     // 1B
localparam [4:0] LOC_SP = 5'b11100;     // 1C
localparam [4:0] LOC_BP = 5'b11101;     // 1D
localparam [4:0] LOC_SI = 5'b11110;     // 1E
localparam [4:0] LOC_DI = 5'b11111;     // 1F
localparam [4:0] LOC_ONES = 5'b10101;   // 15, source
localparam [4:0] LOC_ZERO = 5'b10111;   // 17, source

localparam [4:0] ALU_LRCY = 5'b01010;
localparam [4:0] ALU_RRCY = 5'b01011;
localparam [4:0] ALU_XI = 5'b10001;

//-----------------------------------------------------------------  Bus unit
// tc: 0 = idle, 1..4 = T1..T4. A cycle is prepared for two clocks, which overlap
// with T3 and T4 of the cycle before.
reg  [2:0] tc = 3'd0;
reg        b_eu;           // running cycle belongs to the execution part, else prefetch
reg        b_wr, b_io, b_inta, b_more;
reg        sch, sch_eu;    // second clock of preparing a cycle
reg        eu_req, eu_wr, eu_io, eu_inta, eu_word;
reg [15:0] eu_seg, eu_ofs, eu_data;
reg        eu_busy;        // execution waits for its bus cycle
reg        rni_hold;       // instruction ends with this bus cycle
reg [15:0] b_din;
wire       eu_done = tc == 3'd3 & b_eu & ~b_more;
wire       fetching = tc != 3'd0 & ~b_eu;
wire       want_fetch = ~q_suspended & ({1'b0, q_cnt} + {2'b0, fetching, 1'b0}) <= 4'd4 & ~(ROME & SUSP);

assign rd   = (tc == 3'd2 | tc == 3'd3) & ~(b_eu & (b_wr | b_inta));
assign wr   = tc == 3'd3 & b_eu & b_wr;
assign io   = b_eu & b_io;
assign t1   = tc == 3'd1;
assign t3   = tc == 3'd3;
assign inta = (tc == 3'd2 | tc == 3'd3) & b_eu & b_inta;

always @(posedge clk) if (ce) begin
    if (!reset_n) begin
        tc <= 3'd0; b_eu <= 1'b0; b_wr <= 1'b0; b_io <= 1'b0; b_inta <= 1'b0; b_more <= 1'b0;
        sch <= 1'b0; sch_eu <= 1'b0; eu_req <= 1'b0; eu_busy <= 1'b0;
        CS <= 16'hFFFF; IP <= 16'h0; DS <= 16'h0; ES <= 16'h0; SS <= 16'h0;
    end else begin
        // T-states
        tc <= tc == 3'd0 || tc == 3'd4 ? 3'd0 : tc + 3'd1;
        if (tc == 3'd1) dout <= addr_hi | addr[0] ? {eu_data[7:0], eu_data[15:8]} : eu_data;
        if (tc == 3'd3) begin
            b_din <= din;
            if (b_eu & ~b_wr) begin
                if (addr_hi) OPR[15:8] <= din[7:0];
                else begin OPR[7:0] <= addr[0] ? din[15:8] : din[7:0]; if (&be) OPR[15:8] <= din[15:8]; end
            end
            if (eu_done) eu_busy <= 1'b0;
        end
        // preparing the next cycle
        if (tc == 3'd4 & b_eu & b_more) begin
            tc <= 3'd1; b_more <= 1'b0; addr_hi <= 1'b1; be <= 2'b01;
            addr <= {eu_seg, 4'h0} + {4'h0, eu_ofs + 16'd1};
        end else if ((tc == 3'd0 | tc >= 3'd3) & ~(b_eu & b_more & tc != 3'd0)) begin
            if (sch & ~sch_eu & (eu_req | ROME & (SUSP | T6 & ~stall) | q_suspended))
                sch <= 1'b0;           // prefetch given up
            else if (sch) begin
                sch <= 1'b0;
                tc  <= 3'd1;
                b_eu <= sch_eu; addr_hi <= 1'b0;
                if (sch_eu) begin
                    addr <= {eu_seg, 4'h0} + {4'h0, eu_ofs};
                    b_wr <= eu_wr; b_io <= eu_io; b_inta <= eu_inta; b_more <= eu_word & ~eu_inta & eu_ofs[0];
                    be <= eu_ofs[0] ? 2'b10 : {eu_word, 1'b1};
                    eu_req <= 1'b0;
                end else begin
                    addr <= {CS, 4'h0} + {4'h0, tc == 3'd4 & ~b_eu ? ip_next : IP};
                    be <= {1'b1, ~(IP[0] & ~(tc == 3'd4 & ~b_eu))};
                end
            end else if ((eu_req | want_fetch) & tc != 3'd4) begin
                sch <= 1'b1; sch_eu <= eu_req;
            end
        end
        if (tc == 3'd4 & ~b_eu) IP <= ip_next;

        // request of the execution part (type 6)
        if (ROME & ~stall & T6) begin
            eu_req  <= 1'b1;
            eu_busy <= 1'b1;
            eu_wr   <= uc[6];
            eu_inta <= uc[5];
            eu_io   <= uc[3:2] == 2'b01 & g_inout;
            eu_word <= ~L8_aux;
            eu_ofs  <= IND_pre_update;
            case (uc[3:2])
            2'b00: eu_seg <= ES;
            2'b01: eu_seg <= 16'h0;
            2'b10: eu_seg <= SS;
            2'b11: eu_seg <= BPE ? seg_from_code({BPH, BPL}) : (ea_uses_bp ? SS : DS);
            endcase
            eu_data <= uc_d == LOC_OPR || uc_d == LOC_M && M == LOC_OPR || uc_d == LOC_N && N == LOC_OPR ? s_bus : OPR;
        end
        if (ROME & ~stall) begin
            if (CORR) IP <= IP - {13'h0, q_cnt};
            if (uc_d == LOC_M && M == LOC_PC || uc_d == LOC_N && N == LOC_PC || uc_d == LOC_PC)
                IP <= s_bus;
        end
    end

    // write to registers
    if (SC) begin
        TMPA <= 16'h0;
        TMPB <= 16'h0;
    end
    if (ROME & ~stall) begin
        if (uc_d == LOC_M)
            write_loc(M, s_bus);
        else if (uc_d == LOC_N)
            write_loc(N, s_bus);
        else
            write_loc(uc_d, s_bus);
        IND <= IND_next;
    end
end
reg addr_hi;               // second byte of a word at an odd address
wire [15:0] ip_next = IP[0] ? IP + 16'd1 : IP + 16'd2;

// Select default segment for data cycles: DS unless BP participates, then SS;
// Segment override prefix (BPE/BPH/BPL) supersedes the default.
function automatic [15:0] seg_from_code(input [1:0] code);
    case (code)
    2'b00: seg_from_code = CS; 
    2'b01: seg_from_code = DS; 
    2'b10: seg_from_code = SS; 
    default: seg_from_code = ES;
    endcase
endfunction

//-----------------------------------------------------------------  Prefetch queue
// Bit instructions of the V30: 0F 18+2n modrm [disp] number. They are turned into TEST, AND, OR or XOR with a
// constant while they leave the queue; the 0F becomes a LOCK prefix. Flags change, on the V30 only TEST1 does that.
wire [7:0] q_raw = q_mem[q_rptr];
reg  [2:0] x_st = 3'd0;                 // 1 second byte, 2 ModR/M, 3 the rest, 4 ModR/M of a shift, 5 its count
// Shifts by a constant of the 80186, C0 and C1, registers only: they become shifts by CL, and the count
// that follows is taken from the queue and used in the place of CL.
reg        sh_imm = 1'b0;
reg  [7:0] sh_cnt;
wire       sh_pop = x_st == 3'd5 & q_cnt != 3'd0 & ~(ROME & FLUSH);
wire       sh_wait = ROME & x_st == 3'd5 & (uc_s == LOC_CL | uc_s == LOC_CX);
reg  [1:0] x_op, x_nd;
reg  [7:0] x_out;
assign q_bus = x_out;
always @* begin
    x_out = q_raw;
    case (x_st)
    3'd0: if (FC & q_raw == 8'h0F) x_out = 8'hF0; else if (FC & q_raw[7:1] == 7'b1100000) x_out = {7'b1101001, q_raw[0]};
    3'd1: x_out = q_raw[2:1] == 2'd0 ? 8'hF6 : 8'h80;
    3'd2: x_out[5:3] = x_op == 2'd0 ? 3'd0 : x_op == 2'd1 ? 3'd4 : x_op == 2'd2 ? 3'd1 : 3'd6;
    3'd3: if (x_nd == 0) x_out = (8'd1 << q_raw[2:0]) ^ {8{x_op == 2'd1}};
    default: ;
    endcase
end
always @(posedge clk) if (ce) begin
    if (FC) sh_imm <= q_pop & x_st == 3'd0 & q_raw[7:1] == 7'b1100000;
    if (!reset_n) begin x_st <= 3'd0; sh_imm <= 1'b0; end
    else if (sh_pop) begin sh_cnt <= q_raw; x_st <= 3'd0; end
    else if (q_pop) case (x_st)
        3'd0: if (FC & q_raw == 8'h0F) x_st <= 3'd1; else if (FC & q_raw[7:1] == 7'b1100000) x_st <= 3'd4;
        3'd4: x_st <= 3'd5;
        3'd1: begin x_op <= q_raw[2:1]; x_st <= 3'd2; end
        3'd2: begin x_nd <= q_raw[7:6] == 2'b01 ? 2'd1 : (q_raw[7:6] == 2'b10 || q_raw[7:6] == 0 && q_raw[2:0] == 3'd6) ? 2'd2 : 2'd0; x_st <= 3'd3; end
        3'd3: if (x_nd == 0) x_st <= 3'd0; else x_nd <= x_nd - 2'd1;
        default: ;
    endcase
end

assign     q_empty = q_cnt == 3'd0 | (ROME & FLUSH);
wire       q_push  = tc == 3'd4 & ~b_eu;
reg        corr_2nd;                    // CORR takes two clocks
always @(posedge clk) if (ce) begin corr_2nd <= ROME & CORR & ~corr_2nd; end
wire       q_pop   = ~q_empty & (FC & ~take_int |              // opcode
                     ROME & uc_s == LOC_Q & ~stall |           // source is Q
                     SC & ~g_1bl & modrm_present);             // ModR/M

always @(posedge clk) if (ce) begin
    if (!reset_n) begin
        q_rptr <= 0; q_wptr <= 0; q_cnt <= 0; q_suspended <= 0;
    end else begin
        if (q_pop | sh_pop) q_rptr <= q_rptr + 3'd1;
        if (q_push) begin
            q_mem[q_wptr] <= IP[0] ? b_din[15:8] : b_din[7:0];
            if (~IP[0]) q_mem[q_wptr + 3'd1] <= b_din[15:8];
            q_wptr <= q_wptr + (IP[0] ? 3'd1 : 3'd2);
        end
        q_cnt <= q_cnt + (q_push ? IP[0] ? 3'd1 : 3'd2 : 3'd0) - {2'b0, q_pop | sh_pop};
        if (ROME & SUSP) q_suspended <= 1'b1;
        if (ROME & ~stall & FLUSH) begin
            q_suspended <= 1'b0;
            q_rptr <= 0; q_wptr <= 0; q_cnt <= 0;
        end
    end
end

//----------------------------------------------------------------- Loader
// Loader generates timing signals for the microcode sequencer:
// FC: when Q ready, load 1st byte into IR, uaddr(AR and CR), start group decode
// SC: group signals ready, Q ready if 2BR, loading first microcode, set microcode_active=1
// SC+1: microcode out, start execution, load uaddr_next
// SC+2: first microcode done, start executing 2nd microcode 

wire EXEC = loader_state[1];        // sequencer has control
reg RNI_null;  // WB nulls next uinstruction's RNI if EA refers to memory
// RNI and NXT as generated by ROM-OUT 144 to LOADER 130
assign RNI = rni_hold & eu_done |                    // letter Q when Typ=6: with the end of the bus cycle
             ROME & ~RNI_null & ~stall & T4 & uc[2:0] == 3'b000 & ~writes_memory;   // STU=0 when Typ=4
assign NXT = ROME & (T1 & uc[0] | WB & (M != LOC_OPR | cmp_mem) | T4 & uc[2:0] == 3'd5) & ~stall & ~writes_memory & ~(cmp_imm_mem & T1);
wire   W_RNI = ROME & ~stall & T6 & uc[4];
wire   take_int = interrupt_request & ~delay_interrupt;
wire uc_f = uc[10] == 1'b1;

always @(posedge clk) if (ce) begin
    if (EXEC & ~stall) begin
        RNI_null <= 1'b0;
        if (WB & M == LOC_OPR & ~cmp_mem) RNI_null <= 1'b1;
    end
end

// First Clock: ready to read the first byte of the instruction from Q
assign FC = (loader_state == 2'd0 | loader_state == 2'd2 & (NXT | RNI)) & (~q_empty & not_halted | take_int) & go;
// Second Clock: group decode is ready, ready to read the 2nd byte for 2BR instructions
//               or start microcode execution for 1-byte instructions
assign SC = (loader_state == 2'd1 | loader_state == 2'd3) & (g_2br_not | ~q_empty);

assign p_start = FC & ~take_int, p_int = FC & take_int, p_pop = q_pop, p_mrm = SC & ~g_1bl & modrm_present;
assign p_flush = ROME & ~stall & FLUSH, p_ereq = ROME & ~stall & T6, p_odd = ~L8_aux & IND_pre_update[0];
assign p_byte = q_raw, p_cl = CX[7:0];
assign idle = loader_state == 2'd0 & ~ROME & tc == 3'd0 & ~sch & ~eu_req & ~eu_busy & ~want_fetch;

// translation ROM signals
wire t_mem = SC;
wire [4:0] t_mode_rm = t_mem ? {q_bus[7:6], q_bus[2:0]} :  // modrm: {mode[1:0], rm[2:0]}
                               {uc_typ[1], uc[3:0]};    // jump/call: {is_call, dest[3:0]}
reg t_disp_not_r;
wire t_disp_not = SC ? ~(q_bus[7] ^ q_bus[6]) : t_disp_not_r;  // mode=00 or 11
always @(posedge clk) if (ce) t_disp_not_r <= t_disp_not;
wire t_mem_read_not = g_modrm_not;  // ModR/M byte exists and performs read/modify/write on its argument.
// translation ROM output: goes to {AR, CR} for modrm and jump/call
wire [12:0] t_out = translate(t_mem, t_mode_rm, t_disp_not, t_mem_read_not);  

// Loader state machine
always @(posedge clk) if (ce) begin
    if (!reset_n) begin
        loader_state <= 2'd0;
    end else begin
        case (loader_state) 
        2'd0: if (FC)                loader_state <= 2'd1;
        2'd1: if (g_1bl)             loader_state <= 2'd0;
              else if (SC)           loader_state <= 2'd2;
        2'd2: if (FC & RNI)          loader_state <= 2'd1;
              else if (~FC & RNI)    loader_state <= 2'd0;
              else if (FC & NXT)     loader_state <= 2'd3;
        2'd3: if (SC & ~g_1bl)       loader_state <= 2'd2;
              else if (~SC)          loader_state <= 2'd1;
              else if (g_1bl)        loader_state <= 2'd0;
        endcase
    end
end

//----------------------------------------------------------------- Microcode sequencer

reg [23:0] ucode_rom [0:511];
initial begin
    $readmemh(UCODE, ucode_rom);
end

assign stall = sh_wait | (ROME & q_empty & (EXEC & uc_s == LOC_Q)) | eu_busy | (ROME & SUSP & fetching & tc != 3'd4) | (ROME & CORR & ~corr_2nd);
assign L8_next = g_w & ~IR[0] | g_len1 & IR[1] | g_forcebyte | IR[7:3] == 5'b1011_0;    // byte instruction
assign L8_aux_next = (g_w & ~IR[0] | g_forcebyte | IR[7:3] == 5'b1011_0);
always @(posedge clk) if (ce) begin
    if (SC) begin 
        L8 <= L8_next; 
        L8_aux <= L8_aux_next; 
    end
    if (ROME & ~stall & AR[8:5] == 4'b1000)   // INTR routine needs word operation
        L8_aux <= 1'b0;
end

// Microcode sequencing is a 3-stage pipeline:
// Stage 0 (FC): opcode (q_bus) -> u-addr ({AR,CR}). Once per instruction.
// Stage 1 (SC | loader_state[1] & ~stall): u-addr -> microcode, CR++, set ROME=1
// Stage 2 (ROME & ~stall): execute microcode
//  - if jump, ROME=0 and load new u-addr
always @(posedge clk) if (ce) begin
    if (!reset_n) begin
        ROME <= 1'b0;
        not_halted <= 1'b1;
        rni_hold <= 1'b0;
    end else begin
        if (~stall | SC)
            uc <= ucode_rom[uaddr][20:0];

        // Advance CR and set ROME
        ROME <= stall ? ROME : 1'b0;
        if (EXEC & ~RNI & ~stall & ~W_RNI & ~rni_hold) begin  // normal execution
            ROME <= not_halted;        
            CR <= CR + 4'b1;
        end

        if (W_RNI) rni_hold <= 1'b1;
        else if (eu_done) rni_hold <= 1'b0;

        // First cycle: load new instruction
        if (FC) begin                           
            if (take_int) begin
                not_halted <= 1'b1;
                // On interrupt, go to 1r0000000.00ab 
                // ab: 00 (trap), 01 (NMI), 10 (INTR)
                {AR, CR} <= {9'b1_0000_0000, 2'b00, nmi_pending ? 2'b01 : 2'b10};  // INTR microcode address
                IR <= 8'hCD;          // INT n

                // Block normal group decode
                {g_carry, g_len1, g_forcebyte, g_w, g_1bl, g_d,
                 g_seg_reg_bits, g_axal, g_cond, g_alu_top,
                 g_2br_not, g_prefix, g_grp345, g_modrm_not, g_inout} <= 15'b0;
                g_2br_not <= 1'b1;        // block 2nd byte
                g_alu_in_opcode <= 1'b0;
                M_next <= 3'b0;
                N_next <= 3'b0;
            end else begin
                // Set microcode entry address
                {AR, CR} <= {q_bus, 4'b0};
                IR <= q_bus;

                // group decode
                {g_carry, g_len1, g_forcebyte, g_w, g_1bl, g_d, g_seg_reg_bits, g_axal, g_cond, g_alu_top,
                 g_2br_not, g_prefix, g_grp345, g_modrm_not, g_inout} <= group_decode(q_bus);
                // non-group instructions
                g_alu_in_opcode <= ~(q_bus[7:4] == 4'hF & q_bus[2:1] == 2'b11 |   // group345
                                     q_bus[3:2] == 2'b0 & (q_bus[7:4] == 4'h8 | q_bus[7:4] == 4'hD)); // group 1 and 2

                // Store M/N for decode in SC and later
                M_next <= q_bus[2:0];               // M_next so NXT does not overwrite M
                N_next <= q_bus[5:3];
            end
        end
        // Second cycle: group decode complete
        if (SC & IR == 8'hF4) not_halted <= 1'b0; // handle HLT
        if (SC & ~g_1bl) begin                  // Second Cycle
            ROME <= not_halted;
            CR <= CR + 4'b1;
            writes_memory <= 1'b0;
            // Capture ModR/M now
            if (modrm_present) begin
                automatic reg [4:0] M_expand, N_expand;
                automatic reg [8:0] AR_updated;   // Instruction start AR including GRP345
                // more decoding
                writes_memory <= 
                     q_bus[7:6] != 2'b11 & 
                     (g_d & ~IR[1] |          // ALU Eb/Ev and MOV Eb/Ev
                     IR[7:2] == 6'b1000_00 |  // GRP1
                     ~g_2br_not & IR[7:6] == 2'b11 & g_w // C6h,C7h,GRP2,GRP3a,GRP3b,GRP4,GRP5
                     );                     
                if (IR[7:1] == 7'b1111_011 && q_bus[5:4] != 2'b01) writes_memory <= 1'b0; // TEST/MUL/DIV in GRP3a/b, no memory write
                if (IR == 8'hFF && q_bus[5:4] == 2'b10) writes_memory <= 1'b0; // JMP FAR rm
                if (IR[7:6] == 2'b00 && IR[5:3] == 3'd7 || IR[7:2] == 6'b1000_00 && q_bus[5:3] == 3'd7) writes_memory <= 1'b0; // CMP
                cmp_imm_mem <= (IR[7:2] == 6'b1000_00 && q_bus[5:3] == 3'd7 || IR[7:1] == 7'b1111_011 && q_bus[5:3] == 3'd0) && q_bus[7:6] != 2'b11;
                cmp_mem <= IR[7:6] == 2'b00 && IR[5:3] == 3'd7 || IR[7:2] == 6'b1000_00 && q_bus[5:3] == 3'd7;
                ea_uses_bp <= (q_bus[7:6] != 2'b11) &
                                (q_bus[2:0] == 3'b010 | q_bus[2:0] == 3'b011 |
                                (q_bus[2:0] == 3'b110 & q_bus[7:6] != 2'b00));
                MOD1 <= q_bus[6];

                // Map REG field to N
                // This does not use L8_next because https://www.righto.com/2023/07/undocumented-8086-instructions.html:
                // "However, the register operations use only bit 0 to select a byte or word transfer."
                if (g_seg_reg_bits)
                    N_expand = {3'b0, q_bus[4:3]};
                else
                    N_expand = gpr_bus_code(q_bus[5:3], ~L8_aux_next, 1'b0);  // normal case

                // Update instruction start address for Group 3-5
                AR_updated = AR;
                if (SC & g_grp345) begin  // GRP3 -> F0h-F7h, GRP4,GRP5 -> F8h-FFh
                    AR_updated[2:0] = q_bus[5:3];
                    AR_updated[8] = IR[0];// MSB of AR should be IR[0] for group 3-5.
                    CR <= 4'b0;      
                    ROME <= 1'b0;         // bubble as AR is changed
                end

                // For register-only addressing (mod==11), map r/m to M directly
                if (q_bus[7:6] == 2'b11) begin
                    M_expand = gpr_bus_code(q_bus[2:0], ~L8_aux_next, 1'b0);
                    AR <= AR_updated;     // start directly from instruction start address
                end else begin
                    // Jump to EA microcode via translate() and save instruction start address
                    {AR, CR} <= t_out;    // EA microcode address
                    SR       <= {AR_updated, 4'b0}; // Save instruction start address
                    M_expand =  LOC_OPR;  // M is OPR for memory addressing
                    ROME     <= 1'b0;     // bubble like a microcode jump
                end

                if (g_d & IR[1]) begin  // swap M and N for instruction with d bit
                    M <= N_expand;
                    N <= M_expand;
                end else begin          // normal case
                    M <= M_expand;
                    N <= N_expand;
                end
            end else begin
                // No ModR/M: decode M and R from opcode fields
                M <= gpr_bus_code(M_next[2:0], ~L8_aux_next, g_axal); // decode M into 5-bit location code
                if (IR[7:5] == 3'b0 && IR[2:1] == 2'b11)    // PUSH/POP seg
                    N <= {3'b0, N_next[1:0]};       // N is segment register
                else
                    N <= gpr_bus_code(N_next[2:0], ~L8_aux_next, g_axal); // normal case
                ea_uses_bp <= 1'b0;
            end
        end
        // Branches
        if (ROME & ~stall) begin
            automatic reg taken;
            // Microcode execution: deal with jumps
            taken = 1'b0;
            if (T0 | T5 | T7) begin
                casez (uc[9:4])
                /// Both long and short jumps
                6'b??1_000: taken = 1'b1;  // UNC
                6'b??1_010: taken = ~Z16;  // NZ tests Z16
                6'b??1_011: taken = X0;    // X0
                6'b??1_100: taken = ~CF;   // NCY
                6'b??1_101: taken = F1;    // F1 flag is active
                6'b??1_110: taken = nmi_pending | intr & F[9];  // INT
                6'b??1_111: taken = XC;    // XC
                /// short jump only
                6'b000_000: taken = ZF ^ F1Z; // F1ZZ
                6'b000_001: taken = MOD1; 
                6'b000_010: taken = L8;   // L8: byte instruction or B0-B7
                6'b000_011: taken = ZF;   // Z
                6'b000_100: taken = CNT != 4'd0; // NCZ, Not Counter Zero
                // 6'b??1_101: // TEST pin
                6'b000_110: taken = OF;   // OF
                6'b000_111: taken = CF;   // CY
                6'b001_001: taken = ~F1;  // NF1: F1 flag is not active
                default: taken = 1'b0;
                endcase
                if (taken) begin
                    ROME <= 1'b0;    // one-cycle bubble as next ucode is useless
                    if (uc_typ[2]) begin  // far jump/call
                        {AR, CR} <= t_out;
                        if (uc_typ[1:0] == 2'b11) begin  // call - save return address
                            SR <= {AR, CR};
                        end
                    end else begin         // near jump/call
                        CR <= uc[3:0];
                    end
                end
            end
            // Type 6: bus ops, pause ucode
            // if (uc_typ == 3'd6) ROME <= 1'b0;
            // Type 4: bookkeeping operations
            if (RTN) begin      // Return to saved micro-address (used by EALOAD/EADONE)
                {AR, CR} <= SR;
                ROME <= 1'b0;
            end
        end
    end
end

// prefix handling
always @(posedge clk) if (ce) begin
    if (!reset_n) begin
        BPE <= 1'b0;
        BPL <= 1'b0;
        BPH <= 1'b0;
    end else if (SC) begin
        if (g_prefix & ~IR[7]) begin
            BPE <= 1'b1;
            case ({IR[4:3]})
            2'b00: {BPH,BPL} <= 2'b11;  // 26: ES
            2'b01: {BPH,BPL} <= 2'b00;  // 2E: CS
            2'b10: {BPH,BPL} <= 2'b10;  // 36: SS
            2'b11: {BPH,BPL} <= 2'b01;  // 3E: DS
            endcase
        end else if (RNI | g_1bl & ~g_prefix)
            BPE <= 1'b0;
    end else if (RNI) begin
        BPE <= 1'b0;
        BPL <= 1'b0;
        BPH <= 1'b0;
    end
end

// Extended Condition Codes
always @* begin
    case (IR[3:1])
    3'h0: XC = OF;
    3'h1: XC = CF; 
    3'h2: XC = ZF;  
    3'h3: XC = CF | ZF;
    3'h4: XC = SF; 
    3'h5: XC = PF; 
    3'h6: XC = SF ^ OF;
    default: XC = (SF ^ OF) | ZF;
    endcase
    if (IR[0]) XC = ~XC;
end

// Interrupt delay (8086 interrupt bug)
always @(posedge clk) if (ce) begin
    if (SC & (g_prefix | 
              IR[7:5] == 8'h17 |     // POP SS         
              g_seg_reg_bits         // MOV sr,xxx
        )) delay_interrupt <= 1'b1;
    if (FC) delay_interrupt <= 1'b0; // clear delay after next instruction
end

//----------------------------------------------------------------- External Interrupt

// Sample external interrupts at instruction completion
always @(posedge clk) if (ce) begin
    if (~reset_n) begin
        intr_pending <= 1'b0;
        nmi_pending <= 1'b0;
        nmi_r <= 1'b0;
        nmi_rr <= 1'b0;
    end else begin
        // NMI synchronizer and edge detection
        nmi_r <= nmi;
        nmi_rr <= nmi_r;
        // NMI has priority and cannot be masked
        if (nmi_r & ~nmi_rr) begin
            nmi_pending <= 1'b1;
        end

        intr_pending <= intr & F[9];

        // Clear pending flags when interrupt is serviced
        if (FC & take_int) begin
            if (nmi_pending) nmi_pending <= 1'b0;
            else if (intr_pending) intr_pending <= 1'b0;
        end
    end
end

//----------------------------------------------------------------- Internal FFs

// Flag updates
always @(posedge clk) if (ce) begin
    if (ROME & ~stall) begin
        if (uc_f) F <= F2;  // update flags from ALU
        if (s_bus_rdy && uc_d == LOC_F) begin // setting F from s_bus
            F <= s_bus;
            // POPF sets fixed values for F[15:12], F[5], F[3], F[1]
            F[5] <= 1'b0; F[3] <= 1'b0; F[1] <= 1'b1;   
            F[15:12] <= 4'hF;    // undefined bits differ in tests
        end
        if (CF1) F1 <= ~F1;      // Invert F1 flag
        if (RCY) F[0] <= 1'b0;   // Reset carry
        if (CCOF) begin          // Clear carry and overflow
            F[11] <= 1'b0;
            F[0] <= 1'b0;
        end
        if (SCOF) begin          // Set carry and overflow
            F[11] <= 1'b1;
            F[0] <= 1'b1;
        end
        if (CITF) begin          // Clear interrupt and trap flags
            F[8] <= 1'b0;
            F[9] <= 1'b0;
        end
        if ((ALUOPC == ALU_LRCY || ALUOPC == ALU_RRCY) && uc_s == LOC_SIGMA) begin 
            F[0] <= F2[0];      // LRCY/RRCY updates CF when SIGMA is source. used in CORD
        end
    end
    if (SC & g_1bl) begin  // 1-byte logic instructions
        case (IR[3:0])
        4'h5: F[0] <= ~F[0];  // CMC
        4'h8: F[0] <= 1'b0;   // CLC
        4'h9: F[0] <= 1'b1;   // STC
        4'hA: F[9] <= 1'b0;   // CLI
        4'hB: F[9] <= 1'b1;   // STI
        4'hC: F[10] <= 1'b0;  // CLD
        4'hD: F[10] <= 1'b1;  // STD
        default: ;
        endcase
    end
    // Prefix flags
    if (SC) begin
        if (g_prefix & IR[7]) F1 <= 1'b1;          // REP/REPZ/REPE active
        if (IR[7:6] == 2'b11) F1Z <= IR[0];        // REPNZ/REPZ/LOOPNZ/LOOPZ active
    end
    if (SC ? g_1bl & ~g_prefix | RNI & ~(g_prefix & IR[7]) : RNI) begin
        F1 <= 1'b0;
    end
end

// Loop counter
always @(posedge clk) if (ce) begin
    if (ROME & ~stall) begin
        if (MAXC) CNT <= L8 ? 4'h7 : 4'hF;
        if (NCZ) CNT <= CNT - 4'b1;
    end
end

// Internal condition flags
always @(posedge clk) if (ce) begin
    if (ROME & ~stall) begin
        // NZ tests Z16. Z16 is updated when SIGMA is referenced as a move source.
        // So to update Z16 only, one uses "SIGMA -> no dest" in microcode.
        if (uc_s == LOC_SIGMA) Z16 <= SIGMA[15:0] == 16'd0;
    end
end

//----------------------------------------------------------------- ALU
// ALU operations
reg [1:0] alu_src;
always @(posedge clk) if (ce) begin
    if (!reset_n) begin
    end else begin
        if (FC) begin
            X <= q_bus[6:3];
        end
        if (SC & ~g_alu_in_opcode) begin
            if ((IR == 8'hF6 || IR == 8'hF7) && q_bus[5:3] == 3'b000)
                X[2:0] <= 3'b100;         // Force AND for TEST in GRP3
            else
                X[2:0] <= q_bus[5:3];     // overwrite X[5:3] with modrm[5:3] for GRP instructions
        end
        if (SC) begin  // for EA address calculation
            ALUOPC <= 5'b0;
            alu_src <= 2'b0;  // TMPA
        end
        if (ROME & uc_typ[2:1] == 2'b01) begin
            ALUOPC <= uc[7:3] == ALU_XI ? {g_alu_top, X} : uc[7:3];
            alu_src <= uc[2:1];
        end
    end
end

alu8086 alu (
    .op(ALUOPC),
    .src(alu_src == 2'b00 ? TMPA : alu_src == 2'b01 ? TMPB : TMPC),
    .dst(TMPB),
    .is_byte(L8_aux),
    .flags(F),
    .update_carry(g_carry2),
    .result(SIGMA[15:0]),
    .flags_out(F2)
);

always @(posedge clk) if (ce) begin
    if (SC) g_carry2 <= g_carry;       // late version of g_carry: updated *after* SC
end

//----------------------------------------------------------------- S bus read
// Upper register location codes (explicit names for readability when used as destinations)

always @(*) begin
    s_bus_rdy = 1'b1;
    case (uc_s)
    LOC_M:    s_bus = read_loc(M);           // use M’s current location code
    LOC_N:    s_bus = read_loc(N);           // use N’s current location code (REG field)
    LOC_Q: begin
        s_bus     = read_loc(LOC_Q);
        s_bus_rdy = !q_empty;
    end
    // the count, asked for by name; CX as the operand goes through M
    LOC_CL, LOC_CX: begin s_bus = read_loc(uc_s); if (sh_imm) s_bus[7:0] = sh_cnt; end
    default:  s_bus = read_loc(uc_s);
    endcase
end

function automatic [15:0] read_loc(input [4:0] loc);
    begin
        case (loc)
        // Upper registers (EDCBA = 00000..00110)
        LOC_ES:   read_loc = ES;                // RA (ES)
        LOC_CS:   read_loc = CS;                // RC (CS)
        LOC_SS:   read_loc = SS;                // RS (SS)
        LOC_DS:   read_loc = DS;                // RD (DS)
        LOC_PC:   read_loc = IP;                // PC (IP)
        LOC_IND:  read_loc = IND;               // IND
        LOC_OPR:  read_loc = OPR;               // OPR
        LOC_AL:   read_loc = {8'h00, AX[7:0]};  // AL as 16-bit
        LOC_AH:   read_loc = {8'h00, AX[15:8]}; // AH as 16-bit
        LOC_CL:   read_loc = {8'h00, CX[7:0]};  // CL as 16-bit
        LOC_CH:   read_loc = {8'h00, CX[15:8]}; // CH as 16-bit
        LOC_DL:   read_loc = {8'h00, DX[7:0]};  // DL as 16-bit
        LOC_DH:   read_loc = {8'h00, DX[15:8]}; // DH as 16-bit
        LOC_BL:   read_loc = {8'h00, BX[7:0]};  // BL as 16-bit
        LOC_BH:   read_loc = {8'h00, BX[15:8]}; // BH as 16-bit
        LOC_F:    read_loc = F;                 // F
        LOC_CR:   read_loc = CR;                // CR
        LOC_AX:   read_loc = AX;                // AX
        LOC_CX:   read_loc = CX;                // CX
        LOC_DX:   read_loc = DX;                // DX
        LOC_BX:   read_loc = BX;                // BX
        LOC_SP:   read_loc = SP;                // SP
        LOC_BP:   read_loc = BP;                // BP
        LOC_SI:   read_loc = SI;                // SI / IJ
        LOC_DI:   read_loc = DI;                // DI / IK
        LOC_TMPA: read_loc = TMPA;              // TMPA
        LOC_TMPB: read_loc = TMPB;              // TMPB
        LOC_TMPC: read_loc = TMPC;              // TMPC
        LOC_ONES: read_loc = 16'hFFFF;          // ONES
        LOC_ZERO: read_loc = 16'h0000;          // ZERO
        LOC_Q:    read_loc = {8'h00, q_bus};    // Q as 16-bit
        LOC_SIGMA:read_loc = SIGMA[15:0];       // SIGMA
        default:  read_loc = 16'hXXXX;
        endcase
    end
endfunction

//-----------------------------------------------------------------  D bus write
task automatic write_loc(input [4:0] loc, input [15:0] value);
    begin
        case (loc)
        // Upper registers (EDCBA = 00000..00110)
        LOC_ES:    ES <= value;                   // ES
        LOC_CS:    CS <= value;                   // CS
        LOC_SS:    SS <= value;                   // SS
        LOC_DS:    DS <= value;                   // DS
        // LOC_PC:    IP <= value;                   // PC (IP)
        LOC_OPR:   OPR <= value;                  // OPR (last bus word)
        LOC_AX:    AX <= value;                   // AX
        LOC_CX:    CX <= value;                   // CX
        LOC_DX:    DX <= value;                   // DX
        LOC_BX:    BX <= value;                   // BX
        LOC_SP:    SP <= value;                   // SP
        LOC_BP:    BP <= value;                   // BP
        LOC_SI:    SI <= value;                   // SI
        LOC_DI:    DI <= value;                   // DI
        LOC_AL:    AX[7:0]  <= value[7:0];        // AL
        LOC_CL:    CX[7:0]  <= value[7:0];        // CL
        LOC_DL:    DX[7:0]  <= value[7:0];        // DL
        LOC_BL:    BX[7:0]  <= value[7:0];        // BL
        LOC_AH:    AX[15:8] <= value[7:0];        // AH
        LOC_CH:    CX[15:8] <= value[7:0];        // CH
        LOC_DH:    DX[15:8] <= value[7:0];        // DH
        LOC_BH:    BX[15:8] <= value[7:0];        // BH
        LOC_TMPA:  TMPA <= value;
        LOC_TMPB:  TMPB <= value;
        LOC_TMPC:  TMPC <= value;
        LOC_TMPAL: TMPA[7:0] <= value[7:0];
        LOC_TMPBL: TMPB <= {{8{value[7]}}, value[7:0]};    // sign-extend (needed by [i] @1de)
        LOC_TMPAH: TMPA[15:8] <= value[7:0];
        LOC_TMPBH: TMPB[15:8] <= value[7:0];
        // LOC_IND: // IND is updated separately
        // LOC_F:   // F is updated separately
        default: ;
        endcase
    end
endtask

// IND update logic
always @* begin
    IND_pre_update = IND;
    if (uc_d == LOC_IND || uc_d == LOC_M && M == LOC_IND || uc_d == LOC_N && N == LOC_IND) begin
        IND_pre_update = s_bus;
    end
    // Post update to IND
    IND_next = IND_pre_update;
    if (uc_typ == 3'd6) case (uc[1:0])
    2'b00: IND_next = IND_pre_update + 16'h2;  // P2
    2'b01: begin                               // BL
        if (DF) begin
            IND_next = L8_aux ? IND_pre_update - 16'h1 : IND_pre_update - 16'h2;  
        end else begin
            IND_next = L8_aux ? IND_pre_update + 16'h1 : IND_pre_update + 16'h2;  
        end
    end
    2'b10: IND_next = IND_pre_update - 16'h2;  // M2
    default: ;        // P0
    endcase
end


//----------------------------------------------------------------- Helper functions

// the group decode ROM: https://static.righto.com/8086/groupRom.html
function automatic [14:0] group_decode(input [7:0] ir);
    group_decode[0] = ir[7:4] == 4'hE & ir[2];                     // IN/OUT
    group_decode[1] = ir[7:6] == 2'h0 & ir[2] |
                      ir[7:6] == 2'h1 |
                      ir[7:4] == 4'h8 & (ir[3:1] == 3'h4 | ir[3:1] == 3'h6 | ir[3:0] == 4'hF) |
                      ir[7:4] == 4'h9 | ir[7:5] == 3'h5 | 
                      ir[7:4] == 4'hC & ir[3:1] == 2'h3 |
                      ir[7:4] == 4'hE & ir[2] |
                      ir[7:4] == 4'hF & ir[2:1] != 2'h3;           // mod/rm w/read
    group_decode[2] = ir[7:4] == 4'hF & ir[2:1] == 2'h3;           // group 3/4/5 opcode
    group_decode[3] = ir[7:5] == 3'h1 & ir[2:0] == 3'h6 | 
                      ir[7:4] == 4'hF & ir[3:2] == 2'h0;           // prefix
    group_decode[4] = ir[7:6] == 2'h0 & ir[2] |
                      ir[7:6] == 2'h1 |
                      ir[7:4] == 4'h9 | ir[7:5] == 3'h5 |
                      ir[7:4] == 4'hC & ir[3:2] != 2'h1 |
                      ir[7:4] == 4'hD & ir[3:2] == 2'h1 |
                      ir[7:4] == 4'hE |
                      ir[7:4] == 4'hF & ir[2:1] != 2'h3;           // 2BR (2 Byte Rom)
    group_decode[5] = ~(ir[7:6] == 2'h0 & (~ir[2] | ir[2:1] == 2'h2) | 
                      ir[7:4] == 4'h8 & ~ir[3] |
                      ir[7:4] == 4'hD & ir[3:2] == 2'h0);          // special ALU op
    group_decode[6] = ir[7:4] == 4'hF & ir[3] & ir[2:1] != 2'h3;   // cond-code
    group_decode[7] = ir[7:6] == 2'h0 & ir[2:1] == 2'h2 |
                      ir[7:4] == 4'hA |
                      ir[7:4] == 4'hE & ir[2];                     // AX/AL reg
    group_decode[8] = ir[7:4] == 4'h8 & ir[3:2] == 2'h3 & ~ir[0];  // seg reg bits
    group_decode[9] = ir[7:6] == 2'h0 & ~ir[2] |
                      ir[7:4] == 4'h8 & (ir[3:2] == 2'h2 | ir[3:2] == 2'h3 & ~ir[0]); // d bit
    group_decode[10] = ir[7:5] == 3'h1 & ir[2:0] == 3'h6 | 
                       ir[7:4] == 4'hF & ir[2:1] != 2'h3;          // 1BL (one byte logic)
    group_decode[11] = ir[7:6] == 2'h0 & ir[2:1] != 2'h3 |
                       ir[7:4] == 4'h8 & ir[3:2] != 2'h3 |
                       ir[7:4] == 4'hA |
                       ir[7:4] == 4'hC & ir[3:1] == 3'h3 |
                       ir[7:4] == 4'hD & ir[3:2] == 2'h0 |
                       ir[7:4] == 4'hE & ir[2] |
                       ir[7:4] == 4'hF & ir[2:1] == 2'h3;          // w bit
    group_decode[12] = ir[7:5] == 3'h1 & ir[2:0] == 3'h7 |
                       ir[7:4] == 4'hD & ir[3:2] == 2'h1;          // force-byte
    group_decode[13] = ir[7:4] == 4'h8 & ~ir[3] |
                       ir[7:4] == 4'hE & ~ir[2];                   // length from bit 1
    group_decode[14] = ~(ir[7:6] == 2'h1 | 
                       ir[7:4] == 4'hF & ir[3:1] == 3'h7);         // update carry
endfunction

// Pack the 13-bit micro-instruction address into 9 bits for the microcode ROM
function [8:0] uaddr_pack;
    input [12:0] uaddr;

    uaddr_pack[1:0] = uaddr[1:0];
    casez (uaddr[12:2])                               // See doc/microcode_8086.txt
    13'b0_1000_10??_00: uaddr_pack[8:2] = {5'h00, 2'b00};  // 0100010??.00  MOV rm<->r
    13'b0_1000_1101_00: uaddr_pack[8:2] = {5'h00, 2'b01};  // 010001101.00  LEA
    13'b0_00??_?0??_00: uaddr_pack[8:2] = {5'h00, 2'b10};  // 000???0??.00  alu rm<->r
    13'b0_1000_00??_00: uaddr_pack[8:2] = {5'h00, 2'b11};  // 0100000??.00  alu rm,i

    13'b0_?000_00??_01: uaddr_pack[8:2] = {5'h01, 2'b00};  // ?000000??.01
    13'b0_1100_011?_00: uaddr_pack[8:2] = {5'h01, 2'b01};  // 01100011?.00  MOV rm,i
    13'b0_00??_?10?_00: uaddr_pack[8:2] = {5'h01, 2'b10};  // 000???10?.00  alu A,i
    13'b0_1011_????_00: uaddr_pack[8:2] = {5'h01, 2'b11};  // 01011????.00  MOV r,i

    13'b?_1111_100?_00: uaddr_pack[8:2] = {5'h02, 2'b00};  // ?1111100?.00   INC/DEC rm
    13'b?_1111_111?_00: uaddr_pack[8:2] = {5'h02, 2'b01};  // ?1111111?.00   PUSH rm
    13'b0_0101_0???_00: uaddr_pack[8:2] = {5'h02, 2'b10};  // 001010???.00  PUSH rw
    13'b0_000?_?110_00: uaddr_pack[8:2] = {5'h02, 2'b11};  // 0000??110.00  PUSH sr

    13'b0_1001_1100_00: uaddr_pack[8:2] = {5'h03, 2'b00};  // 010011100.00  PUSHF
    13'b0_0101_1???_00: uaddr_pack[8:2] = {5'h03, 2'b01};  // 001011???.00  POP rw
    13'b0_000?_?111_00: uaddr_pack[8:2] = {5'h03, 2'b10};  // 0000??111.00  POP sr
    13'b0_1001_1101_00: uaddr_pack[8:2] = {5'h03, 2'b11};  // 010011101.00  POPF

    13'b0_1000_1111_00: uaddr_pack[8:2] = {5'h04, 2'b00};  // 010001111.00  POP rmw
    13'b0_1000_1111_01: uaddr_pack[8:2] = {5'h04, 2'b01};  // 010001111.01
    13'b?_1111_0010_00: uaddr_pack[8:2] = {5'h04, 2'b11};  // ?11110010.00   NOT rm

    13'b?_1111_0011_00: uaddr_pack[8:2] = {5'h05, 2'b00};  // ?11110011.00   NEG rm
    13'b0_1001_1000_00: uaddr_pack[8:2] = {5'h05, 2'b01};  // 010011000.00  CBW
    13'b0_1001_1001_00: uaddr_pack[8:2] = {5'h05, 2'b10};  // 010011001.00  CWD
    13'b0_1001_1001_01: uaddr_pack[8:2] = {5'h05, 2'b11};  // 010011001.01
    
    13'b0_1010_000?_00: uaddr_pack[8:2] = {5'h06, 2'b00};  // 01010000?.00  MOV A,[i]
    13'b0_1010_001?_00: uaddr_pack[8:2] = {5'h06, 2'b01};  // 01010001?.00  MOV [i],A
    13'b?_1111_1011_00: uaddr_pack[8:2] = {5'h06, 2'b10};  // ?11111011.00   CALL FAR rm
    13'b?_1111_1011_01: uaddr_pack[8:2] = {5'h06, 2'b11};  // ?11111011.01  FARCALL2
    
    13'b0_1001_1010_00: uaddr_pack[8:2] = {5'h07, 2'b00};  // 010011010.00  CALL cd
    13'b?_1111_1010_00: uaddr_pack[8:2] = {5'h07, 2'b01};  // ?11111010.00   CALL rm
    13'b?_1111_1010_01: uaddr_pack[8:2] = {5'h07, 2'b10};  // ?11111010.01
    13'b0_1110_1000_00: uaddr_pack[8:2] = {5'h07, 2'b11};  // 011101000.00  CALL cw

    13'b0_1110_1000_01: uaddr_pack[8:2] = {5'h08, 2'b00};  // 
    13'b0_1001_0???_00: uaddr_pack[8:2] = {5'h08, 2'b01};  // 010010???.00  XCHG AX,rw
    13'b0_1101_000?_00: uaddr_pack[8:2] = {5'h08, 2'b10};  // 01101000?.00  rot rm,1
    13'b0_1101_001?_00: uaddr_pack[8:2] = {5'h08, 2'b11};  // 01101001?.00  rot rm,CL

    13'b0_1101_001?_01: uaddr_pack[8:2] = {5'h09, 2'b00};  // 01101001?.01
    13'b0_1000_010?_00: uaddr_pack[8:2] = {5'h09, 2'b01};  // 01000010?.00  TEST rm,r
    13'b?_1111_000?_00: uaddr_pack[8:2] = {5'h09, 2'b10};  // ?1111000?.00   TEST rm,i
    13'b0_1010_100?_00: uaddr_pack[8:2] = {5'h09, 2'b11};  // 01010100?.00  TEST A,i

    13'b0_1101_0110_00: uaddr_pack[8:2] = {5'h0A, 2'b00};  // 011010110.00  SALC
    13'b0_1000_011?_00: uaddr_pack[8:2] = {5'h0A, 2'b01};  // 01000011?.00  XCHG rm,r
    13'b0_1000_011?_01: uaddr_pack[8:2] = {5'h0A, 2'b10};  // 01000011?.01
    13'b0_1110_010?_00: uaddr_pack[8:2] = {5'h0A, 2'b11};  // 01110010?.00  IN A,ib

    13'b0_1110_011?_00: uaddr_pack[8:2] = {5'h0B, 2'b00};  // 01110011?.00  OUT ib,A
    13'b0_1110_110?_00: uaddr_pack[8:2] = {5'h0B, 2'b01};  // 01110110?.00  IN A,DX
    13'b0_1110_111?_00: uaddr_pack[8:2] = {5'h0B, 2'b10};  // 01110111?.00  OUT DX,A
    13'b0_1100_00?1_00: uaddr_pack[8:2] = {5'h0B, 2'b11};  // 0110000?1.00  RET

    13'b0_1100_10?1_00: uaddr_pack[8:2] = {5'h0C, 2'b00};  // 0110010?1.00  RETF
    13'b0_1100_10?1_01: uaddr_pack[8:2] = {5'h0C, 2'b01};  // 0110010?1.01
    13'b0_1100_1111_00: uaddr_pack[8:2] = {5'h0C, 2'b10};  // 011001111.00  IRET
    13'b0_1100_?0?0_00: uaddr_pack[8:2] = {5'h0C, 2'b11};  // 01100?0?0.00  RET/RETF iw

    13'b0_1110_10?1_00: uaddr_pack[8:2] = {5'h0D, 2'b00};  // 0111010?1.00  JMP cw/JMP cb
    13'b0_1110_10?1_01: uaddr_pack[8:2] = {5'h0D, 2'b01};  // 0111010?1.01
    13'b?_1111_1100_00: uaddr_pack[8:2] = {5'h0D, 2'b10};  // ?11111100.00   JMP rm
    13'b?_1111_1101_00: uaddr_pack[8:2] = {5'h0D, 2'b11};  // ?11111101.00   JMP FAR rm

    13'b0_1110_1010_00: uaddr_pack[8:2] = {5'h0E, 2'b00};  // 011101010.00  JMP cd
    13'b0_1110_1010_01: uaddr_pack[8:2] = {5'h0E, 2'b01};  // 011101010.01
    13'b0_011?_????_00: uaddr_pack[8:2] = {5'h0E, 2'b10};  // 0011?????.00  Jcond cb
    13'b0_1000_11?0_00: uaddr_pack[8:2] = {5'h0E, 2'b11};  // 0100011?0.00  MOV rmw<->sr

    13'b0_1100_0100_00: uaddr_pack[8:2] = {5'h0F, 2'b00};  // 011000100.00  LES
    13'b0_1100_0101_00: uaddr_pack[8:2] = {5'h0F, 2'b01};  // 011000101.00  LDS
    13'b0_1001_1011_00: uaddr_pack[8:2] = {5'h0F, 2'b10};  // 010011011.00  WAIT
    13'b0_1001_1011_01: uaddr_pack[8:2] = {5'h0F, 2'b11};  // 010011011.01

    13'b0_1001_1110_00: uaddr_pack[8:2] = {5'h10, 2'b00};  // 010011110.00  SAHF
    13'b0_1001_1111_00: uaddr_pack[8:2] = {5'h10, 2'b01};  // 010011111.00  LAHF
    13'b0_1101_1???_00: uaddr_pack[8:2] = {5'h10, 2'b10};  // 011011???.00  ESC
    13'b0_1101_0111_00: uaddr_pack[8:2] = {5'h10, 2'b11};  // 011010111.00  XLAT

    13'b0_1101_0111_01: uaddr_pack[8:2] = {5'h11, 2'b00};  // 011010111.01
    13'b0_1101_0111_10: uaddr_pack[8:2] = {5'h11, 2'b01};  // 011010111.10
    13'b0_1101_0111_11: uaddr_pack[8:2] = {5'h11, 2'b10};  // 011010111.11  RPTI
    13'b0_1010_101?_00: uaddr_pack[8:2] = {5'h11, 2'b11};  // 01010101?.00  STOS

    13'b0_1010_?11?_00: uaddr_pack[8:2] = {5'h12, 2'b00};  // 01010?11?.00  CMPS/SCAS
    13'b0_1010_?11?_01: uaddr_pack[8:2] = {5'h12, 2'b01};  // 01010?11?.01
    13'b0_1010_?11?_10: uaddr_pack[8:2] = {5'h12, 2'b10};  // 01010?11?.10
    13'b0_1010_?10?_00: uaddr_pack[8:2] = {5'h12, 2'b11};  // 01010?10?.00  MOVS/LODS

    13'b0_1010_?10?_01: uaddr_pack[8:2] = {5'h13, 2'b00};  // 01010?10?.01
    13'b0_1110_0011_00: uaddr_pack[8:2] = {5'h13, 2'b01};  // 011100011.00  JCXZ
    13'b0_1110_000?_00: uaddr_pack[8:2] = {5'h13, 2'b10};  // 01110000?.00  LOOPNE/LOOPE
    13'b0_1110_000?_01: uaddr_pack[8:2] = {5'h13, 2'b11};  // 01110000?.01

    13'b0_1110_0010_00: uaddr_pack[8:2] = {5'h14, 2'b00};  // 011100010.00  LOOP
    13'b0_0010_?111_00: uaddr_pack[8:2] = {5'h14, 2'b01};  // 00010?111.00  DAA/DAS
    13'b0_0011_?111_00: uaddr_pack[8:2] = {5'h14, 2'b10};  // 00011?111.00  AAA/AAS
    13'b0_0011_?111_01: uaddr_pack[8:2] = {5'h14, 2'b11};  // 00011?111.01

    13'b0_1111_010?_00: uaddr_pack[8:2] = {5'h15, 2'b00};  // 01111010?.00   iMUL rmb
    13'b0_1111_010?_01: uaddr_pack[8:2] = {5'h15, 2'b01};  // 01111010?.01
    13'b1_1111_010?_00: uaddr_pack[8:2] = {5'h15, 2'b10};  // 11111010?.00   iMUL rmw
    13'b1_1111_010?_01: uaddr_pack[8:2] = {5'h15, 2'b11};  // 11111010?.01

    13'b0_1111_011?_00: uaddr_pack[8:2] = {5'h16, 2'b00};  // 01111011?.00   iDIV rmb
    13'b0_1111_011?_01: uaddr_pack[8:2] = {5'h16, 2'b01};  // 01111011?.01
    13'b1_1111_011?_00: uaddr_pack[8:2] = {5'h16, 2'b10};  // 11111011?.00   iDIV rmw
    13'b1_1111_011?_01: uaddr_pack[8:2] = {5'h16, 2'b11};  // 11111011?.01

    13'b0_1101_0101_00: uaddr_pack[8:2] = {5'h17, 2'b00};  // 011010101.00  AAD
    13'b0_1101_0100_00: uaddr_pack[8:2] = {5'h17, 2'b01};  // 011010100.00  AAM
    13'b0_1101_0100_01: uaddr_pack[8:2] = {5'h17, 2'b10};  // 011010100.01
    13'b0_0100_????_00: uaddr_pack[8:2] = {5'h17, 2'b11};  // 00100????.00  INC/DEC

    13'b0_0100_????_01: uaddr_pack[8:2] = {5'h18, 2'b00};  // 00100????.01
    13'b0_0100_????_10: uaddr_pack[8:2] = {5'h18, 2'b01};  // 00100????.10
    13'b1_0010_0010_00: uaddr_pack[8:2] = {5'h18, 2'b10};  // 100100010.00  CORD
    13'b1_0010_0010_01: uaddr_pack[8:2] = {5'h18, 2'b11};  // 100100010.01

    13'b1_0010_0010_10: uaddr_pack[8:2] = {5'h19, 2'b00};  // 100100010.10
    13'b1_0010_0010_11: uaddr_pack[8:2] = {5'h19, 2'b01};  // 100100010.11
    13'b1_0000_0000_00: uaddr_pack[8:2] = {5'h19, 2'b10};  // 100000000.00  INT1
    13'b1_0000_0000_01: uaddr_pack[8:2] = {5'h19, 2'b11};  // 100000000.01

    13'b1_0000_0000_10: uaddr_pack[8:2] = {5'h1A, 2'b00};  // 100000000.10
    13'b1_0000_0000_11: uaddr_pack[8:2] = {5'h1A, 2'b01};  // 100000000.11
    13'b0_1100_1101_00: uaddr_pack[8:2] = {5'h1A, 2'b10};  // 011001101.00  INT ib
    13'b0_1100_1110_00: uaddr_pack[8:2] = {5'h1A, 2'b11};  // 011001110.00  INTO

    13'b0_1100_1100_00: uaddr_pack[8:2] = {5'h1B, 2'b00};  // 011001100.00  INT 3
    13'b1_0010_0011_00: uaddr_pack[8:2] = {5'h1B, 2'b01};  // 100100011.00  PREIDIV
    13'b1_0010_0011_01: uaddr_pack[8:2] = {5'h1B, 2'b10};  // 100100011.01
    13'b1_0010_0011_10: uaddr_pack[8:2] = {5'h1B, 2'b11};  // 100100011.10

    13'b1_0010_0011_11: uaddr_pack[8:2] = {5'h1C, 2'b00};  // 100100011.11  PREIMUL
    13'b1_0010_0100_00: uaddr_pack[8:2] = {5'h1C, 2'b01};  // 100100100.00  POSTIDIV
    13'b1_0010_0100_01: uaddr_pack[8:2] = {5'h1C, 2'b10};  // 100100100.01
    13'b1_0010_0100_10: uaddr_pack[8:2] = {5'h1C, 2'b11};  // 100100100.10

    13'b1_0010_0100_11: uaddr_pack[8:2] = {5'h1D, 2'b00};  // 100100100.11
    13'b1_0100_0000_00: uaddr_pack[8:2] = {5'h1D, 2'b01};  // 101000000.00  [BX+SI]
    13'b1_0100_0000_01: uaddr_pack[8:2] = {5'h1D, 2'b10};  // 101000000.01
    13'b1_0100_0000_10: uaddr_pack[8:2] = {5'h1D, 2'b11};  // 101000000.10  [iw]

    13'b1_0100_0000_11: uaddr_pack[8:2] = {5'h1E, 2'b00};  // 101000000.11
    13'b1_1000_0000_00: uaddr_pack[8:2] = {5'h1E, 2'b01};  // 110000000.00  RESET
    13'b1_1000_0000_01: uaddr_pack[8:2] = {5'h1E, 2'b10};  // 110000000.01
    13'b0_1001_1011_10: uaddr_pack[8:2] = {5'h1E, 2'b11};  // 010011011.10  WAIT continued

    13'b0_1010_101?_01: uaddr_pack[8:2] = {5'h1F, 2'b00};  // 01010101?.01  STOS continued
    13'b0_1010_?11?_11: uaddr_pack[8:2] = {5'h1F, 2'b01};  // 01010?11?.11  CMPS/SCAS continued
    13'b0_1010_?10?_10: uaddr_pack[8:2] = {5'h1F, 2'b10};  // 01010?10?.10  MOVS/LODS continued
    13'b0_1110_0011_01: uaddr_pack[8:2] = {5'h1F, 2'b11};  // 011100011.01  JCXZ continued

    default: uaddr_pack ={9{1'bx}};                   // Let the synthesizer optimize
    endcase
endfunction

// Translation ROM: doc/translation_8086.txt
// mode_rm: for memory addressing, {mode[1:0], rm[2:0]}
//          for jumps and calls,   {is_call, dest[3:0]}
// is_mem:  1 for memory addressing, 0 for jumps and calls
// disp_not: this instruction has no displacement
// mem_read_not: this instruction does not read memory
// return {AR, CR}
function automatic [12:0] translate(input is_mem, input [4:0] mode_rm, input disp_not, input mem_read_not);
    casez ({mode_rm, mem_read_not, is_mem, disp_not})
    // Memory addressing: {mode[1:0], rm[2:0], ?, is_mem=1, ?}
    8'b??000?1?: return 13'b101000000_0000;// 0x1d4 [BX+SI]
    8'b??001?1?: return 13'b101000000_0110;// 0x1da [BX+DI]
    8'b??010?1?: return 13'b101000000_0111;// 0x1db [BP+SI]
    8'b??011?1?: return 13'b101000000_0011;// 0x1d7 [BP+DI]
    8'b??100?1?: return 13'b010001011_0011;// 0x003 [SI]
    8'b??101?1?: return 13'b010111111_0011;// 0x01f [DI]
    8'b00110?1?: return 13'b101000000_1000;// 0x1dc [iw]
    8'b01110?1?: return 13'b111111001_0011;// 0x023 [BP]
    8'b10110?1?: return 13'b111111001_0011;// 0x023 [BP]
    8'b??111?1?: return 13'b001011111_0011;// 0x037 [BX]

    // Far jump destinations: {is_call=0, dest[3:0], disp_needed, is_mem=0, mem_read}
    8'b00000?0?: return 13'b111111011_0011;// 0x06b 0 FARCALL
    8'b00001?0?: return 13'b111111010_0011;// 0x077 1 NEARCALL
    8'b00010?0?: return 13'b011101011_0010;// 0x0d2 2 RELJMP
    //   begin EAOFFSET entries:
    8'b00011?00: return 13'b101000000_1010;// 0x1de 3 [i]
    8'b00011001: return 13'b101000000_1101;// 0x1e1 3 EALOAD
    8'b00011101: return 13'b101000000_1111;// 0x1e3 3 EADONE
    //   end EAOFFSET entries
    //   begin UNC EADONE
    8'b0010000?: return 13'b101000000_1101;// 0x1e1 4 EALOAD  
    8'b0010010?: return 13'b101000000_1111;// 0x1e3 4 EADONE
    //   end   UNC EADONE
    8'b00101?0?: return 13'b111111011_0100;// 0x06c 5 FARCALL2
    8'b00110?0?: return 13'b100000000_0101;// 0x19d 6 INTR
    8'b00111?0?: return 13'b100000000_1111;// 0x1a7 7 INT0
    8'b01000?0?: return 13'b011010111_1100;// 0x118 8 RPTI
    8'b01001?0?: return 13'b011010100_0101;// 0x179 9 AAEND

    // Far call destinations: {is_call=1, dest[3:0], ?, is_mem=0, ?}
    8'b10000?0?: return 13'b011001011_0010;// 0x0c2 0 FARRET
    8'b10001?0?: return 13'b011010111_0110;// 0x112 1 RPTS
    8'b10010?0?: return 13'b001001111_0011;// 0x17f 2 CORX
    8'b10011?0?: return 13'b100100010_0000;// 0x188 3 CORD
    8'b10100?0?: return 13'b100100011_1100;// 0x1c0 4 PREIMUL
    8'b10101?0?: return 13'b100100011_0010;// 0x1b6 5 NEGATE
    8'b10110?0?: return 13'b100100100_1001;// 0x1cd 6 IMULCOF
    8'b10111?0?: return 13'b100100100_1110;// 0x1d2 7 MULCOF
    8'b11000?0?: return 13'b100100011_0000;// 0x1b4 8 PREIDIV
    8'b11001?0?: return 13'b100100100_0000;// 0x1c4 9 POSTIDIV

    // 8'b??????0?: return 13'b111111111_1111;
    // 8'b??????0?: return 13'b111111111_1111;
    default: return 13'b0;
    endcase
endfunction

// Map “low 3 bits” + width into the 5-bit location code
function automatic [4:0] gpr_bus_code(input [2:0] rrr, input w, input axal);
    begin
        // This matches the S/D encoding
        // 11000 = AX, 01000 = AL, 10000 = AH, etc.
        if (axal) 
            gpr_bus_code = {w, 4'b1000};
        else if (w)  // word registers: AX..DI
            gpr_bus_code = {2'b11, rrr};
        else    // byte registers: AL..BH
            gpr_bus_code = {rrr[2] ? 3'b100 : 3'b010, rrr[1:0]};
    end
endfunction 

endmodule
