// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  TMS9995 CPU (as used on the Looping board)
//
//  The instruction sequencing and the cycle counts follow MAME's tms9995.cpp
//  (copyright Michael Zapf, BSD-3-Clause; see licenses/BSD-3-Clause-MAME.txt).
//
//  One CLKOUT cycle passes for each "ce". Internal work runs on clk and every
//  micro-operation then uses up the number of CLKOUT cycles the chip needs,
//  so the total is right as long as ce comes at least every 12 clk or so.
//
//  Bus: rd or wr is high for one CLKOUT cycle per byte (longer with ready low
//  at the end of a cycle). wr_stb marks the end of the write. There is no HOLD,
//  no INT4 and no event counter input, the board does not use them.
//============================================================================

module tms9995
(
    input  logic        clk,
    input  logic        ce,           // CLKOUT, 3 MHz
    input  logic        reset,

    output logic [15:0] addr,
    input  logic  [7:0] din,          // valid 2 clk after addr
    output logic  [7:0] dout,
    output logic        rd,
    output logic        wr,
    output logic        wr_stb,
    output logic        iaq,
    output logic        clkout,       // one clk per CLKOUT cycle that was used
    input  logic        ready,

    output logic [15:0] cru_addr,
    output logic        cru_out,
    output logic        cru_stb,
    input  logic        cru_in,

    input  logic        int1,         // level, high = INT1 pin low
    input  logic        nmi,

    output logic        dbg_inst,
    output logic [15:0] dbg_pc,
    output logic [15:0] dbg_wp,
    output logic [15:0] dbg_st
);

`include "tms99_alu.svh"
`include "tms9995_ucode.svh"

//--------------------------------------------------------------------- state
typedef enum logic [3:0] { S_RUN, S_WAIT, S_EXT, S_EXT2, S_CHIP, S_CHIP2, S_CRU, S_CRUN, S_DIV, S_DIVE, S_MEM } state_t;
state_t state;

logic [15:0] PC, WP, ST, IR, pre_IR;
logic  [8:0] upc, ret_upc;
logic  [9:0] pre_dec;
logic [15:0] ea, cur, src, vcopy, acopy, vsave, ea_add, ea_saved;
logic  [3:0] regno;
logic  [2:0] step;
logic        byteop, dest, in_pre, word;
logic  [5:0] cyc;                     // CLKOUT cycles still to use up
logic  [1:0] avail;                   // CLKOUT cycles that have passed unused
logic  [1:0] lat;
logic  [4:0] count, crun;
logic [15:0] cru_val;
logic        idle, int_go, int_nmi, int_l1, from_reset;
logic  [3:0] intmask;
logic        int1_d;
logic [15:0] flag;                    // CRU 1EE0..1EFE
logic        mid_flag;
logic [15:0] dec_val, dec_start;
logic  [1:0] dec_div;
logic        shift_nz;

wire  [5:0] uop = f_ucode(upc);

wire use_cyc = avail != 0 && ((state == S_WAIT) || (state == S_CHIP2) || (state == S_CRU && lat == 0) ||
                              (state == S_EXT2 && lat == 0));
assign clkout = use_cyc;

