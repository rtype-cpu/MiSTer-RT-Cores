// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  TMS9980A CPU
//
//  The instruction sequencing and the state counts follow MAME's tms9900.cpp
//  and tms9980a.cpp (copyright Michael Zapf, BSD-3-Clause; see
//  licenses/BSD-3-Clause-MAME.txt).
//
//  One state passes for each "ce" (crystal / 4, 2 MHz on the Looping board).
//  A word access takes two bus cycles of two states each, high byte first.
//  ready is sampled at the end of the first state of a bus cycle.
//============================================================================

module tms9980
(
    input  logic        clk,
    input  logic        ce,
    input  logic        reset,

    output logic [13:0] addr,
    input  logic  [7:0] din,          // valid 2 clk after addr
    output logic  [7:0] dout,
    output logic        rd,
    output logic        wr,
    output logic        rd_stb,       // end of a read cycle, one clk
    output logic        wr_stb,       // end of a write cycle, one clk
    output logic        iaq,
    input  logic        ready,

    output logic [11:0] cru_addr,     // software address, bit 0 is 0
    output logic        cru_out,
    output logic        cru_stb,
    input  logic        cru_in,

    input  logic        irq,
    input  logic  [3:0] irq_level,

    output logic        dbg_inst,
    output logic [15:0] dbg_pc,
    output logic [15:0] dbg_wp,
    output logic [15:0] dbg_st
);

`include "tms99_alu.svh"
`include "tms9980_ucode.svh"

typedef enum logic [3:0] { S_RUN, S_WAIT, S_MEM, S_BUS1, S_BUS2, S_NEXT, S_CRU, S_CRUN, S_DIV, S_DIVE } state_t;
state_t state;

logic [15:0] PC, WP, ST, IR;
logic  [8:0] upc, ret_upc;
logic [15:0] ea, cur, src, src_ea, vcopy, acopy, ea_saved, regc;
logic  [3:0] regno;
logic  [2:0] step;
logic        byteop, dest, is_write, lobyte, regmode;
logic  [6:0] cyc;
logic  [1:0] avail, lat;
logic  [4:0] count, crun;
logic [15:0] cru_val;
logic        idle, in_int, from_reset;
logic  [3:0] vec;

localparam logic [15:0] AM = 16'h3ffe;

wire [5:0] uop = f_ucode(upc);
wire use_cyc = avail != 0 && (state == S_WAIT || (state == S_BUS1 && lat == 0) || state == S_BUS2 || (state == S_CRU && lat == 0));

wire [15:0] bus_ea = regmode ? WP + {11'd0, regno, 1'b0} : ea;
assign addr   = {bus_ea[13:1], lobyte};
assign rd     = (state == S_BUS1 || state == S_BUS2) && !is_write;
assign wr     = (state == S_BUS1 || state == S_BUS2) &&  is_write;
assign dout   = lobyte ? cur[7:0] : cur[15:8];
assign rd_stb = rd && state == S_BUS2 && use_cyc;
assign wr_stb = wr && state == S_BUS2 && use_cyc;
assign iaq    = uop == U_IAQ;
assign cru_out = cru_val[0];

