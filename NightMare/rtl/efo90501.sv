// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  EFO 90501 video chip, a TMS9928A relative, with its 16 KB of 4116 RAM
//
//  The beam position comes from outside, both chips of the board run in step.
//  A line is worked out into a buffer at the start of its own active part and
//  shown one line later. Register behaviour follows MAME's tms9928a.cpp
//  (Sean Young, Nathan Woods, Aaron Giles, Wilbert Pol, hap; BSD-3-Clause).
//
//  flip turns the picture by 180 degrees. The chip cannot do that: added.
//============================================================================

module efo90501
(
    input  logic        clk,
    input  logic        reset,
    input  logic        flip,
    input  logic        hold,         // pause: the status stands still

    // processor
    input  logic        a0,           // 0 = video RAM, 1 = registers
    input  logic  [7:0] din,
    input  logic        wr_stb,
    input  logic        rd_stb,       // end of a read
    output logic  [7:0] dout,
    output logic        irq,

    // beam
    input  logic        line_stb,     // start of the active part of every line
    input  logic  [8:0] line,         // 0-191 active, anything else is not
    input  logic        vbl_stb,      // end of the first line after the picture
    input  logic        act,          // shown pixel lies in the 256 x 192 window
    input  logic  [7:0] px,           // its column
    output logic  [3:0] col,          // colour index, two clk later
    output logic        busy          // working on a line
);

//--------------------------------------------------------- processor interface
logic  [7:0] reg_[0:7];
logic [13:0] va;                      // address counter
logic  [7:0] ahead;                   // read ahead buffer
logic        second;
logic        f, c, s5;                // status flags
logic  [4:0] fnum;                    // sprite number in the status
logic  [4:0] fifth;                   // last sprite looked at
logic  [7:0] vq, vb_q;
logic  [2:0] fetch;                   // read ahead in progress

assign dout = a0 ? {f, s5, c, fnum} : ahead;
assign irq  = f && reg_[1][5];

function automatic logic [7:0] f_mask(input logic [2:0] i);
    case (i)
        3'd0: f_mask = 8'h03;
        3'd1: f_mask = 8'hfb;
        3'd2: f_mask = 8'h0f;
        3'd4: f_mask = 8'h07;
        3'd5: f_mask = 8'h7f;
        3'd6: f_mask = 8'h07;
        default: f_mask = 8'hff;
    endcase
endfunction

logic set_c, end_spr, end_s5, spr_off;

logic [13:0] vb_a;
dpram #(14, 8) vram
(
    .clk,
    .a_addr(va), .a_din(din), .a_we(wr_stb && !a0), .a_q(vq),
    .b_addr(vb_a), .b_din(8'd0), .b_we(1'b0), .b_q(vb_q)
);