//------------------------------------------------------------- on-chip memory
wire onchip = (ea[15:8] == 8'hf0 && ea[7:0] < 8'hfc) || (ea[15:2] == 14'h3fff);
wire is_dec = ea[15:1] == 15'h7ffd;   // FFFA
logic [7:0] ram_h[0:127], ram_l[0:127];
logic [7:0] ram_qh, ram_ql;
logic       ram_we, ram_weh, ram_wel;
wire  [6:0] ram_a = ea[7:1];
always_ff @(posedge clk) begin
    ram_qh <= ram_h[ram_a];
    ram_ql <= ram_l[ram_a];
    if (ram_weh) ram_h[ram_a] <= cur[15:8];
    if (ram_wel) ram_l[ram_a] <= word ? cur[7:0] : cur[15:8];
end
logic is_write;
assign ram_weh = state == S_CHIP && is_write && !is_dec && (word || !ea[0]);
assign ram_wel = state == S_CHIP && is_write && !is_dec && (word ||  ea[0]);

//------------------------------------------------------------------ external
logic lobyte;
assign addr = word ? {ea[15:1], lobyte} : ea;
assign rd   = state == S_EXT2 && !is_write;
assign wr   = state == S_EXT2 &&  is_write;
assign dout = (word && lobyte) ? cur[7:0] : cur[15:8];
assign wr_stb = wr && use_cyc && ready;
assign iaq  = in_pre;

//-------------------------------------------------------------------- decode
localparam logic [8:0] P_NOPE = 9'd511;
function automatic logic [9:0] f_decode(input logic [15:0] i);   // {invalid, program}
    logic bad;
    logic [8:0] p;
    bad = 1'b0;
    p = P_NOPE;
    casez (i)
        16'b1000_????_????_????, 16'b1001_????_????_????: p = P_C;
        16'b110?_????_????_????: p = P_MOV;
        16'b01??_????_????_????, 16'b1???_????_????_????: p = P_TWO;
        16'b0010_00??_????_????, 16'b0010_01??_????_????: p = P_COC;
        16'b0010_10??_????_????: p = P_XOR;
        16'b0010_11??_????_????: p = P_XOP;
        16'b0011_00??_????_????: p = P_LDCR;
        16'b0011_01??_????_????: p = P_STCR;
        16'b0011_10??_????_????: p = P_MPY;
        16'b0011_11??_????_????: p = P_DIV;
        16'b0001_1111_????_????: p = P_TB;
        16'b0001_1110_????_????, 16'b0001_1101_????_????: p = P_SBO;
        16'b0001_????_????_????: p = P_JUMP;
        16'b0000_10??_????_????: p = P_SHIFT;
        16'b0000_0100_00??_????: p = P_BLWP;
        16'b0000_0100_01??_????: p = P_B;
        16'b0000_0100_10??_????: p = P_X;
        16'b0000_0100_11??_????, 16'b0000_0111_00??_????: p = P_CLR;
        16'b0000_0110_10??_????: p = P_BL;
        16'b0000_0111_1???_????: bad = 1'b1;
        16'b0000_01??_????_????: p = P_ONE;
        16'b0000_0010_0000_????: p = P_LI;
        16'b0000_0010_0010_????, 16'b0000_0010_0100_????, 16'b0000_0010_0110_????: p = P_IMMA;
        16'b0000_0010_1000_????: p = P_CI;
        16'b0000_0010_1010_????, 16'b0000_0010_1100_????: p = P_STST;
        16'b0000_0010_1110_????, 16'b0000_0011_0000_????: p = P_LIMI;
        16'b0000_0011_1000_0000: p = P_RTWP;
        16'h0340, 16'h0360, 16'h03a0, 16'h03c0, 16'h03e0: p = P_EXT;
        16'b0000_0001_10??_????: p = P_DIVS;
        16'b0000_0001_11??_????: p = P_MPY;
        16'b0000_0000_1000_????, 16'b0000_0000_1001_????: p = P_LST;
        default: bad = 1'b1;
    endcase
    f_decode = {bad, p};
endfunction

//------------------------------------------------------------------ division
logic [32:0] dv_r;
logic [15:0] dv_q;
logic  [3:0] dv_n;
logic        dv_sq, dv_sr;
wire  [31:0] dvd_s = {vcopy, cur};
wire  [31:0] dvd_a = dvd_s[31] ? -dvd_s : dvd_s;
wire  [15:0] src_a = src[15] ? -src : src;
wire  [31:0] lim_same = {1'b0, src_a, 15'd0} - 32'd1;           // same signs
wire  [31:0] lim_diff = lim_same + {16'd0, src_a};              // different signs
wire         divs_ov = src == 0 || (dvd_a > ((dvd_s[31] == src[15]) ? lim_same : lim_diff));
wire  [15:0] dv_div = dv_sq_en ? src_a : src;
logic        dv_sq_en;
wire  [16:0] dv_t1 = {dv_r[31:15]};
wire         dv_g1 = dv_t1 >= {1'b0, dv_div};
wire  [16:0] dv_s1 = dv_g1 ? dv_t1 - {1'b0, dv_div} : dv_t1;

function automatic logic [4:0] f_bits(input logic [15:0] v);
    f_bits = 5'd0;
    for (int i = 0; i < 16; i++) if (v[i]) f_bits = 5'(i + 1);
endfunction

//--------------------------------------------------------------------- shift
// result, carry, overflow of a shift by 1..16
function automatic logic [17:0] f_shift(input logic [1:0] op, input logic [15:0] v, input logic [4:0] n);
    logic [15:0] x;
    logic c, o;
    x = v; c = 1'b0; o = 1'b0;
    for (int i = 0; i < 16; i++) if (5'(i) < n) begin
        case (op)
            2'd0: begin c = x[0];  x = {x[15], x[15:1]}; end    // SRA
            2'd1: begin c = x[0];  x = {1'b0, x[15:1]}; end     // SRL
            2'd2: begin c = x[15]; o |= x[15] ^ x[14]; x = {x[14:0], 1'b0}; end // SLA
            2'd3: begin c = x[0];  x = {x[0], x[15:1]}; end     // SRC
        endcase
    end
    f_shift = {o, c, x};
endfunction

//------------------------------------------------------------- combinational
wire [15:0] wreg_s = WP + {11'd0, IR[3:0], 1'b0};
wire [15:0] wreg_d = WP + {11'd0, IR[9:6], 1'b0};
wire [15:0] pc2    = {PC[15:1] + 15'd1, 1'b0};
wire [17:0] two    = f_two(IR[15:13], src, cur);
wire [31:0] one    = f_one(IR[9:6], cur, ST);
wire signed [16:0] ma = {IR[13] ? 1'b0 : src[15], src};         // MPY 0011.., MPYS 0000..
wire signed [16:0] mb = {IR[13] ? 1'b0 : cur[15], cur};
wire [33:0] prod   = ma * mb;
wire [4:0]  sh_n   = cur[3:0] == 0 ? 5'd16 : {1'b0, cur[3:0]};
wire [17:0] shr    = f_shift(IR[9:8], vcopy, sh_n);
wire [4:0]  cnt_ir = IR[9:6] == 0 ? 5'd16 : {1'b0, IR[9:6]};
wire [9:0]  dec_cur = f_decode(cur);
wire [15:0] disp2  = {{7{IR[7]}}, IR[7:0], 1'b0};
wire        cru_int = cru_addr[15:5] == 11'b0001_1110_111;      // 1EE0-1EFE
wire        cru_mid = cru_addr == 16'h1fda;
wire        cru_bit = cru_int ? flag[cru_addr[4:1]] : cru_mid ? mid_flag : cru_in;
wire [15:0] cru_sh  = {cru_bit, cru_val[15:1]};
wire [15:0] cru_end = cru_sh >> (5'd16 - count);
wire        int1_req = (int1 | flag[2]) && ST[3:0] >= 4'd1;
wire        dec_req  = flag[3] && ST[3:0] >= 4'd3;
wire        no_int   = (IR[15:10] == 6'b001011 || IR[15:6] == 10'b0000010000) && !in_int; // after XOP, BLWP
logic       in_int;

always_ff @(posedge clk) begin
    logic [16:0] im;
    logic [15:0] st_n;
    logic        go;            // advance upc
    logic        start_int;
    logic        next_inst;
    logic [15:0] n_ir;
    logic [15:0] vec;
    logic        mem, memw, memword;

    cru_stb  <= 1'b0;
    dbg_inst <= 1'b0;
    go = 1'b0; start_int = 1'b0; next_inst = 1'b0; n_ir = pre_IR; vec = 16'd0;
    mem = 1'b0; memw = 1'b0; memword = 1'b0;
    st_n = ST;

    if (ce && !use_cyc)      begin if (avail != 2'd3) avail <= avail + 2'd1; end
    else if (!ce && use_cyc) avail <= avail - 2'd1;

    if (lat != 0) lat <= lat - 2'd1;

    int1_d <= int1;
    if (int1 && !int1_d) flag[2] <= 1'b1;

    // decrementer, counts every 4th CLKOUT
    if (use_cyc && !flag[0] && flag[1]) begin
        dec_div <= dec_div + 2'd1;
        if (dec_div == 2'd3 && dec_start != 0) begin
            dec_val <= dec_val - 16'd1;
            if (dec_val == 16'd1) begin dec_val <= dec_start; flag[3] <= 1'b1; end
        end
    end

    case (state)
    //------------------------------------------------------------------------
    S_WAIT: if (use_cyc) begin
        cyc <= cyc - 6'd1;
        if (cyc == 6'd1) state <= S_RUN;
    end

    //---------------------------------------------------------------- memory
    S_MEM:  state <= (onchip || is_dec) ? S_CHIP : S_EXT;
    S_CHIP: begin                               // RAM address is set, write happens
        if (is_write && is_dec) begin
            dec_val   <= word ? cur : {2{cur[15:8]}};
            dec_start <= word ? cur : {2{cur[15:8]}};
        end
        state <= S_CHIP2;
    end
    S_CHIP2: if (use_cyc) begin
        if (!is_write) begin
            if (is_dec) cur <= word ? dec_val : ea[0] ? {dec_val[7:0], 8'd0} : {dec_val[15:8], 8'd0};
            else        cur <= word ? {ram_qh, ram_ql} : ea[0] ? {ram_ql, 8'd0} : {ram_qh, 8'd0};
        end
        state <= S_RUN;
    end
    S_EXT: begin state <= S_EXT2; lat <= 2'd3; end
    S_EXT2: if (use_cyc && ready) begin
        if (!is_write) begin
            if (word && lobyte) cur[7:0] <= din;
            else                cur <= {din, 8'd0};
        end
        if (word && !lobyte) begin lobyte <= 1'b1; state <= S_EXT; end
        else state <= S_RUN;
    end

    //------------------------------------------------------------------- CRU
    S_CRU: if (use_cyc) begin
        cyc <= cyc - 6'd1;
        if (cyc == 6'd1) begin
            if (is_write) begin
                if (cru_mid) mid_flag <= cru_val[0];
                else if (cru_int && cru_addr[4:1] != 4'd2 && cru_addr[4:1] != 4'd3 && cru_addr[4:1] != 4'd4) flag[cru_addr[4:1]] <= cru_val[0];
                cru_stb <= 1'b1;
            end
            if (crun == 5'd1) begin
                state <= S_RUN;
                if (!is_write) cru_val <= cru_end;
            end
            else begin
                crun <= crun - 5'd1;
                cyc  <= 6'd2;
                lat  <= 2'd3;
                if (!is_write) begin cru_val <= cru_sh; cru_addr <= cru_addr + 16'd2; end
                else state <= S_CRUN;           // keeps the address for the strobe
            end
        end
    end
    S_CRUN: begin cru_val <= {1'b0, cru_val[15:1]}; cru_addr <= cru_addr + 16'd2; state <= S_CRU; end

    //-------------------------------------------------------------- division
    S_DIV: begin
        dv_r <= {dv_s1, dv_r[14:0], 1'b0};
        dv_q <= {dv_q[14:0], dv_g1};
        dv_n <= dv_n - 4'd1;
        if (dv_n == 4'd0) state <= S_DIVE;
    end
    S_DIVE: begin
        // dv_r[32:16] is the remainder
        cur   <= dv_sq ? -dv_q : dv_q;
        vcopy <= dv_sr ? -dv_r[31:16] : dv_r[31:16];
        cyc   <= 6'd1 + {1'b0, f_bits(dv_sr ? -dv_r[31:16] : dv_r[31:16])};
        state <= S_WAIT;
    end

    //------------------------------------------------------ micro-operations
    S_RUN: begin
        go = 1'b1;
        case (uop)
        U_NOP: begin cyc <= 6'd1; state <= S_WAIT; end

        // operand address derivation
        U_OA: begin
            logic [5:0] f;
            f = dest ? IR[11:6] : IR[5:0];
            go = 1'b0;
            dest    <= 1'b1;
            ret_upc <= upc + 9'd1;
            regno   <= f[3:0];
            ea      <= WP + {11'd0, f[3:0], 1'b0};
            src     <= cur;
            cur     <= WP + {11'd0, f[3:0], 1'b0};
            ea_add  <= 16'd0;
            case (f[5:4])
                2'd0: upc <= P_AD0;
                2'd1: upc <= P_AD1;
                2'd2: if (f[3:0] == 0) begin upc <= P_ADS; ea <= PC; PC <= pc2; end
                      else upc <= P_ADX;
                2'd3: upc <= P_ADI;
            endcase
        end
        U_RET:  begin go = 1'b0; upc <= ret_upc; ea <= cur + ea_add; end
        U_RETS: begin go = 1'b0; upc <= ret_upc; ea <= ea_saved; end
        U_INCR: begin
            ea_saved <= cur;
            cur <= cur + (byteop ? 16'd1 : 16'd2);
            ea  <= WP + {11'd0, regno, 1'b0};
            cyc <= 6'd1; state <= S_WAIT;
        end
        U_INDX: begin ea_add <= cur; ea <= PC; PC <= pc2; cyc <= 6'd1; state <= S_WAIT; end
        U_IMM:  begin ea_saved <= wreg_s; ea <= PC; src <= cur; PC <= pc2; end

        // memory
        U_RD:   begin mem = 1'b1; memword = !byteop; end
        U_WR:   begin mem = 1'b1; memword = !byteop; memw = 1'b1; end
        U_RDW:  begin mem = 1'b1; memword = 1'b1; end
        U_WRW:  begin mem = 1'b1; memword = 1'b1; memw = 1'b1; end

        // prefetch and interrupt check
        U_PRE, U_PREN, U_ABORT: begin
            if (!in_pre) begin
                if (uop != U_PREN && nmi) begin
                    int_go <= 1'b1; int_nmi <= 1'b1; idle <= 1'b0; PC <= pc2;
                    if (uop == U_ABORT) begin go = 1'b0; upc <= P_ENDS; end
                end
                else if (uop != U_PREN && !no_int && (int1_req || dec_req)) begin
                    int_go <= 1'b1; int_nmi <= 1'b0; int_l1 <= int1_req; idle <= 1'b0; PC <= pc2;
                    if (uop == U_ABORT) begin go = 1'b0; upc <= P_ENDS; end
                end
                else if (uop != U_PREN && idle) begin
                    go = 1'b0; cyc <= 6'd1; state <= S_WAIT;
                end
                else begin
                    go = 1'b0;
                    in_pre <= 1'b1;
                    acopy <= ea; vsave <= cur;
                    ea <= PC;
                    mem = 1'b1; memword = 1'b1;
                    int_go <= 1'b0;
                end
            end
            else begin
                in_pre <= 1'b0;
                pre_IR <= cur;
                pre_dec <= dec_cur;
                ea <= acopy; cur <= vsave;
                PC <= pc2;
                if (uop == U_ABORT) begin go = 1'b0; upc <= P_ENDS; end
            end
        end
        U_END: begin
            go = 1'b0;
            if (int_go) start_int = 1'b1;
            else        next_inst = 1'b1;
        end

        // instructions
        U_ALU2: begin
            cur <= two[15:0];
            if (IR[13] && !IR[14] || IR[15:13] == 3'b011) begin st_n[12] = two[16]; st_n[11] = two[17]; end
            st_n = f_lae(st_n, two[15:0], 16'd0);
            if (byteop) st_n[10] = ^two[15:8];
        end
        U_MOV: begin
            cur <= src;
            st_n = f_lae(st_n, src, 16'd0);
            if (byteop) st_n[10] = ^src[15:8];
        end
        U_ALUC: begin
            st_n = f_lae(st_n, src, cur);
            if (byteop) st_n[10] = ^src[15:8];
        end
        U_ALUCI: st_n = f_lae(st_n, src, cur);
        U_ALUB:  begin cur <= PC; PC <= {ea[15:1], 1'b0}; ea <= WP + 16'd22; end
        U_CTX: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin vcopy <= WP; WP <= {cur[15:1], 1'b0}; ea_saved <= ea + 16'd2; ea <= {cur[15:1], 1'b0} + 16'd30; cur <= ST; end
                3'd1: begin cur <= PC; ea <= ea - 16'd2; end
                3'd2: begin cur <= vcopy; ea <= ea - 16'd2; end
                3'd3: ea <= ea_saved;
                default: begin PC <= {cur[15:1], 1'b0}; state <= S_RUN; end
            endcase
        end
        U_F3A: begin src <= cur; ea <= wreg_d; end
        U_F3B:
            if (IR[11]) begin cur <= cur ^ src; st_n = f_lae(st_n, cur ^ src, 16'd0); end
            else st_n[13] = ((IR[10] ? ~cur : cur) & src) == src;
        U_ALU1: begin
            cur <= one[15:0]; st_n = one[31:16];
            if (IR[9:6] == 4'hb) begin cyc <= 6'd10; state <= S_WAIT; end
        end
        U_ALUI: begin
            ea <= ea_saved;
            im = {1'b0, cur} + {1'b0, src};
            case (IR[6:5])
                2'd1: begin st_n[12] = im[16]; st_n[11] = (im[15] ^ cur[15]) & (im[15] ^ src[15]); end
                2'd2: im = {1'b0, cur & src};
                default: im = {1'b0, cur | src};
            endcase
            cur <= im[15:0];
            st_n = f_lae(st_n, im[15:0], 16'd0);
        end
        U_ALULI: begin ea <= ea_saved; st_n = f_lae(st_n, cur, 16'd0); end
        U_LIMI:
            if (IR[8]) begin st_n[3:0] = cur[3:0]; cyc <= 6'd1; state <= S_WAIT; end
            else WP <= {cur[15:1], 1'b0};
        U_LST:
            if (!IR[4]) begin st_n = cur; cyc <= 6'd1; state <= S_WAIT; end
            else WP <= {cur[15:1], 1'b0};
        U_STST: begin ea <= wreg_s; cur <= IR[6] ? ST : WP; end
        U_JUMP: if (f_jump(IR[11:8], ST)) PC <= PC + disp2;
        U_EXT: begin
            if (IR[7:5] == 3'd2) idle <= 1'b1;
            if (IR[7:5] == 3'd3) st_n[3:0] = 4'd0;
        end
        U_RTWP: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin ea <= WP + 16'd30; cyc <= 6'd1; state <= S_WAIT; end
                3'd1: begin st_n = cur; ea <= ea - 16'd2; end
                3'd2: begin PC <= {cur[15:1], 1'b0}; ea <= ea - 16'd2; end
                default: WP <= {cur[15:1], 1'b0};
            endcase
        end
        U_MPY: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin src <= cur; ea <= IR[13] ? wreg_d : WP; cyc <= 6'd1; state <= S_WAIT; end
                3'd1: begin cur <= prod[31:16]; vcopy <= prod[15:0]; cyc <= IR[13] ? 6'd17 : 6'd16; state <= S_WAIT; end
                default: begin ea <= ea + 16'd2; cur <= vcopy; end
            endcase
        end
        U_DIV: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin src <= cur; ea <= wreg_d; acopy <= wreg_d; ea_saved <= wreg_d; end
                3'd1: begin
                    st_n[11] = !(cur < src);
                    if (cur < src) begin go = 1'b0; upc <= upc + 9'd2; end
                    vcopy <= cur; ea <= ea + 16'd2;
                end
                3'd2: begin
                    ea <= ea_saved;
                    dv_r <= {1'b0, vcopy, cur}; dv_q <= 16'd0; dv_n <= 4'd15; dv_sq <= 1'b0; dv_sr <= 1'b0; dv_sq_en <= 1'b0;
                    state <= S_DIV;
                end
                default: begin cur <= vcopy; ea <= ea + 16'd2; end
            endcase
        end
        U_DIVS: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin src <= cur; ea <= WP; end
                3'd1: begin vcopy <= cur; ea <= ea + 16'd2; end
                3'd2: begin st_n[11] = divs_ov; if (!divs_ov) begin go = 1'b0; upc <= upc + 9'd2; end end
                3'd3: begin
                    ea <= WP;
                    dv_r <= {1'b0, dvd_a}; dv_q <= 16'd0; dv_n <= 4'd15; dv_sq <= dvd_s[31] ^ src[15]; dv_sr <= dvd_s[31]; dv_sq_en <= 1'b1;
                    state <= S_DIV;
                end
                default: begin cur <= vcopy; ea <= ea + 16'd2; state <= S_RUN; end
            endcase
        end
        U_SHIFT: begin
            step <= step + 3'd1;
            state <= S_WAIT;
            if (step == 0) begin
                vcopy <= cur; ea_saved <= ea; ea <= WP;
                cur <= {12'd0, IR[7:4]};
                if (IR[7:4] != 0) begin go = 1'b0; upc <= upc + 9'd2; end
                cyc <= 6'd2;
            end
            else begin
                cur <= shr[15:0];
                st_n[12] = shr[16];
                if (IR[9:8] == 2'd2) st_n[11] = shr[17];
                st_n = f_lae(st_n, shr[15:0], 16'd0);
                ea <= ea_saved;
                cyc <= {1'b0, sh_n};
            end
        end
        U_LDCR: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin count <= cnt_ir; byteop <= cnt_ir < 5'd9; end
                3'd1: begin
                    st_n = f_lae(st_n, cur, 16'd0);
                    if (byteop) st_n[10] = ^cur[15:8];
                    cru_val <= byteop ? {8'd0, cur[15:8]} : cur;
                    ea <= WP + 16'd24;
                end
                default: cru_addr <= {cur[15:1], 1'b0};
            endcase
        end
        U_STCR: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin count <= cnt_ir; byteop <= cnt_ir < 5'd9; end
                3'd1: begin ea_saved <= ea; ea <= WP + 16'd24; end
                3'd2: begin cru_addr <= {cur[15:1], 1'b0}; cru_val <= 16'd0; end
                default: begin
                    ea <= ea_saved;
                    st_n = f_lae(st_n, cru_val, 16'd0);
                    if (byteop) begin st_n[10] = ^cru_val[7:0]; cur <= {cru_val[7:0], 8'd0}; end
                    else cur <= cru_val;
                    cyc <= byteop ? 6'd13 : 6'd21;
                end
            endcase
        end
        U_SBO: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            if (step == 0) ea <= WP + 16'd24;
            else begin cru_val <= {15'd0, IR[8]}; cru_addr <= {cur[15:1], 1'b0} + disp2; count <= 5'd1; end
        end
        U_TB: begin
            step <= step + 3'd1;
            case (step)
                3'd0: begin ea <= WP + 16'd24; cyc <= 6'd1; state <= S_WAIT; end
                3'd1: begin cru_addr <= {cur[15:1], 1'b0} + disp2; count <= 5'd1; cru_val <= 16'd0; cyc <= 6'd1; state <= S_WAIT; end
                default: st_n[13] = cru_val[0];
            endcase
        end
        U_CRUO, U_CRUI: begin is_write <= uop == U_CRUO; crun <= count; cyc <= 6'd2; lat <= 2'd3; state <= S_CRU; end
        U_X: begin
            // the instruction word replaces the current one
            cyc <= 6'd1; state <= S_WAIT;
            next_inst = 1'b1; n_ir = cur; go = 1'b0;
        end
        U_XOP: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin ea_saved <= ea; ea <= 16'h0040 + {10'd0, IR[9:6], 2'd0}; end
                3'd1: begin vcopy <= WP; WP <= {cur[15:1], 1'b0}; ea <= {cur[15:1], 1'b0} + 16'h16; cur <= ea_saved; end
                3'd2: begin ea <= WP + 16'h1e; cur <= ST; end
                3'd3: begin ea <= WP + 16'h1c; cur <= PC; end
                3'd4: begin ea <= WP + 16'h1a; cur <= vcopy; end
                3'd5: ea <= 16'h0042 + {10'd0, IR[9:6], 2'd0};
                default: begin PC <= {cur[15:1], 1'b0}; st_n[9] = 1'b1; state <= S_RUN; end
            endcase
        end
        U_INT: begin
            step <= step + 3'd1;
            cyc <= 6'd1; state <= S_WAIT;
            case (step)
                3'd0: begin PC <= PC - 16'd2; ea_saved <= ea; end
                3'd1: begin src <= WP; WP <= {cur[15:1], 1'b0}; cur <= ST; ea <= {cur[15:1], 1'b0} + 16'd30; cyc <= 6'd2; end
                3'd2: begin ea <= WP + 16'd28; cur <= PC; end
                3'd3: begin ea <= WP + 16'd26; cur <= src; end
                3'd4: ea <= ea_saved + 16'd2;
                default: begin
                    PC <= {cur[15:1], 1'b0};
                    st_n = {ST[15:9] & {7{~from_reset}}, 5'd0, intmask};
                    from_reset <= 1'b0;
                    state <= S_RUN;
                end
            endcase
        end
        default: ;
        endcase

        if (go) upc <= upc + 9'd1;
        ST <= st_n;

        if (mem) begin
            word     <= memword;
            is_write <= memw;
            lobyte   <= 1'b0;
            state    <= S_MEM;
        end
    end
    default: state <= S_RUN;
    endcase

    if (next_inst) begin
        logic [9:0] d;
        d = uop == U_X ? dec_cur : pre_dec;
        IR     <= n_ir;
        step   <= 3'd0;
        dest   <= 1'b0;
        in_int <= 1'b0;
        ea     <= WP + {11'd0, n_ir[3:0], 1'b0};
        byteop <= (n_ir[15:14] != 2'b00) && n_ir[12];
        upc    <= d[8:0];
        if (d[9]) begin mid_flag <= 1'b1; start_int = 1'b1; end
        else begin
            dbg_inst <= 1'b1;
            dbg_pc <= PC - 16'd2; dbg_wp <= WP; dbg_st <= ST;
        end
    end

    if (start_int) begin
        int_go  <= 1'b0;
        in_int  <= 1'b1;
        step    <= 3'd0;
        byteop  <= 1'b0;
        upc     <= P_INT;
        if (next_inst)        begin vec = 16'h0008; intmask <= 4'd1; PC <= pc2; end   // MID
        else if (int_nmi)     begin vec = 16'hfffc; intmask <= 4'd0; end
        else if (int_l1)   begin vec = 16'h0004; intmask <= 4'd0; flag[2] <= 1'b0; end
        else                  begin vec = 16'h000c; intmask <= 4'd2; flag[3] <= 1'b0; end
        ea <= vec;
    end

    if (reset) begin
        state <= S_RUN; upc <= P_INT; step <= 3'd0; ea <= 16'd0; byteop <= 1'b0;
        from_reset <= 1'b1; intmask <= 4'd0; ST <= 16'd0; IR <= 16'd0; in_int <= 1'b1;
        PC <= 16'd0; WP <= 16'd0; idle <= 1'b0; int_go <= 1'b0; int_nmi <= 1'b0; in_pre <= 1'b0;
        flag <= 16'd0; mid_flag <= 1'b0; avail <= 2'd0; lat <= 2'd0; cyc <= 6'd0;
        dec_div <= 2'd0; dec_val <= 16'd0; dec_start <= 16'd0; int1_d <= 1'b0; dest <= 1'b0;
        dv_sq_en <= 1'b0; word <= 1'b0; is_write <= 1'b0; lobyte <= 1'b0;
        cru_addr <= 16'd0; cru_val <= 16'd0;
    end
end

assign cru_out = cru_val[0];

endmodule
