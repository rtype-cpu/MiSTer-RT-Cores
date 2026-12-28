// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  TMS5220 speech synthesizer, parallel port only, no speech ROM connected
//
//  Follows MAME's tms5220.cpp (copyright Frank Palazzolo, Aaron Giles,
//  Jonathan Gevaryahu, Raphael Nabet, Couriersud, Michael Zapf,
//  BSD-3-Clause; see licenses/BSD-3-Clause-MAME.txt), sample for sample.
//
//  One output sample per 80 "ce". wr and rd stay high for the whole bus
//  access. ready goes low for 16 "ce" and, with a full FIFO, until there is
//  room again. NO_WAITS = 1 takes the byte at once at the end of the access.
//============================================================================

module tms5220
#(parameter NO_WAITS = 0)
(
    input  logic        clk,
    input  logic        ce,           // chip clock, 640 kHz
    input  logic        reset,

    input  logic        wr,
    input  logic        wr_stb,       // end of the write
    input  logic  [7:0] din,
    input  logic        rd,
    input  logic        rd_stb,       // end of the read
    output logic  [7:0] dout,
    output logic        ready,
    output logic        irq_n,

    output logic signed [7:0] sound,
    output logic        sample        // one clk per new sample
);

`include "tms5220_rom.svh"

typedef enum logic [4:0] {
    S_IDLE, S_UPD, S_WR, S_WR2, S_CMD, S_SMP, S_PF, S_BITS, S_PFE, S_REP, S_PFP, S_PFK, S_PF_END,
    S_PARM, S_PARM2, S_EXC, S_LFSR, S_LAT0, S_LAT1, S_LAT2, S_LAT3, S_LAT4, S_LAT5, S_OUT, S_CNT, S_L4
} state_t;
state_t st, ret;

//--------------------------------------------------------------------- state
logic [7:0] fifo[0:15];
logic [3:0] head, tail;
logic [4:0] count;
logic [2:0] taken;
logic       SPEN, DDIS, TALK, TALKD, prev_ts, BL, BE, irq, old_bl;
logic       zpar, uv_zpar, OLDE, OLDP, inhibit, pitch_zero;
logic       cmd_busy, data_wait, rdb, rdb_read;
logic [7:0] cmd, wdata;
logic [3:0] ne;                       // new frame: energy, pitch, K indexes
logic [5:0] np;
logic [4:0] nk[0:9];
logic [6:0] ce_, pe_;                 // current and previous energy
logic [7:0] cp;
logic signed [9:0] ck[0:9];
logic [2:0] ip;
logic [3:0] pc;
logic [1:0] sub;
logic [8:0] pcount;
logic [12:0] rng;
logic signed [18:0] x[0:9];
logic signed [18:0] u;

wire ts = SPEN || TALKD;
assign irq_n = !irq;
wire  [7:0] status = rdb ? 8'hff : {ts, BL, BE, 5'd0};
logic [7:0] rdata;
assign dout  = NO_WAITS ? status : rdata;

//--------------------------------------------------------------- bus interface
logic [4:0] rcnt;                     // clocks until the access is served
logic       acc_d, served;
wire        acc = wr || rd;
logic       do_wr, do_rd;
assign ready = NO_WAITS ? 1'b1 : (acc && served);

//------------------------------------------------------------------ registers
logic  [6:0] div;
logic        due;
logic  [2:0] nb;                      // bits still to read
logic  [5:0] bits;
logic  [3:0] ki;
logic  [4:0] n;
logic        rep;
logic signed  [9:0] ma;
logic signed [14:0] mb;
logic signed [24:0] mp;
always_ff @(posedge clk) mp <= ma * mb;
wire signed [15:0] mm = 16'(mp >>> 9);

function automatic logic [2:0] f_kbits(input logic [3:0] i);
    f_kbits = i < 4'd2 ? 3'd5 : i < 4'd7 ? 3'd4 : 3'd3;
endfunction
function automatic logic [1:0] f_shift(input logic [2:0] i);
    case (i)
        3'd0:             f_shift = 2'd0;
        3'd1, 3'd2, 3'd3: f_shift = 2'd3;
        3'd4, 3'd5:       f_shift = 2'd2;
        3'd6, 3'd7:       f_shift = 2'd1;
    endcase
endfunction

// parameter interpolation
logic signed [10:0] tgt, cur;
logic signed [11:0] diff;
logic signed [10:0] upd;
wire         inh = inhibit && ip != 0;
wire   [7:0] kaddr = T_KBASE[pc - 4'd2] + {3'd0, nk[pc - 4'd2]};
always_comb begin
    diff = tgt - cur;
    upd  = inh ? cur : cur + 11'(diff >>> f_shift(ip));
end

// output of the lattice: 15 bits, then limited to 12 for the converter
wire signed [14:0] s15 = u[14:0];
wire signed  [7:0] s8  = s15 > 15'sd2047 ? 8'sd127 : s15 < -15'sd2048 ? -8'sd128 : s15[11:4];

// status flags after a change of the FIFO or the talk latches
wire u_bl   = count <= 5'd8;
wire u_be   = count == 5'd0;
wire u_stop = u_be && DDIS;
wire u_ts   = (SPEN && !u_stop) || TALKD;

task automatic silence;               // state after a speak command
    zpar <= 1'b1;
    uv_zpar <= 1'b1;
    OLDE <= 1'b1;
    OLDP <= 1'b1;
    ne <= '0;
    np <= '0;
    for (int i = 0; i < 10; i++) nk[i] <= i < 4 ? 5'h00 : i < 7 ? 5'h0f : 5'h07;
endtask

task automatic chip_reset;
    head <= '0; tail <= '0; count <= '0; taken <= '0;
    SPEN <= 1'b0; DDIS <= 1'b0; TALK <= 1'b0; TALKD <= 1'b0; prev_ts <= 1'b0;
    BL <= 1'b1; BE <= 1'b1; irq <= 1'b0; rdb <= 1'b0; cmd_busy <= 1'b0;
    ne <= '0; np <= '0; ce_ <= '0; pe_ <= '0; cp <= '0;
    zpar <= 1'b0; uv_zpar <= 1'b0; inhibit <= 1'b1; pitch_zero <= 1'b0;
    OLDE <= 1'b1; OLDP <= 1'b1;
    ip <= '0; pc <= '0; sub <= '0; pcount <= '0; rng <= 13'h1fff;
    for (int i = 0; i < 10; i++) begin nk[i] <= '0; ck[i] <= '0; x[i] <= '0; end
endtask

always_ff @(posedge clk) begin
    sample <= 1'b0;
    if (ce) begin
        div <= div + 7'd1;
        if (div == 7'd79) begin div <= '0; due <= 1'b1; end
    end

    //--- bus
    acc_d <= acc;
    if (NO_WAITS) begin
        if (wr_stb) begin wdata <= din; do_wr <= 1'b1; end
        if (rd_stb) do_rd <= 1'b1;
    end
    else begin
        if (!acc) served <= 1'b0;
        else if (!acc_d) rcnt <= rd ? 5'd8 : 5'd16;      // a read takes 13 us
        else if (rcnt != 0) begin
            if (ce) begin
                rcnt <= rcnt - 5'd1;
                if (rcnt == 5'd1) begin
                    if (rd) do_rd <= 1'b1;
                    else begin wdata <= din; do_wr <= 1'b1; end
                end
            end
        end
    end

    // while /RS stays low the status bits on the bus stay live
    if (rd && served && !rdb_read) rdata <= status;

    case (st)
        S_IDLE: begin
            if (do_rd) begin
                do_rd  <= 1'b0;
                served <= 1'b1;
                rdata  <= status;
                rdb_read <= rdb;
                if (rdb) rdb <= 1'b0; else irq <= 1'b0;
            end
            else if (do_wr && !cmd_busy && (NO_WAITS || !(DDIS && count[4]))) begin
                do_wr  <= 1'b0;
                served <= 1'b1;
                if (DDIS) begin if (!count[4]) st <= S_WR; end
                else begin cmd <= wdata; st <= S_CMD; end
            end
            else if (due) begin due <= 1'b0; st <= S_SMP; end
        end

        //--- a byte for the FIFO
        S_WR: begin
            fifo[tail] <= wdata;
            tail   <= tail + 4'd1;
            count  <= count + 5'd1;
            old_bl <= BL;
            ret    <= S_WR2;
            st     <= S_UPD;
        end
        S_WR2: begin
            if (!SPEN && old_bl && !BL) begin
                silence();
                SPEN <= 1'b1;
                TALK <= 1'b1;
            end
            st <= S_IDLE;
        end

        //--- a command byte
        S_CMD: begin
            cmd_busy <= 1'b0;
            ret <= S_IDLE;
            st  <= S_UPD;
            case (cmd[6:4])
                3'd1: if (ts) cmd_busy <= 1'b1; else rdb <= 1'b1;
                3'd3: if (ts) cmd_busy <= 1'b1; else rdb <= 1'b0;
                3'd4: if (ts) cmd_busy <= 1'b1;
                3'd5: begin silence(); SPEN <= 1'b1; TALK <= 1'b1; DDIS <= 1'b0; end
                3'd6: begin
                    silence();
                    head <= '0; tail <= '0; count <= '0; taken <= '0;
                    DDIS <= 1'b1;
                    rdb  <= 1'b0;
                end
                3'd7: chip_reset();
                default: ;
            endcase
        end

        //--- flags and interrupt
        S_UPD: begin
            BL <= u_bl;
            BE <= u_be;
            if (u_stop) begin SPEN <= 1'b0; TALK <= 1'b0; end
            if ((u_bl && !BL) || (u_be && !BE)) irq <= 1'b1;
            prev_ts <= u_ts;
            st <= ret;
            if (prev_ts && !u_ts) begin
                irq  <= 1'b1;
                DDIS <= 1'b0;
                if (cmd_busy) st <= S_CMD;
            end
        end

        //--- one sample
        S_SMP: begin
            if (!TALKD) st <= S_CNT;
            else if (ip == 3'd0 && pc == 4'd12 && sub == 2'd1) st <= S_PF;
            else if (sub == 2'd2 && pc != 4'd12) st <= S_PARM;
            else st <= S_EXC;
        end

        // new frame
        S_PF: begin
            uv_zpar <= 1'b0;
            zpar    <= 1'b0;
            nb  <= 3'd4;
            ret <= S_PFE;
            st  <= (DDIS && BE) ? S_PF_END : S_BITS;
        end
        S_BITS: begin
            // without a speech ROM the input floats high
            bits <= {bits[4:0], DDIS ? (count != 0 && fifo[head][taken]) : 1'b1};
            nb   <= nb - 3'd1;
            if (nb == 3'd1) st <= ret;
            if (DDIS) begin
                taken <= taken + 3'd1;
                if (&taken && count != 0) begin
                    count <= count - 5'd1;
                    head  <= head + 4'd1;
                    // S_UPD in place: the talk status cannot end here
                    BL <= count <= 5'd9;
                    if (count == 5'd9) irq <= 1'b1;
                    if (count == 5'd1) begin
                        BE <= 1'b1; irq <= 1'b1; SPEN <= 1'b0; TALK <= 1'b0;
                    end
                end
            end
        end
        S_PFE: begin
            ne  <= bits[3:0];
            nb  <= 3'd1;              // repeat bit
            ret <= S_REP;
            st  <= ((DDIS && BE) || bits[3:0] == 4'd0 || bits[3:0] == 4'd15) ? S_PF_END : S_BITS;
        end
        S_REP: begin
            rep <= bits[0];
            nb  <= 3'd6;              // pitch
            ret <= S_PFP;
            st  <= S_BITS;
        end
        S_PFP: begin
            np <= bits;
            uv_zpar <= bits == 6'd0;
            ki  <= '0;
            nb  <= f_kbits(4'd0);
            ret <= S_PFK;
            st  <= ((DDIS && BE) || rep) ? S_PF_END : S_BITS;
        end
        S_PFK: begin
            nk[ki] <= bits[4:0] & (ki < 4'd2 ? 5'h1f : ki < 4'd7 ? 5'h0f : 5'h07);
            ki  <= ki + 4'd1;
            nb  <= f_kbits(ki + 4'd1);
            ret <= S_PFK;
            st  <= ((DDIS && BE) || ki == 4'd9 || (ki == 4'd3 && np == 6'd0)) ? S_PF_END : S_BITS;
        end
        S_PF_END: begin
            inhibit <= (OLDP != (np == 6'd0)) || (OLDE && ne != 4'd0) || (OLDP && ne == 4'd0);
            if (ne == 4'd15) begin SPEN <= 1'b0; TALK <= 1'b0; end
            ret <= S_EXC;
            st  <= S_UPD;
        end

        // interpolation, one parameter per PC
        S_PARM: begin
            case (pc)
                4'd0:    begin tgt <= {4'd0, T_ENERGY[ne]}; cur <= {4'd0, ce_}; end
                4'd1:    begin tgt <= {3'd0, T_PITCH[np]};  cur <= {3'd0, cp};  end
                default: begin tgt <= 11'(T_K[kaddr]);      cur <= 11'(ck[pc - 4'd2]); end
            endcase
            st <= S_PARM2;
        end
        S_PARM2: begin
            case (pc)
                4'd0: begin
                    ce_ <= zpar ? '0 : upd[6:0];
                    if (ip == 3'd0) pitch_zero <= 1'b0;
                end
                4'd1:    cp <= zpar ? '0 : upd[7:0];
                default: ck[pc - 4'd2] <= (pc < 4'd6 ? zpar : uv_zpar) ? '0 : upd[9:0];
            endcase
            st <= S_EXC;
        end

        // excitation times energy
        S_EXC: begin
            ma <= {3'd0, pe_};
            if (OLDP) mb <= rng[0] ? -15'sd4096 : 15'sd4096;
            else      mb <= {2'd0, T_CHIRP[pcount >= 9'd51 ? 6'd51 : pcount[5:0]], 6'd0};
            n  <= '0;
            st <= S_LFSR;
        end
        S_LFSR: begin
            rng <= {rng[11:0], rng[12] ^ rng[3] ^ rng[2] ^ rng[0]};
            n   <= n + 5'd1;
            if (n == 5'd19) begin
                u  <= 19'(mm);
                n  <= 5'd9;
                st <= S_LAT0;
            end
        end

        // lattice filter, stage n = 9..0
        S_LAT0: begin ma <= ck[n[3:0]]; mb <= x[n[3:0]][14:0]; st <= S_LAT1; end
        S_LAT1: st <= S_LAT2;
        S_LAT2: begin u <= u - 19'(mm); st <= S_LAT3; end
        S_LAT3: begin mb <= u[14:0]; st <= S_LAT4; end
        S_LAT4: st <= S_LAT5;
        S_LAT5: begin
            if (n != 5'd9) x[n[3:0] + 4'd1] <= x[n[3:0]] + 19'(mm);
            n  <= n - 5'd1;
            st <= S_LAT0;
            if (n == 5'd0) begin x[0] <= u; st <= S_OUT; end
        end
        S_OUT: begin
            pe_ <= ce_;
            st  <= S_CNT;
        end

        // counters
        S_CNT: begin
            sound  <= TALKD ? s8 : 8'sd0;
            sample <= 1'b1;
            st     <= S_IDLE;
            sub    <= sub + 2'd1;
            if (sub == 2'd1 && pc == 4'd12) begin
                sub <= 2'd1;
                pc  <= '0;
                ip  <= ip + 3'd1;
                if (ip == 3'd7) begin
                    TALKD <= TALK;
                    if (TALKD) begin
                        if (inhibit) pitch_zero <= 1'b1;
                        OLDE <= ne == 4'd0;
                        OLDP <= np == 6'd0;
                    end
                    ret <= S_L4;
                    st  <= S_UPD;
                end
            end
            else if (sub == 2'd2) begin
                sub <= 2'd1;
                pc  <= pc + 4'd1;
            end
            if (TALKD) begin
                pcount <= pcount + 9'd1;
                if (pcount + 9'd1 >= {1'b0, cp} || pitch_zero ||
                    (sub == 2'd1 && pc == 4'd12 && ip == 3'd7 && inhibit)) pcount <= '0;
            end
        end
        S_L4: begin
            if (!TALK && SPEN) TALK <= 1'b1;
            st <= S_IDLE;
        end
        default: st <= S_IDLE;
    endcase

    if (reset) begin
        chip_reset();
        st <= S_IDLE;
        div <= '0;
        due <= 1'b0;
        do_wr <= 1'b0;
        do_rd <= 1'b0;
        served <= 1'b0;
        rcnt <= '0;
        sound <= '0;
    end
end

endmodule
