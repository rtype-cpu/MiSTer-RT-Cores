import os
# derives rtl/cpu8088.sv from z8086.sv: clock enable, 8088 bus unit and byte queue, real wait for bus cycles
import re
B=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'
s=open(B+'ref/z8086/src/z8086/z8086.sv').read()
def sub(a,b,n=1):
    global s
    assert s.count(a)>=1 and (n==0 or s.count(a)==n),(s.count(a),a[:60])
    s=s.replace(a,b)
def cut(a,b,new):
    global s
    i=s.index(a); j=s.index(b,i); s=s[:i]+new+s[j:]
# header and ports
i=s.index('//----------------------------------------------------------------- Global registers')
s='''//
// Intel 8088, run by its original microcode, one microinstruction per clock.
// The execution part comes from z8086 by nand2mario (December 2025, Apache License 2.0,
// github.com/nand2mario/z8086). Changed here: clock enable, bus unit of the 8088 (byte bus,
// 4-byte queue, bus cycles of 4 clocks), the execution part waits for its bus cycles as the
// chip does, interrupts inside repeated string instructions, HLT.
//
`timescale 1ns/1ns

module cpu8088 #(
    parameter UCODE = "ucode8088.hex"
) (
    input             clk,
    input             ce,      // CPU clock
    input             reset_n,
    output reg [19:0] addr,    // from T1 to T4
    input       [7:0] din,     // taken at the end of T3
    output reg  [7:0] dout,
    output            rd,      // T2 and T3 of a read, also of a fetch
    output            wr,      // T3 of a write
    output            io,      // with rd or wr: port instead of memory
    output            inta,    // T2 and T3 of an interrupt acknowledge
    output            t1,      // first clock of a bus cycle
    output            t3,
    input             intr,
    input             nmi
);

'''+s[i:]
# simulation switches
cut('// Simulation config','// Upper (BIU)','')
sub("popf_hi_is_f ? 4'hF : 4'h0","4'hF")
cut('`ifdef VERILATOR\ninitial begin\n    integer __flags','endmodule','')
sub('$readmemh("ucode.hex", ucode_rom)','$readmemh(UCODE, ucode_rom)')
# bus unit
cut('//-----------------------------------------------------------------  Bus control','// Select default segment for data','''//-----------------------------------------------------------------  Bus unit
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
reg  [7:0] b_din;
wire       eu_done = tc == 3'd3 & b_eu & ~b_more;
wire       fetching = tc != 3'd0 & ~b_eu;
wire       want_fetch = ~q_suspended & ({1'b0, q_cnt} + {3'b0, fetching}) < 4'd4 & ~(ROME & SUSP);

assign rd   = (tc == 3'd2 | tc == 3'd3) & ~(b_eu & (b_wr | b_inta));
assign wr   = tc == 3'd3 & b_eu & b_wr;
assign io   = b_eu & b_io;
assign t1   = tc == 3'd1;
assign t3   = tc == 3'd3;
assign inta = (tc == 3'd2 | tc == 3'd3) & b_eu & b_inta;

always @(posedge clk) begin
    if (!reset_n) begin
        tc <= 3'd0; b_eu <= 1'b0; b_wr <= 1'b0; b_io <= 1'b0; b_inta <= 1'b0; b_more <= 1'b0;
        sch <= 1'b0; sch_eu <= 1'b0; eu_req <= 1'b0; eu_busy <= 1'b0;
        CS <= 16'hFFFF; IP <= 16'h0; DS <= 16'h0; ES <= 16'h0; SS <= 16'h0;
    end else begin
        // T-states
        tc <= tc == 3'd0 || tc == 3'd4 ? 3'd0 : tc + 3'd1;
        if (tc == 3'd1) dout <= addr_hi ? eu_data[15:8] : eu_data[7:0];
        if (tc == 3'd3) begin
            b_din <= din;
            if (b_eu & ~b_wr) begin
                if (addr_hi) OPR[15:8] <= din; else OPR[7:0] <= din;
            end
            if (eu_done) eu_busy <= 1'b0;
        end
        // preparing the next cycle
        if (tc == 3'd4 & b_eu & b_more) begin
            tc <= 3'd1; b_more <= 1'b0; addr_hi <= 1'b1;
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
                    b_wr <= eu_wr; b_io <= eu_io; b_inta <= eu_inta; b_more <= eu_word & ~eu_inta;
                    eu_req <= 1'b0;
                end else
                    addr <= {CS, 4'h0} + {4'h0, tc == 3'd4 & ~b_eu ? IP + 16'd1 : IP};
            end else if ((eu_req | want_fetch & ~(pushed & q_cnt == 3'd3)) & tc != 3'd4) begin
                sch <= 1'b1; sch_eu <= eu_req;
            end
        end
        if (tc == 3'd4 & ~b_eu) IP <= IP + 16'd1;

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
reg addr_hi;               // second byte of a word

''')
cut('//-----------------------------------------------------------------  Prefetch queue','//----------------------------------------------------------------- Loader','''//-----------------------------------------------------------------  Prefetch queue
assign     q_bus   = q_mem[q_rptr];
assign     q_empty = q_cnt == 3'd0 | (ROME & FLUSH);
wire       q_push  = tc == 3'd4 & ~b_eu;
reg        corr_2nd;                    // CORR takes two clocks
always @(posedge clk) begin corr_2nd <= ROME & CORR & ~corr_2nd; end
reg        pushed;                      // a prefetch has just ended
always @(posedge clk) begin pushed <= reset_n & q_push; end
wire       q_pop   = ~q_empty & (FC & ~take_int |              // opcode
                     ROME & uc_s == LOC_Q & ~stall |           // source is Q
                     SC & ~g_1bl & modrm_present);             // ModR/M

always @(posedge clk) begin
    if (!reset_n) begin
        q_rptr <= 0; q_wptr <= 0; q_cnt <= 0; q_suspended <= 0;
    end else begin
        if (q_pop) q_rptr <= q_rptr + 2'd1;
        if (q_push) begin
            q_mem[q_wptr] <= b_din;
            q_wptr <= q_wptr + 2'd1;
        end
        q_cnt <= q_cnt + {2'b0, q_push} - {2'b0, q_pop};
        if (ROME & SUSP) q_suspended <= 1'b1;
        if (ROME & ~stall & FLUSH) begin
            q_suspended <= 1'b0;
            q_rptr <= 0; q_wptr <= 0; q_cnt <= 0;
        end
    end
end

''')
cut('// Prefetching: 3 x 16','reg        q_suspended;','''// Prefetch queue, 4 bytes
reg  [7:0] q_mem [0:3];
reg  [1:0] q_rptr, q_wptr;
reg  [2:0] q_cnt = 3'd0;
wire [7:0] q_bus;
''')
sub('wire       q_full;\n','')
# loader
sub('''assign RNI = ROME & ~RNI_null & ~bus_pending & ~bus_wait &
                 (T6 & uc[4] |                     // Letter Q when Typ=6 
                  T4 & uc[2:0] == 3'b000 & ~writes_memory);   // STU=0 when Typ=4''','''assign RNI = rni_hold & eu_done |                    // letter Q when Typ=6: with the end of the bus cycle
             ROME & ~RNI_null & ~stall & T4 & uc[2:0] == 3'b000 & ~writes_memory;   // STU=0 when Typ=4''')