always_ff @(posedge clk) begin
    fetch <= {fetch[1:0], 1'b0};
    if (fetch[2]) begin
        ahead <= vq;
        va    <= va + 14'd1;
    end
    if (wr_stb) begin
        if (!a0) begin
            ahead  <= din;
            va     <= va + 14'd1;
            second <= 1'b0;
        end
        else if (!second) begin
            va[7:0] <= din;
            second  <= 1'b1;
        end
        else begin
            va[13:8] <= din[5:0];
            second   <= 1'b0;
            if (din[7])       reg_[din[2:0]] <= va[7:0] & f_mask(din[2:0]);
            else if (!din[6]) fetch[0] <= 1'b1;
        end
    end
    if (rd_stb) begin
        second <= 1'b0;
        if (!a0) fetch[0] <= 1'b1;
        else begin
            f    <= 1'b0;
            s5   <= 1'b0;
            c    <= 1'b0;
            fnum <= fifth;
        end
    end
    if (vbl_stb && !hold) f <= 1'b1;
    if (set_c && !hold)   c <= 1'b1;
    if (end_spr && !s5 && !hold) begin
        fnum <= fifth;
        if (end_s5 && !f) s5 <= 1'b1;
    end
    if (reset) begin
        for (int i = 0; i < 8; i++) reg_[i] <= '0;
        va <= '0; ahead <= '0; second <= 1'b0; fetch <= '0;
        f <= 1'b0; c <= 1'b0; s5 <= 1'b0; fnum <= '0;
    end
end

//------------------------------------------------------------- one line of work
wire        m1 = reg_[1][4];                 // text
wire        m2 = reg_[0][1];                 // graphics 2
wire        m3 = reg_[1][3];                 // multicolour
wire  [3:0] bd = reg_[7][3:0];

logic  [7:0] y;
logic        bank;                           // buffer being written
logic        lb_we;
logic  [7:0] lb_x;
logic  [3:0] lb_d;

typedef enum logic [3:0] {
    IDLE, CLEAR, NAME, NAME_W, PAT, PAT_W, COLR, COLR_W, DRAW,
    SY, SY_W, SA, SA_W, SPIX, SEND
} st_t;
st_t st;
assign busy = st != IDLE;

logic  [1:0] w;                              // memory wait
logic  [5:0] cx;                             // column
logic [13:0] name_a;
logic  [7:0] name, pat, colr;
logic  [2:0] bitn;
logic  [7:0] dx;                             // next pixel to write
logic        txt;

// tables
wire [13:0] t_name = {reg_[2][3:0], 10'd0};
wire [13:0] t_col  = m2 ? {reg_[3][7], 13'd0} : {reg_[3], 6'd0};
wire [13:0] t_pat  = m2 ? {reg_[4][2], 13'd0} : {reg_[4][2:0], 11'd0};
wire [13:0] t_sat  = {reg_[5][6:0], 7'd0};
wire [13:0] t_spt  = {reg_[6][2:0], 11'd0};
wire  [9:0] mk_c   = {reg_[3][6:0], 3'd7};
wire  [9:0] mk_p   = {reg_[4][1:0], mk_c[7:0]};

wire  [9:0] ch3    = {y[7:6], name};         // the picture is made of three thirds
logic [13:0] a_pat, a_col;
always_comb begin
    a_col = {t_col[13:6], 6'd0} + {9'd0, name[7:3]};
    case ({m3, m2, m1})
        3'b010: begin
            a_pat = t_pat + {1'b0, ch3 & mk_p, y[2:0]};
            a_col = t_col + {1'b0, ch3 & mk_c, y[2:0]};
        end
        3'b011:  a_pat = t_pat + {1'b0, ch3 & mk_p, y[2:0]};
        3'b100:  a_pat = t_pat + {3'd0, name, y[4:2]};
        3'b110:  a_pat = t_pat + {1'b0, (ch3 + {7'd0, y[4:2]}) & mk_p, 3'd0};
        default: a_pat = t_pat + {3'd0, name, y[2:0]};
    endcase
end

function automatic logic [3:0] opaque(input logic [3:0] k, input logic [3:0] under);
    opaque = k == 4'd0 ? under : k;
endfunction

// sprites
logic  [4:0] sn;                             // sprite number
logic  [2:0] cnt;
logic  [1:0] sa;                             // which byte
logic  [8:0] sx;
logic  [7:0] scode;
logic  [3:0] scol;
logic  [4:0] srow;
logic [15:0] spat;
logic  [5:0] sp;
wire         big = reg_[1][1];
wire         mag = reg_[1][0];
wire   [8:0] sy  = vb_q > 8'he0 ? {1'b1, vb_q} + 9'd1 : {1'b0, vb_q} + 9'd1;
wire   [8:0] sdy = {1'b0, y} - sy;
wire   [5:0] sh  = big ? (mag ? 6'd32 : 6'd16) : (mag ? 6'd16 : 6'd8);
wire         hit = !sdy[8] && sdy[7:0] < {2'd0, sh};
wire   [3:0] row = mag ? srow[4:1] : srow[3:0];
wire  [13:0] a_spr = t_spt + {3'd0, big ? {scode[7:2], 2'd0} : scode, 3'd0} + {10'd0, row};

// what sprites have done to a pixel: bit 0 touched, bit 1 has a colour
(* ramstyle = "MLAB, no_rw_check" *) logic [1:0] mark[0:255];
wire   [8:0] spx  = sx + {3'd0, sp};
wire         son  = spat[15 - (mag ? sp[4:1] : sp[3:0])];
wire         vis  = !spx[8];
wire   [1:0] mk   = mark[spx[7:0]];
wire   [5:0] slen = sh;

wire spr_draw = st == SPIX && son && vis;
wire bg_draw  = st == CLEAR || st == DRAW;

always_comb begin
    lb_we = 1'b0;
    lb_x  = dx;
    lb_d  = bd;
    if (bg_draw) begin
        lb_we = 1'b1;
        if (st == DRAW) begin
            if (m1 && m3)  lb_d = bitn < 3'd4 ? opaque(reg_[7][7:4], bd) : bd;
            else if (m1)   lb_d = pat[7] ? opaque(reg_[7][7:4], bd) : bd;
            else if (m3)   lb_d = bitn < 3'd4 ? opaque(pat[7:4], bd) : opaque(pat[3:0], bd);
            else           lb_d = pat[7] ? opaque(colr[7:4], bd) : opaque(colr[3:0], bd);
        end
    end
    else if (spr_draw && scol != 4'd0 && !mk[1]) begin
        lb_we = 1'b1;
        lb_x  = spx[7:0];
        lb_d  = scol;
    end
end
assign set_c = spr_draw && mk[0];

always_ff @(posedge clk) begin
    if (bg_draw)       mark[dx] <= 2'b00;
    else if (spr_draw) mark[spx[7:0]] <= {mk[1] || scol != 4'd0, 1'b1};
end

logic [3:0] back, back_q;                    // border of this line and the one before
always_ff @(posedge clk) begin
    end_spr <= 1'b0;
    end_s5  <= 1'b0;
    if (w != 0) w <= w - 2'd1;
    case (st)
        IDLE: ;
        CLEAR: begin
            dx <= dx + 8'd1;
            // whole line, or the 6 and 10 pixels beside the text
            if (&dx) st <= txt ? SEND : IDLE;
            else if (txt && dx == 8'd5) st <= NAME;
        end
        NAME: begin
            vb_a <= t_name + (m1 ? {6'd0, y[7:3], 3'd0} + {4'd0, y[7:3], 5'd0} : {4'd0, y[7:3], 5'd0}) + {8'd0, cx};
            w <= 2'd2; st <= NAME_W;
        end
        NAME_W: if (w == 0) begin name <= vb_q; st <= PAT; end
        PAT:    begin vb_a <= a_pat; w <= 2'd2; st <= PAT_W; end
        PAT_W:  if (w == 0) begin
            pat  <= vb_q;
            bitn <= '0;
            st   <= (m1 || m3) ? DRAW : COLR;
        end
        COLR:   begin vb_a <= a_col; w <= 2'd2; st <= COLR_W; end
        COLR_W: if (w == 0) begin colr <= vb_q; st <= DRAW; end
        DRAW: begin
            dx   <= dx + 8'd1;
            bitn <= bitn + 3'd1;
            if (!m3 || m1) pat <= {pat[6:0], 1'b0};
            if (bitn == (m1 ? 3'd5 : 3'd7)) begin
                cx <= cx + 6'd1;
                st <= NAME;
                if (m1 && cx == 6'd39) st <= CLEAR;
                if (!m1 && cx == 6'd31) begin
                    st  <= SY;
                    sn  <= '0;
                    cnt <= '0;
                end
            end
        end

        // sprites: only without text
        SY: begin
            fifth <= sn;
            vb_a  <= t_sat + {7'd0, sn, 2'd0};
            w <= 2'd2; st <= SY_W;
        end
        SY_W: if (w == 0) begin
            srow <= sdy[4:0];
            sa   <= 2'd1;
            if (vb_q == 8'd208) begin end_spr <= 1'b1; st <= IDLE; end
            else if (hit) begin
                cnt <= cnt + 3'd1;
                if (cnt == 3'd4) begin end_spr <= 1'b1; end_s5 <= 1'b1; st <= IDLE; end
                else st <= SA;
            end
            else begin
                sn <= sn + 5'd1;
                st <= SY;
                if (&sn) begin end_spr <= 1'b1; st <= IDLE; end
            end
        end
        SA: begin
            vb_a <= t_sat + {7'd0, sn, sa};
            w <= 2'd2; st <= SA_W;
        end
        SA_W: if (w == 0) begin
            case (sa)
                2'd1: begin sx <= {1'b0, vb_q}; st <= SA; end
                2'd2: begin scode <= vb_q; st <= SA; end
                2'd3: begin
                    scol <= vb_q[3:0];
                    if (vb_q[7]) sx <= sx - 9'd32;
                    st <= SEND;              // patterns next
                end
                default: begin spat[15:8] <= vb_q; end
            endcase
            sa <= sa + 2'd1;
        end
        SPIX: begin
            sp <= sp + 6'd1;
            if (sp == slen - 6'd1) begin
                sp <= '0;
                sn <= sn + 5'd1;
                st <= SY;
                if (&sn) begin end_spr <= 1'b1; st <= IDLE; end
            end
        end
        // two pattern bytes, or the end of a text line
        SEND: begin
            if (txt) begin fifth <= 5'd31; st <= IDLE; end
            else begin
                sp <= sp + 6'd1;
                case (sp)
                    6'd0: vb_a <= a_spr;
                    6'd1: vb_a <= a_spr + 14'd16;
                    6'd2: spat[15:8] <= vb_q;
                    default: begin spat[7:0] <= vb_q; sp <= '0; st <= SPIX; end
                endcase
            end
        end
        default: st <= IDLE;
    endcase

    if (line_stb) begin
        bank <= !bank;
        y    <= flip ? 8'd191 - line[7:0] : line[7:0];
        dx   <= '0;
        cx   <= '0;
        sp   <= '0;
        txt  <= m1 && reg_[1][6] && line < 9'd192;
        st   <= (m1 || !reg_[1][6] || line >= 9'd192) ? CLEAR : NAME;
        back <= bd;
        back_q <= back;
    end
    if (reset) begin
        st <= IDLE;
        fifth <= 5'd31;
        bank <= 1'b0;
    end
end

//---------------------------------------------------------------- shown a line later
logic [3:0] lb_q;
logic       act_q;
dpram #(9, 4) lbuf
(
    .clk,
    .a_addr({bank, lb_x}), .a_din(lb_d), .a_we(lb_we), .a_q(),
    .b_addr({!bank, px ^ {8{flip}}}), .b_din(4'd0), .b_we(1'b0), .b_q(lb_q)
);
always_ff @(posedge clk) begin
    act_q <= act;
    col   <= act_q ? lb_q : back_q;
end

endmodule
