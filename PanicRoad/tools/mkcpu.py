#!/usr/bin/env python3
"""Derives core/rtl/cpu8086.sv from the 8088 of our Galaxy Gunners core: word bus, 6-byte queue,
and the bit instructions of the V30 (TEST1, CLR1, SET1, NOT1 with a byte and a number)."""
import os
G=os.path.expanduser('~/cores/galaxygunners/core/rtl/'); O=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/core/rtl/'
s=open(G+'cpu8088.sv').read()
def sub(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
i=s.index('`timescale')
s='''//
// V30 type processor: an 8086, run by its original microcode, one microinstruction per clock,
// with the bit instructions of the V30 that the game uses added. v30_pace.sv gives it the speed.
// The execution part comes from z8086 by nand2mario (December 2025, Apache License 2.0,
// github.com/nand2mario/z8086). Changed here: clock enable, bus unit (word bus, 6-byte queue,
// bus cycles of 4 clocks), the execution part waits for its bus cycles as the chip does,
// interrupts inside repeated string instructions, HLT.
//
'''+s[i:]
s=s.replace('cpu8088','cpu8086').replace('ucode8088','ucode8086').replace('alu8088','alu8086')
sub('''    input       [7:0] din,     // taken at the end of T3
    output reg  [7:0] dout,''','''    input      [15:0] din,     // taken at the end of T3
    output reg [15:0] dout,
    output reg  [1:0] be,      // bytes in use, 1 = odd address''')
sub('''// Prefetch queue, 4 bytes
reg  [7:0] q_mem [0:3];
reg  [1:0] q_rptr, q_wptr;''','''// Prefetch queue, 6 bytes
reg  [7:0] q_mem [0:7];
reg  [2:0] q_rptr, q_wptr;''')
sub('reg  [7:0] b_din;','reg [15:0] b_din;')
sub("({1'b0, q_cnt} + {3'b0, fetching}) < 4'd4","({1'b0, q_cnt} + {2'b0, fetching, 1'b0}) <= 4'd4")
sub('if (tc == 3\'d1) dout <= addr_hi ? eu_data[15:8] : eu_data[7:0];',"if (tc == 3'd1) dout <= addr_hi | addr[0] ? {eu_data[7:0], eu_data[15:8]} : eu_data;")
sub('if (addr_hi) OPR[15:8] <= din; else OPR[7:0] <= din;','''if (addr_hi) OPR[15:8] <= din[7:0];
                else begin OPR[7:0] <= addr[0] ? din[15:8] : din[7:0]; if (&be) OPR[15:8] <= din[15:8]; end''')
sub("tc <= 3'd1; b_more <= 1'b0; addr_hi <= 1'b1;","tc <= 3'd1; b_more <= 1'b0; addr_hi <= 1'b1; be <= 2'b01;")
sub("b_more <= eu_word & ~eu_inta;","b_more <= eu_word & ~eu_inta & eu_ofs[0];\n                    be <= eu_ofs[0] ? 2'b10 : {eu_word, 1'b1};")
sub('''                end else
                    addr <= {CS, 4'h0} + {4'h0, tc == 3'd4 & ~b_eu ? IP + 16'd1 : IP};''','''                end else begin
                    addr <= {CS, 4'h0} + {4'h0, tc == 3'd4 & ~b_eu ? ip_next : IP};
                    be <= {1'b1, ~(IP[0] & ~(tc == 3'd4 & ~b_eu))};
                end''')
sub("want_fetch & ~(pushed & q_cnt == 3'd3)","want_fetch")
sub("if (tc == 3'd4 & ~b_eu) IP <= IP + 16'd1;","if (tc == 3'd4 & ~b_eu) IP <= ip_next;")
sub("reg addr_hi;               // second byte of a word","reg addr_hi;               // second byte of a word at an odd address\nwire [15:0] ip_next = IP[0] ? IP + 16'd1 : IP + 16'd2;")
a=s.index('assign     q_bus   = q_mem[q_rptr];'); b=s.index('assign     q_empty')
s=s[:a]+'''// Bit instructions of the V30: 0F 18+2n modrm [disp] number. They are turned into TEST, AND, OR or XOR with a
// constant while they leave the queue; the 0F becomes a LOCK prefix. Flags change, on the V30 only TEST1 does that.
wire [7:0] q_raw = q_mem[q_rptr];
reg  [1:0] x_st = 2'd0;                 // 1 second byte, 2 ModR/M, 3 the rest
reg  [1:0] x_op, x_nd;
reg  [7:0] x_out;
assign q_bus = x_out;
always @* begin
    x_out = q_raw;
    case (x_st)
    2'd0: if (FC & q_raw == 8'h0F) x_out = 8'hF0;
    2'd1: x_out = q_raw[2:1] == 2'd0 ? 8'hF6 : 8'h80;
    2'd2: x_out[5:3] = x_op == 2'd0 ? 3'd0 : x_op == 2'd1 ? 3'd4 : x_op == 2'd2 ? 3'd1 : 3'd6;
    2'd3: if (x_nd == 0) x_out = (8'd1 << q_raw[2:0]) ^ {8{x_op == 2'd1}};
    endcase
end
always @(posedge clk) if (ce) begin
    if (!reset_n) x_st <= 2'd0;
    else if (q_pop) case (x_st)
        2'd0: if (FC & q_raw == 8'h0F) x_st <= 2'd1;
        2'd1: begin x_op <= q_raw[2:1]; x_st <= 2'd2; end
        2'd2: begin x_nd <= q_raw[7:6] == 2'b01 ? 2'd1 : (q_raw[7:6] == 2'b10 || q_raw[7:6] == 0 && q_raw[2:0] == 3'd6) ? 2'd2 : 2'd0; x_st <= 2'd3; end
        2'd3: if (x_nd == 0) x_st <= 2'd0; else x_nd <= x_nd - 2'd1;
    endcase
end

'''+s[b:]
sub('''reg        pushed;                      // a prefetch has just ended
always @(posedge clk) if (ce) begin pushed <= reset_n & q_push; end
''','')
sub("q_rptr <= q_rptr + 2'd1;","q_rptr <= q_rptr + 3'd1;")
sub('''            q_mem[q_wptr] <= b_din;
            q_wptr <= q_wptr + 2'd1;''','''            q_mem[q_wptr] <= IP[0] ? b_din[15:8] : b_din[7:0];
            if (~IP[0]) q_mem[q_wptr + 3'd1] <= b_din[15:8];
            q_wptr <= q_wptr + (IP[0] ? 3'd1 : 3'd2);''')
sub("q_cnt <= q_cnt + {2'b0, q_push} - {2'b0, q_pop};","q_cnt <= q_cnt + (q_push ? IP[0] ? 3'd1 : 3'd2 : 3'd0) - {2'b0, q_pop};")
# speed of the V30, see v30_pace.sv
sub("""    input             nmi
);""","""    input             nmi,

    // for v30_pace
    input             go,          // the next instruction may start
    output            idle,        // nothing to do before go
    output            p_start, p_int, p_pop, p_mrm, p_flush, p_ereq, p_odd,
    output      [7:0] p_byte, p_cl
);""")
sub("(~q_empty & not_halted | take_int);","(~q_empty & not_halted | take_int) & go;")
sub("// translation ROM signals","""assign p_start = FC & ~take_int, p_int = FC & take_int, p_pop = q_pop, p_mrm = SC & ~g_1bl & modrm_present;
assign p_flush = ROME & ~stall & FLUSH, p_ereq = ROME & ~stall & T6, p_odd = ~L8_aux & IND_pre_update[0];
assign p_byte = q_raw, p_cl = CX[7:0];
assign idle = loader_state == 2'd0 & ~ROME & tc == 3'd0 & ~sch & ~eu_req & ~eu_busy & ~want_fetch;

// translation ROM signals""")
open(O+'cpu8086.sv','w').write(s)