sub('assign NXT = ROME & T1 & uc[0] & ~bus_pending & ~bus_wait & ~writes_memory;','assign NXT = ROME & (T1 & uc[0] | WB & (M != LOC_OPR | cmp_mem) | T4 & uc[2:0] == 3\'d5) & ~stall & ~writes_memory & ~(cmp_imm_mem & T1);\nwire   W_RNI = ROME & ~stall & T6 & uc[4];\nwire   take_int = interrupt_request & ~delay_interrupt;')
sub("assign FC = (loader_state == 2'd0 | loader_state == 2'd2 & (NXT | RNI)) & ~q_empty;","assign FC = (loader_state == 2'd0 | loader_state == 2'd2 & (NXT | RNI)) & (~q_empty & not_halted | take_int);")
sub("assign stall = (ROME & q_empty & (EXEC & uc_s == LOC_Q)) | bus_wait | bus_pending;","assign stall = (ROME & q_empty & (EXEC & uc_s == LOC_Q)) | eu_busy | (ROME & SUSP & fetching & tc != 3'd4) | (ROME & CORR & ~corr_2nd);")
sub("if (EXEC & ~RNI & ~stall) begin","if (EXEC & ~RNI & ~stall & ~W_RNI & ~rni_hold) begin")
sub('''        // First cycle: load new instruction
        if (FC) begin''','''        if (W_RNI) rni_hold <= 1'b1;
        else if (eu_done) rni_hold <= 1'b0;

        // First cycle: load new instruction
        if (FC) begin''')
