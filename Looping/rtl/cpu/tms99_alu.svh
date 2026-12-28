// Helpers shared by the TMS9995 and TMS9980A models.
// Status bits: 15 L>, 14 A>, 13 EQ, 12 C, 11 OV, 10 OP, 9 X, 3:0 interrupt mask

// L>, A>, EQ from a comparison
function automatic logic [15:0] f_lae(input logic [15:0] st, input logic [15:0] a, input logic [15:0] b);
    f_lae = {a > b, $signed(a) > $signed(b), a == b, st[12:0]};
endfunction

// Jump conditions, opcode 1xxx
function automatic logic f_jump(input logic [3:0] op, input logic [15:0] st);
    case (op)
        4'h0: f_jump = 1'b1;                    // JMP
        4'h1: f_jump = ~st[14] & ~st[13];       // JLT
        4'h2: f_jump = ~st[15] |  st[13];       // JLE
        4'h3: f_jump =  st[13];                 // JEQ
        4'h4: f_jump =  st[15] |  st[13];       // JHE
        4'h5: f_jump =  st[14];                 // JGT
        4'h6: f_jump = ~st[13];                 // JNE
        4'h7: f_jump = ~st[12];                 // JNC
        4'h8: f_jump =  st[12];                 // JOC
        4'h9: f_jump = ~st[11];                 // JNO
        4'ha: f_jump = ~st[15] & ~st[13];       // JL
        4'hb: f_jump =  st[15] & ~st[13];       // JH
        4'hc: f_jump =  st[10];                 // JOP
        default: f_jump = 1'b0;
    endcase
endfunction

// Two operand instructions, result and flags. op = opcode bits 15:13 (SZC S C A MOV SOC)
// returns {ov, c, result}; the caller keeps C and OV unless op is A or S
function automatic logic [17:0] f_two(input logic [2:0] op, input logic [15:0] s, input logic [15:0] d);
    logic [16:0] r;
    logic        v;
    v = 1'b0;
    case (op)
        3'b010:  r = {1'b0, d & ~s};
        3'b011:  begin r = {1'b0, d} + {1'b0, ~s} + 17'd1; v = (d[15] ^ s[15]) & (d[15] ^ r[15]); end
        3'b101:  begin r = {1'b0, d} + {1'b0, s};          v = (r[15] ^ d[15]) & (r[15] ^ s[15]); end
        3'b110:  r = {1'b0, s};
        3'b111:  r = {1'b0, d | s};
        default: r = {1'b0, d};
    endcase
    f_two = {v, r};
endfunction

// One operand arithmetic, sel = opcode bits 10:6 of 0000 01xx xx.. ; returns {newst, result}
function automatic logic [31:0] f_one(input logic [3:0] sel, input logic [15:0] v, input logic [15:0] st);
    logic [16:0] r;
    logic [15:0] s;
    s = st;
    r = {1'b0, v};
    case (sel)
        4'h3: r = 17'd0;                                                                        // CLR
        4'h4: begin r = {1'b0, ~v} + 17'd1; s[11] = v == 16'h8000; s[12] = r[16]; s = f_lae(s, r[15:0], 16'd0); end // NEG
        4'h5: begin r = {1'b0, ~v}; s = f_lae(s, r[15:0], 16'd0); end                           // INV
        4'h6: begin r = {1'b0, v} + 17'd1; s[11] = ~v[15] & r[15]; s[12] = r[16]; s = f_lae(s, r[15:0], 16'd0); end // INC
        4'h7: begin r = {1'b0, v} + 17'd2; s[11] = ~v[15] & r[15]; s[12] = r[16]; s = f_lae(s, r[15:0], 16'd0); end // INCT
        4'h8: begin r = {1'b0, v} + 17'h0ffff; s[11] = v[15] & ~r[15]; s[12] = r[16]; s = f_lae(s, r[15:0], 16'd0); end // DEC
        4'h9: begin r = {1'b0, v} + 17'h0fffe; s[11] = v[15] & ~r[15]; s[12] = r[16]; s = f_lae(s, r[15:0], 16'd0); end // DECT
        4'hb: r = {1'b0, v[7:0], v[15:8]};                                                      // SWPB
        4'hc: r = 17'h0ffff;                                                                    // SETO
        4'hd: begin r = v[15] ? {1'b0, ~v} + 17'd1 : {1'b0, v};                                 // ABS
                    s[11] = v == 16'h8000; s[12] = 1'b0; s = f_lae(s, v, 16'd0); end
        default: ;
    endcase
    f_one = {s, r[15:0]};
endfunction