//-------------------------------------------------------------------- decode
localparam logic [8:0] P_BAD = P_JUMP + 9'd4;       // an END: unknown words only take the fetch
function automatic logic [8:0] f_decode(input logic [15:0] i);
    f_decode = P_BAD;
    casez (i)
        16'b100?_????_????_????: f_decode = P_C;
        16'b01??_????_????_????, 16'b1?1?_????_????_????, 16'b11??_????_????_????: f_decode = P_TWO;
        16'b0010_0???_????_????: f_decode = P_COC;
        16'b0010_10??_????_????: f_decode = P_XOR;
        16'b0010_11??_????_????: f_decode = P_XOP;
        16'b0011_00??_????_????: f_decode = P_LDCR;
        16'b0011_01??_????_????: f_decode = P_STCR;
        16'b0011_10??_????_????: f_decode = P_MPY;
        16'b0011_11??_????_????: f_decode = P_DIV;
        16'b0001_1111_????_????: f_decode = P_TB;
        16'b0001_1110_????_????, 16'b0001_1101_????_????: f_decode = P_SBO;
        16'b0001_????_????_????: f_decode = P_JUMP;
        16'b0000_10??_????_????: f_decode = P_SHIFT;
        16'b0000_0100_00??_????: f_decode = P_BLWP;
        16'b0000_0100_01??_????: f_decode = P_B;
        16'b0000_0100_10??_????: f_decode = P_X;
        16'b0000_0110_10??_????: f_decode = P_BL;
        16'b0000_0111_01??_????: f_decode = P_ABS;
        16'b0000_0111_1???_????: f_decode = P_BAD;
        16'b0000_01??_????_????: f_decode = P_ONE;
        16'b0000_0010_0000_????: f_decode = P_LI;
        16'b0000_0010_0010_????, 16'b0000_0010_0100_????, 16'b0000_0010_0110_????: f_decode = P_IMMA;
        16'b0000_0010_1000_????: f_decode = P_CI;
        16'b0000_0010_1010_????, 16'b0000_0010_1100_????: f_decode = P_STST;
        16'b0000_0010_1110_????: f_decode = P_LWPI;
        16'b0000_0011_0000_????: f_decode = P_LIMI;
        16'h0380: f_decode = P_RTWP;
        16'h0340, 16'h0360, 16'h03a0, 16'h03c0, 16'h03e0: f_decode = P_EXT;
        default: ;
    endcase
endfunction

// byte operands: the B instructions, and LDCR and STCR of 1 to 8 bits
function automatic logic f_byte(input logic [15:0] i);
    f_byte = (i[15:14] != 2'b00 && i[12]) || (i[15:11] == 5'b00110 && i[9:6] != 4'd0 && i[9:6] <= 4'd8);
endfunction

function automatic logic [4:0] f_bits(input logic [15:0] v);
    f_bits = 5'd0;
    for (int i = 0; i < 16; i++) if (v[i]) f_bits = 5'(i + 1);
endfunction

// result, carry, overflow of a shift by 1..16
function automatic logic [17:0] f_shift(input logic [1:0] op, input logic [15:0] v, input logic [4:0] n);
    logic [15:0] x;
    logic c, o;
    x = v; c = 1'b0; o = 1'b0;
    for (int i = 0; i < 16; i++) if (5'(i) < n) begin
        case (op)
            2'd0: begin c = x[0];  x = {x[15], x[15:1]}; end
            2'd1: begin c = x[0];  x = {1'b0, x[15:1]}; end
            2'd2: begin c = x[15]; o |= x[15] ^ x[14]; x = {x[14:0], 1'b0}; end
            2'd3: begin c = x[0];  x = {x[0], x[15:1]}; end
        endcase
    end
    f_shift = {o, c, x};
endfunction