sub("        dbg_first_done <= 1'b0;\n        not_halted <= 1'b1;","        not_halted <= 1'b1;\n        rni_hold <= 1'b0;")
sub('''        // Finishing instruction
        if (ROME & RNI | SC & g_1bl & ~g_prefix) begin  // mark 1st instruction done
            dbg_first_done <= 1'b1;
        end
''','')
sub('reg dbg_first_done;          // debug: first instruction finished execution\n','')
sub("ROME & ~stall & RNI","RNI"); sub("ROME & RNI","RNI",0)
sub("// 6'b??1_110: taken = INT;   // INT","6'b??1_110: taken = nmi_pending | intr & F[9];  // INT")
sub("interrupt_request & ~delay_interrupt) begin\n                // On","take_int) begin\n                not_halted <= 1'b1;\n                // On")
sub("FC & interrupt_request & ~delay_interrupt","FC & take_int")
sub("if (WB & M == LOC_OPR) RNI_null <= 1'b1;","if (WB & M == LOC_OPR & ~cmp_mem) RNI_null <= 1'b1;")
sub("// JMP FAR rm\n","// JMP FAR rm\n                if (IR[7:6] == 2'b00 && IR[5:3] == 3'd7 || IR[7:2] == 6'b1000_00 && q_bus[5:3] == 3'd7) writes_memory <= 1'b0; // CMP\n                cmp_imm_mem <= (IR[7:2] == 6'b1000_00 && q_bus[5:3] == 3'd7 || IR[7:1] == 7'b1111_011 && q_bus[5:3] == 3'd0) && q_bus[7:6] != 2'b11;\n                cmp_mem <= IR[7:6] == 2'b00 && IR[5:3] == 3'd7 || IR[7:2] == 6'b1000_00 && q_bus[5:3] == 3'd7;\n")
sub('reg        MOD1; ','reg        cmp_imm_mem;      // CMP or TEST mem,imm: next instruction does not overlap\nreg        cmp_mem;          // CMP: result is not written\nreg        MOD1; ')
# a prefix may be decoded while the last step of the instruction before runs: that one must not clear it
sub("if (SC & g_1bl & ~g_prefix | RNI) begin","if (SC ? g_1bl & ~g_prefix | RNI & ~(g_prefix & IR[7]) : RNI) begin")
sub("""            endcase
        end
    end else if (RNI) begin
        BPE <= 1'b0;""","""            endcase
        end else if (RNI | g_1bl & ~g_prefix)
            BPE <= 1'b0;
    end else if (RNI) begin
        BPE <= 1'b0;""")
sub("reg [15:0] F = 2'b10;  ","reg [15:0] F = 16'hF002;")   # the upper four bits read as 1
sub('    parameter UCODE = "ucode8088.hex"\n','`ifdef VERILATOR\n    parameter UCODE = "ucode8088.hex"\n`else\n    parameter UCODE = "rtl/ucode8088.hex"\n`endif\n')
# INTR is a level, not kept: else the interrupt is taken again although its cause is gone
sub("""        // Instruction completion boundary
        if (RNI | SC & g_1bl & ~g_prefix) begin
            // INTR checked only if IF=1 (interrupts enabled)
            if (intr & F[9] & ~intr_pending) begin
                intr_pending <= 1'b1;
            end
        end
""","""        intr_pending <= intr & F[9];
""")
sub("nmi_pending | intr_pending;","nmi_pending | intr_pending & F[9];")
sub("intr_pending;     // Latched INTR request","intr_pending;     // INTR with IF set, one clock old")
# clock enable
s=re.sub(r'always @\(posedge clk\) begin','always @(posedge clk) if (ce) begin',s)
s=re.sub(r'always @\(posedge clk\) t_disp','always @(posedge clk) if (ce) t_disp',s)
assert 'always @(posedge clk) t' not in s
s=s.replace('\nalu alu (','\nalu8088 alu (')
open(B+'core/rtl/cpu8088.sv','w').write(s)
a=open(B+'ref/z8086/src/z8086/alu.sv').read().replace('module alu (','module alu8088 (').replace('// 8086 ALU and flags logic','// 8086 ALU and flags logic, from z8086 by nand2mario (Apache License 2.0), unchanged')
a0=a
a=a.replace("wire daa_high_adj = (src[7:0] > 8'h99) || flags[0];","wire daa_high_adj = (src[7:0] > (flags[4] && op == ALU_DAA ? 8'h9F : 8'h99)) || flags[0];   // as recorded from the chip")
a=a.replace("if (op == ALU_NEG) cf_cand = (src != 16'h0000);","if (op == ALU_NEG) cf_cand = is_byte ? src[7:0] != 8'h00 : src != 16'h0000;")
assert a.count('as recorded from')==1 and a.count('src[7:0] != 8')==1
open(B+'core/rtl/alu8088.sv','w').write(a)
open(B+'core/rtl/ucode8088.hex','w').write(open(B+'ref/z8086/src/z8086/ucode.hex').read())