logic [32:0] dv_r;
logic [15:0] dv_q;
logic  [3:0] dv_n;
wire  [16:0] dv_t = dv_r[31:15];
wire         dv_g = dv_t >= {1'b0, src};
wire  [16:0] dv_s = dv_g ? dv_t - {1'b0, src} : dv_t;

//------------------------------------------------------------- combinational
wire [15:0] wreg_s = WP + {11'd0, IR[3:0], 1'b0};
wire [15:0] wreg_d = WP + {11'd0, IR[9:6], 1'b0};
wire [15:0] pc2    = (PC + 16'd2) & AM;
// byte operands moved to the high byte
wire [15:0] s_b    = byteop ? {src_ea[0] ? src[7:0] : src[15:8], 8'd0} : src;
wire [15:0] d_b    = byteop ? {ea[0]     ? cur[7:0] : cur[15:8], 8'd0} : cur;
wire [17:0] two    = f_two(IR[15:13], s_b, d_b);
wire [31:0] one    = f_one(IR[9:6], cur, ST);
wire [31:0] prod   = src * cur;
wire [4:0]  sh_n   = cur[3:0] == 0 ? 5'd16 : {1'b0, cur[3:0]};
wire [17:0] shr    = f_shift(IR[9:8], vcopy, sh_n);
wire [4:0]  cnt_ir = IR[9:6] == 0 ? 5'd16 : {1'b0, IR[9:6]};
wire [15:0] disp2  = {{7{IR[7]}}, IR[7:0], 1'b0};
wire [15:0] cru_sh = {cru_in, cru_val[15:1]};
wire        no_int = (IR[15:10] == 6'b001011 || IR[15:6] == 10'b0000010000) && !in_int;
wire [15:0] ldcr_v = cnt_ir <= 5'd8 ? {8'd0, src_ea[0] ? src[7:0] : src[15:8]} : src;

always_ff @(posedge clk) begin
    logic [16:0] im;
    logic [15:0] st_n;
    logic        go, mem, memw, rmode;
    logic [15:0] vv;

    cru_stb  <= 1'b0;
    dbg_inst <= 1'b0;
    go = 1'b0; mem = 1'b0; memw = 1'b0; rmode = 1'b0;
    st_n = ST;
    im = 17'd0;
    vv = 16'd0;

    if (ce && !use_cyc)      begin if (avail != 2'd3) avail <= avail + 2'd1; end
    else if (!ce && use_cyc) avail <= avail - 2'd1;
    if (lat != 0) lat <= lat - 2'd1;

    case (state)
    S_WAIT: if (use_cyc) begin
        cyc <= cyc - 7'd1;
        if (cyc == 7'd1) state <= S_RUN;
    end

    S_MEM:  begin state <= S_BUS1; lat <= 2'd3; end
    S_BUS1: if (use_cyc && ready) state <= S_BUS2;
    S_BUS2: if (use_cyc) begin
        if (!is_write) begin
            if (lobyte) cur[7:0] <= din;
            else        cur <= {din, 8'd0};
        end
        lobyte <= 1'b1;
        state  <= lobyte ? S_NEXT : S_MEM;
    end
    S_NEXT: begin
        if (uop == U_RRD) regc <= cur;          // index register
        regmode <= 1'b0;
        lobyte  <= 1'b0;
        state   <= S_RUN;
        if (uop == U_IAQ) begin
            IR   <= cur;
            upc  <= f_decode(cur);
            step <= 3'd0; dest <= 1'b0; in_int <= 1'b0;
            byteop <= f_byte(cur);
            PC   <= pc2;
            dbg_inst <= 1'b1; dbg_pc <= PC; dbg_wp <= WP; dbg_st <= ST;
        end
        else upc <= upc + 9'd1;
    end

    S_CRU: if (use_cyc) begin
        cyc <= cyc - 7'd1;
        if (cyc == 7'd1) begin
            cru_stb <= is_write;
            if (crun == 5'd1) begin
                state <= S_RUN;
                if (!is_write) cru_val <= cru_sh >> (5'd16 - count);
            end
            else begin
                crun <= crun - 5'd1;
                cyc  <= 7'd2;
                lat  <= 2'd3;
                if (is_write) state <= S_CRUN;
                else begin cru_val <= cru_sh; cru_addr <= cru_addr + 12'd2; end
            end
        end
    end
    S_CRUN: begin cru_val <= {1'b0, cru_val[15:1]}; cru_addr <= cru_addr + 12'd2; state <= S_CRU; end

    S_DIV: begin
        dv_r <= {dv_s, dv_r[14:0], 1'b0};
        dv_q <= {dv_q[14:0], dv_g};
        dv_n <= dv_n - 4'd1;
        if (dv_n == 4'd0) state <= S_DIVE;
    end
    S_DIVE: begin
        cur   <= dv_q;
        vcopy <= dv_r[31:16];
        cyc   <= 7'd64 + {1'b0, f_bits(dv_r[31:16]), 1'b0};
        state <= S_WAIT;
    end

    S_RUN: begin
        go = 1'b1;
        cyc   <= 7'd2;              // most micro-operations take two states
        state <= S_WAIT;
        case (uop)
        U_IAQ: begin
            go = 1'b0;
            if (irq && irq_level <= ST[3:0] && !no_int) begin
                upc <= P_INT; step <= 3'd0; idle <= 1'b0; in_int <= 1'b1; byteop <= 1'b0;
                vec <= irq_level;
                state <= S_RUN;
            end
            else if (idle) cyc <= 7'd1;
            else begin ea <= PC; mem = 1'b1; end
        end
        U_NOP: ;

        // operand address and data
        U_OA: begin
            logic [5:0] f;
            f = dest ? IR[11:6] : IR[5:0];
            go = 1'b0;
            state   <= S_RUN;
            dest    <= 1'b1;
            ret_upc <= upc + 9'd1;
            regno   <= f[3:0];
            ea      <= WP + {11'd0, f[3:0], 1'b0};
            case (f[5:4])
                2'd0: upc <= P_AD0;
                2'd1: upc <= P_AD1;
                2'd2: upc <= f[3:0] == 0 ? P_ADS : P_ADX;
                2'd3: upc <= byteop ? P_ADIB : P_ADIW;
            endcase
        end
        U_RET:   begin go = 1'b0; upc <= ret_upc; state <= S_RUN; end
        U_CLRR:  regc <= 16'd0;
        U_SETA:  ea <= cur;
        U_ADD1:  cur <= cur + 16'd1;
        U_SETA1: begin ea <= cur; cur <= cur + 16'd1; end
        U_PCA:   begin ea <= PC; PC <= pc2; end
        U_ADDR:  ea <= cur + regc;
        U_IMM:   begin vcopy <= cur; acopy <= ea; ea <= PC; PC <= pc2; end
        U_REG:   ea <= wreg_s;
        U_SRC:   begin src <= cur; src_ea <= ea; end

        U_RD:  mem = 1'b1;
        U_WR:  begin mem = 1'b1; memw = 1'b1; end
        U_RRD: mem = 1'b1;                                      // ea is the register
        U_RWR: begin mem = 1'b1; memw = 1'b1; rmode = 1'b1; end // ea is kept

        U_END: begin
            go = 1'b0; upc <= P_FETCH; state <= S_RUN;
        end
        U_ABORT: begin go = 1'b0; upc <= P_FETCH; state <= S_RUN; end

        // instructions
        U_ALU2: begin
            if (IR[15:13] == 3'b101 || IR[15:13] == 3'b011) begin st_n[12] = two[16]; st_n[11] = two[17]; end
            st_n = f_lae(st_n, two[15:0], 16'd0);
            if (byteop) begin
                st_n[10] = ^two[15:8];
                cur <= ea[0] ? {cur[15:8], two[15:8]} : {two[15:8], cur[7:0]};
            end
            else cur <= two[15:0];
        end
        U_ALUC: begin
            st_n = f_lae(st_n, s_b, d_b);
            if (byteop) st_n[10] = ^s_b[15:8];
        end
        U_ALUCI: st_n = f_lae(st_n, vcopy, cur);
        U_ALULI: st_n = f_lae(st_n, cur, 16'd0);
        U_ALUB:  begin cur <= PC; PC <= ea & AM; ea <= WP + 16'd22; end
        U_CTX: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin vcopy <= WP; WP <= cur & AM; ea_saved <= ea + 16'd2; ea <= (cur & AM) + 16'd30; cur <= ST; end
                3'd1: begin cur <= PC; ea <= ea - 16'd2; end
                3'd2: begin cur <= vcopy; ea <= ea - 16'd2; end
                3'd3: ea <= ea_saved;
                default: PC <= cur & AM;
            endcase
        end
        U_F3A: begin src <= cur; ea <= wreg_d; end
        U_F3B:
            if (IR[11]) begin cur <= cur ^ src; st_n = f_lae(st_n, cur ^ src, 16'd0); end
            else st_n[13] = ((IR[10] ? ~cur : cur) & src) == src;
        U_ALU1: begin cur <= one[15:0]; st_n = one[31:16]; end
        U_ABS: begin
            cur <= one[15:0]; st_n = one[31:16];
            if (cur[15]) cyc <= 7'd4;
            else begin go = 1'b0; upc <= upc + 9'd2; end
        end
        U_ALUI: begin
            ea <= acopy;
            im = {1'b0, cur} + {1'b0, vcopy};
            case (IR[6:5])
                2'd1: begin st_n[12] = im[16]; st_n[11] = (im[15] ^ cur[15]) & (im[15] ^ vcopy[15]); end
                2'd2: im = {1'b0, cur & vcopy};
                default: im = {1'b0, cur | vcopy};
            endcase
            cur <= im[15:0];
            st_n = f_lae(st_n, im[15:0], 16'd0);
        end
        U_LIMI: if (IR[8]) st_n[3:0] = cur[3:0]; else WP <= cur & AM;
        U_STST: cur <= IR[6] ? ST : WP;
        U_JUMP: begin
            step <= 3'd1;
            if (step == 0) begin
                if (!f_jump(IR[11:8], ST)) begin go = 1'b0; upc <= upc + 9'd2; end
            end
            else PC <= (PC + disp2) & AM;
        end
        U_EXT:  if (IR[7:5] == 3'd2) idle <= 1'b1;
        U_RTWP: begin
            step <= step + 3'd1;
            case (step)
                3'd0: ea <= WP + 16'd30;
                3'd1: begin st_n = cur; ea <= ea - 16'd2; state <= S_RUN; end
                3'd2: begin PC <= cur & AM; ea <= ea - 16'd2; state <= S_RUN; end
                default: WP <= cur & AM;
            endcase
        end
        U_MPY: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin src <= cur; ea <= wreg_d; end
                3'd1: begin cur <= prod[31:16]; vcopy <= prod[15:0]; cyc <= 7'd36; end
                default: begin cur <= vcopy; ea <= ea + 16'd2; end
            endcase
        end
        U_DIV: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin src <= cur; ea <= wreg_d; ea_saved <= wreg_d; end
                3'd1: begin
                    st_n[11] = !(cur < src);
                    if (cur < src) begin go = 1'b0; upc <= upc + 9'd2; end
                    vcopy <= cur; ea <= ea + 16'd2;
                end
                3'd2: begin ea <= ea_saved; dv_r <= {1'b0, vcopy, cur}; dv_q <= 16'd0; dv_n <= 4'd15; state <= S_DIV; end
                default: begin cur <= vcopy; ea <= ea + 16'd2; end
            endcase
        end
        U_SHIFT: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin ea <= wreg_s; end
                3'd1: begin
                    vcopy <= cur; ea_saved <= ea; ea <= WP;
                    cur <= {12'd0, IR[7:4]};
                    if (IR[7:4] != 0) begin go = 1'b0; upc <= upc + 9'd3; step <= 3'd3; end
                    else cyc <= 7'd4;
                end
                3'd2: cyc <= 7'd4;
                default: begin
                    cur <= shr[15:0];
                    st_n[12] = shr[16];
                    if (IR[9:8] == 2'd2) st_n[11] = shr[17];
                    st_n = f_lae(st_n, shr[15:0], 16'd0);
                    ea <= ea_saved;
                    cyc <= {1'b0, sh_n, 1'b0};
                end
            endcase
        end
        U_LDCR: begin
            step <= step + 3'd1;
            if (step == 0) ea <= WP + 16'd24;
            else begin
                count <= cnt_ir;
                if (cnt_ir <= 5'd8) begin st_n[10] = ^ldcr_v[7:0]; st_n = f_lae(st_n, {ldcr_v[7:0], 8'd0}, 16'd0); end
                else st_n = f_lae(st_n, ldcr_v, 16'd0);
                cru_val <= ldcr_v; cru_addr <= {cur[11:1], 1'b0};
            end
        end
        U_STCR: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin ea <= WP + 16'd24; state <= S_RUN; end
                3'd1: begin cru_addr <= {cur[11:1], 1'b0}; count <= cnt_ir; cru_val <= 16'd0; end
                default: begin
                    ea <= src_ea;
                    if (cnt_ir <= 5'd8) begin
                        st_n[10] = ^cru_val[7:0];
                        st_n = f_lae(st_n, {cru_val[7:0], 8'd0}, 16'd0);
                        cur <= src_ea[0] ? {src[15:8], cru_val[7:0]} : {cru_val[7:0], src[7:0]};
                        cyc <= 7'd2 + {1'b0, 5'd13 - count, 1'b0};
                    end
                    else begin
                        cur <= cru_val; st_n = f_lae(st_n, cru_val, 16'd0);
                        cyc <= 7'd2 + {1'b0, 5'd21 - count, 1'b0};
                    end
                end
            endcase
        end
        U_SBO: begin
            step <= step + 3'd1;
            if (step == 0) ea <= WP + 16'd24;
            else begin cru_val <= {15'd0, IR[8]}; vv = cur + disp2; cru_addr <= {vv[11:1], 1'b0}; count <= 5'd1; end
        end
        U_TB: begin
            step <= step + 3'd1;
            case (step)
                3'd0: ea <= WP + 16'd24;
                3'd1: begin vv = cur + disp2; cru_addr <= {vv[11:1], 1'b0}; count <= 5'd1; cru_val <= 16'd0; end
                default: st_n[13] = cru_val[0];
            endcase
        end
        U_CRUO, U_CRUI: begin is_write <= uop == U_CRUO; crun <= count; lat <= 2'd3; state <= S_CRU; end
        U_X: begin
            go = 1'b0;
            IR <= cur; upc <= f_decode(cur); step <= 3'd0; dest <= 1'b0;
            byteop <= f_byte(cur);
        end
        U_XOP: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin ea_saved <= ea; ea <= 16'h0040 + {10'd0, IR[9:6], 2'd0}; cyc <= 7'd6; end
                3'd1: begin vcopy <= WP; WP <= cur & AM; ea <= (cur & AM) + 16'h16; cur <= ea_saved; end
                3'd2: begin ea <= WP + 16'h1e; cur <= ST; end
                3'd3: begin ea <= WP + 16'h1c; cur <= PC; end
                3'd4: begin ea <= WP + 16'h1a; cur <= vcopy; end
                3'd5: begin ea <= 16'h0042 + {10'd0, IR[9:6], 2'd0}; st_n[9] = 1'b1; end
                default: PC <= cur & AM;
            endcase
        end
        U_INT: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin ea <= from_reset ? 16'd0 : {10'd0, vec, 2'd0}; if (from_reset) cyc <= 7'd4; end
                3'd1: begin acopy <= ea; vcopy <= WP; WP <= cur & AM; cur <= ST; ea <= (cur & AM) + 16'd30; end
                3'd2: begin ea <= WP + 16'd28; cur <= PC; end
                3'd3: begin ea <= WP + 16'd26; cur <= vcopy; end
                3'd4: ea <= acopy + 16'd2;
                default: begin
                    PC <= cur & AM;
                    if (!from_reset) st_n[3:0] = vec - 4'd1;
                    from_reset <= 1'b0;
                end
            endcase
        end
        default: ;
        endcase

        if (go && !mem) upc <= upc + 9'd1;
        ST <= st_n;
        if (mem) begin
            is_write <= memw;
            regmode  <= rmode;
            lobyte   <= 1'b0;
            state    <= S_MEM;
        end
    end
    default: state <= S_RUN;
    endcase

    if (reset) begin
        state <= S_RUN; upc <= P_INT; step <= 3'd0; from_reset <= 1'b1; vec <= 4'd0;
        PC <= 16'd0; WP <= 16'd0; ST <= 16'd0; IR <= 16'd0; ea <= 16'd0; idle <= 1'b0; in_int <= 1'b1;
        regmode <= 1'b0; lobyte <= 1'b0; is_write <= 1'b0; avail <= 2'd0; lat <= 2'd0; byteop <= 1'b0; dest <= 1'b0;
        cru_addr <= 12'd0; cru_val <= 16'd0;
    end
end

endmodule
