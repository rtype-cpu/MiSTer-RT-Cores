// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  E.F.O. Video IV board with Sound-3: Night Mare / Clean Octopus
//
//  clk is 4 x the 10.816 MHz crystal.
//============================================================================

module nightmare_core
#(parameter MAME_MODE = 0,
  parameter HALF = 0)                  // simulation only: clk is 2 x the crystal, twice as fast
(
    input  logic        clk,
    input  logic        reset,
    input  logic        vreset,       // picture timing, runs on during a reset of the game
    input  logic        pause,

    input  logic        rom_we,       // 0000-5FFF main, 6000-7FFF sound
    input  logic [14:0] rom_a,
    input  logic  [7:0] rom_d,
    input  logic  [5:0] nv_a,
    input  logic  [7:0] nv_din,
    input  logic        nv_we,
    output logic  [7:0] nv_dout,
    output logic        nv_written,

    input  logic  [7:0] in0, in1,     // active low, as on IC8 and IC9
    input  logic        service, tilt,

    input  logic        flip,         // added: the board has none
    input  logic  [1:0] rate,         // 0 = 313 lines; added: 1 = 289, 2 = 262
    input  logic  [3:0] h_adj, v_adj,
    input  logic  [1:0] short_pic,    // added: 1 = lines 6 % shorter, 2 = 12 %
    input  logic        mame_col,     // added: MAME's colours in place of the board's

    output logic        ce_pix,       // dot clock of the picture that goes out
    output logic  [7:0] r, g, b,
    output logic        hs, vs, hb, vb,
    output logic  [5:0] ic10,         // coin counters and spare outputs
    output logic signed [15:0] audio
);

//------------------------------------------------------------------- clocks
logic [3:0] div12;
logic [2:0] div8;
logic       ce_dot;                   // the board's dot clock
logic       ce_cpu;
localparam logic [15:0] F_SND = HALF ? 16'd2950 : 16'd1475;
localparam logic [15:0] F_SP  = HALF ? 16'd640 : 16'd320;
logic [15:0] a_snd, a_sp;             // fractions of 43.264 MHz
logic       ce_snd, ce_sp;
// MAME_MODE 2: time stands still while a line is worked out, as in MAME
logic busy1, busy2;
logic stop;                           // pause, starts and ends at one point of the picture
wire  freeze = MAME_MODE == 2 && (busy1 || busy2);
always_ff @(posedge clk) begin
    div8   <= div8 + 3'd1;
    ce_dot <= HALF ? div8[1:0] == 2'd3 : div8 == 3'd7;
    ce_cpu <= 1'b0;
    if (!stop) begin
        div12  <= div12 == (HALF ? 4'd5 : 4'd11) ? 4'd0 : div12 + 4'd1;
        ce_cpu <= div12 == (HALF ? 4'd5 : 4'd11);
    end
    // 2.95 MHz = 43.264 x 1475 / 21632, 640 kHz = 43.264 x 320 / 21632
    ce_snd <= 1'b0;
    ce_sp  <= 1'b0;
    if (!stop) begin
        a_snd <= a_snd + F_SND;
        if (a_snd >= 16'd21632 - F_SND) begin a_snd <= a_snd - (16'd21632 - F_SND); ce_snd <= 1'b1; end
        a_sp  <= a_sp + F_SP;
        if (a_sp >= 16'd21632 - F_SP) begin a_sp <= a_sp - (16'd21632 - F_SP); ce_sp <= 1'b1; end
    end
    if (freeze) begin
        div8 <= div8; div12 <= div12; a_snd <= a_snd; a_sp <= a_sp;
        ce_snd <= 1'b0; ce_sp <= 1'b0; ce_cpu <= 1'b0; ce_dot <= 1'b0;
    end
    if (reset) begin
        div12 <= '0; a_snd <= '0; a_sp <= '0;
        ce_snd <= 1'b0; ce_sp <= 1'b0; ce_cpu <= 1'b0;
    end
    if (vreset) begin div8 <= '0; ce_dot <= 1'b0; end
end

// power-on reset of the main processor, 200 ms
logic [23:0] por;
wire         cpu_clear = por != 0;
always_ff @(posedge clk) begin
    if (cpu_clear && !freeze && !stop) por <= por - 24'd1;
    if (reset) por <= HALF ? 24'd4326400 : 24'd8652800;
end

//------------------------------------------------------------ main processor
logic [15:0] addr;
logic  [7:0] din, dout, rom_q, ram_q, io_din, v1_q, v2_q;
logic        wr_stb, io_out, io_inp, io_stb, q, irq1, irq2, dq_n;
logic  [2:0] n;
logic        dbg_inst;
logic [15:0] dbg_pc;
logic  [7:0] dbg_op, dbg_d;

cdp1802 #(.MAME_MODE(MAME_MODE), .HALF(HALF)) cpu
(
    .clk, .ce(ce_cpu), .clear(cpu_clear), .irq(irq2),
    .ef({tilt, service, dq_n, 1'b0}),
    .addr, .din, .dout, .wr_stb, .n, .io_out, .io_inp, .io_stb, .io_din, .q,
    .dbg_inst, .dbg_pc, .dbg_op, .dbg_d
);

dpram #(15, 8) rom (.clk, .a_addr(addr[14:0]), .a_din(8'd0), .a_we(1'b0), .a_q(rom_q),
                    .b_addr(rom_a), .b_din(rom_d), .b_we(rom_we), .b_q());
dpram #(10, 8) ram (.clk, .a_addr(addr[9:0]), .a_din(dout), .a_we(wr_stb && addr[15]), .a_q(ram_q),
                    .b_addr(10'd0), .b_din(8'd0), .b_we(1'b0), .b_q());
assign din = addr[15] ? ram_q : addr[14:13] == 2'b11 ? 8'h00 : rom_q;

wire io_wr = io_out && io_stb;
wire io_rd = io_inp && io_stb;
always_comb case (n)
    3'd1:       io_din = in0;
    3'd2:       io_din = in1;
    3'd4, 3'd5: io_din = v1_q;
    3'd6, 3'd7: io_din = v2_q;
    default:    io_din = 8'h00;
endcase

// IC10: EEPROM data and direction, J2 outputs
logic [7:0] ic10_q;
logic       ic10_stb;
always_ff @(posedge clk) begin
    ic10_stb <= io_wr && n == 3'd2;
    if (io_wr && n == 3'd2) ic10_q <= din;
    if (reset) ic10_q <= '0;
end
assign ic10 = ic10_q[5:0];

sda2006 eeprom
(
    .clk, .reset, .sclk(q), .rec(ic10_q[6]), .di(ic10_q[7]), .di_stb(ic10_stb), .dq_n,
    .nv_a, .nv_din, .nv_we, .nv_dout, .written(nv_written)
);

//-------------------------------------------------------------------- video
// h: 346 dots, 37-292 active. v: 0 = first line after the vertical sync.
logic [8:0] h, v, total, first;
logic [1:0] rate_q;
always_comb case (rate_q)
    2'd1:    begin total = 9'd289; first = 9'd54; end
    2'd2:    begin total = 9'd262; first = 9'd40; end
    default: begin total = 9'd313; first = 9'd64; end
endcase
wire end_line = ce_dot && h == 9'd345;
always_ff @(posedge clk) begin
    if (ce_dot) h <= h == 9'd345 ? 9'd0 : h + 9'd1;
    if (end_line) begin
        v <= v + 9'd1;
        if (v == total - 9'd1) begin v <= '0; rate_q <= rate; end
    end
    // starts with the vertical blank, as MAME does. Resetting the game does not touch the syncs.
    if (vreset) begin h <= '0; v <= first + 9'd204; rate_q <= rate; end
end
wire [8:0] y = v - first;
wire line_stb = ce_dot && h == 9'd36;
wire vbl_stb  = line_stb && y == 9'd193;

// Pause begins and ends on the same dot below the picture, and the video chips' status
// stands still meanwhile, so the game goes on as if nothing had happened.
// A new picture position is taken in the middle of the picture, away from both syncs.
logic [3:0] h_adj_q, v_adj_q;
always_ff @(posedge clk) begin
    if (ce_dot && h == 9'd0 && y == 9'd198) stop <= pause;
    if (ce_dot && h == 9'd150 && y == 9'd96) begin h_adj_q <= h_adj; v_adj_q <= v_adj; end
    if (reset) stop <= 1'b0;
    if (vreset) begin h_adj_q <= h_adj; v_adj_q <= v_adj; end
end

// Shorter picture (added): the 280 visible dots get 7 clocks, or 7 and 8 in turn, in place of 8. Only the way out of the
// line buffer changes. The board's own counters, the syncs and the line rate stay, so the game doesn't notice.
// The dots begin and end on dots of the board: 34 to 295 (6 %) or 42 to 286 (12 %).
logic [1:0] short_q;
logic       run;
logic [8:0] hs_d;
logic [2:0] dcnt;
logic [5:0] dacc;
wire        in_run = run && short_q != 0;
wire  [8:0] hd     = short_q == 0 ? h : run ? hs_d : 9'd0;
assign      ce_pix = in_run ? dcnt == 0 : ce_dot;
wire  [6:0] dsum   = {1'b0, dacc} + 7'd17;
always_ff @(posedge clk) begin
    if (ce_dot && h == 9'd0) short_q <= short_pic;
    if (!run) begin
        if (ce_dot && short_q != 0 && h == (short_q[1] ? 9'd41 : 9'd33)) begin
            run <= 1'b1; hs_d <= 9'd25; dcnt <= 3'd6; dacc <= 6'd18;
        end
    end
    else if (dcnt != 0) dcnt <= dcnt - 3'd1;
    else begin
        hs_d <= hs_d + 9'd1;
        if (hs_d == 9'd304) run <= 1'b0;
        // 17 of 35 dots are one clock longer
        dacc <= dsum >= 7'd35 ? 6'(dsum - 7'd35) : dsum[5:0];
        dcnt <= !short_q[1] && dsum >= 7'd35 ? 3'd7 : 3'd6;
    end
    if (vreset) run <= 1'b0;
end

// the picture is one line behind
wire [8:0] vs_y = y - 9'd1;
wire [8:0] hx   = hd - 9'd37;
wire       act  = vs_y < 9'd192 && hx < 9'd256;
logic [3:0] c1, c2;

efo90501 vdp1
(
    .clk, .reset, .flip, .hold(stop),
    .a0(n[0]), .din, .wr_stb(io_wr && n[2:1] == 2'b10), .rd_stb(io_rd && n[2:1] == 2'b10), .dout(v1_q), .irq(irq1),
    .line_stb, .line(y), .vbl_stb, .act, .px(hx[7:0]), .col(c1), .busy(busy1)
);
efo90501 vdp2
(
    .clk, .reset, .flip, .hold(stop),
    .a0(n[0]), .din, .wr_stb(io_wr && n[2:1] == 2'b11), .rd_stb(io_rd && n[2:1] == 2'b11), .dout(v2_q), .irq(irq2),
    .line_stb, .line(y), .vbl_stb, .act, .px(hx[7:0]), .col(c2), .busy(busy2)
);

// MAME's colours: the chip's data sheet put through the television formula, the two pictures added
function automatic logic [23:0] pal(input logic [3:0] i);
    case (i)
        4'd2:    pal = {8'd33,  8'd200, 8'd66};
        4'd3:    pal = {8'd94,  8'd220, 8'd120};
        4'd4:    pal = {8'd84,  8'd85,  8'd237};
        4'd5:    pal = {8'd125, 8'd118, 8'd252};
        4'd6:    pal = {8'd212, 8'd82,  8'd77};
        4'd7:    pal = {8'd66,  8'd235, 8'd245};
        4'd8:    pal = {8'd252, 8'd85,  8'd84};
        4'd9:    pal = {8'd255, 8'd121, 8'd120};
        4'd10:   pal = {8'd212, 8'd193, 8'd84};
        4'd11:   pal = {8'd230, 8'd206, 8'd128};
        4'd12:   pal = {8'd33,  8'd176, 8'd59};
        4'd13:   pal = {8'd201, 8'd91,  8'd186};
        4'd14:   pal = {8'd204, 8'd204, 8'd204};
        4'd15:   pal = {8'd255, 8'd255, 8'd255};
        default: pal = 24'd0;
    endcase
endfunction
function automatic logic [7:0] add(input logic [7:0] p, input logic [7:0] s);
    logic [8:0] t;
    t   = {1'b0, p} + {1'b0, s};
    add = t[8] ? 8'hff : t[7:0];
endfunction

logic [23:0] p1, p2, board;
video4_colours colours (.clk, .reset, .c1, .c2, .rgb(board));
always_ff @(posedge clk) begin
    p1 <= reset ? 24'd0 : pal(c1);
    p2 <= reset ? 24'd0 : pal(c2);
end

// 12 dots and 12 lines of border are shown, as in MAME
wire [8:0] v_ln = v == 0 ? total - 9'd1 : v - 9'd1;
wire [8:0] h_s0 = 9'd320 - {{5{h_adj_q[3]}}, h_adj_q};
wire [8:0] v_s0 = total - 9'd3 - {{5{v_adj_q[3]}}, v_adj_q};
wire [8:0] v_sy = v_s0 >= total ? v_s0 - total : v_s0;
logic [4:0] hs_cnt;
logic [1:0] vs_cnt;
always_ff @(posedge clk) if (ce_pix) begin
    r  <= mame_col ? add(p1[23:16], p2[23:16]) : board[23:16];
    g  <= mame_col ? add(p1[15:8],  p2[15:8])  : board[15:8];
    b  <= mame_col ? add(p1[7:0],   p2[7:0])   : board[7:0];
    hb <= !(hd >= 9'd25 && hd < 9'd305);
    if (hd == 9'd25) vb <= !(v_ln >= first - 9'd12 && v_ln < first + 9'd204);
end
always_ff @(posedge clk) if (ce_dot) begin
    // syncs: 26 dots and 3 lines
    if (hs_cnt != 0) hs_cnt <= hs_cnt - 5'd1;
    else hs <= 1'b0;
    if (h == h_s0) begin
        hs <= 1'b1;
        hs_cnt <= 5'd25;
        if (vs_cnt != 0) vs_cnt <= vs_cnt - 2'd1;
        else vs <= 1'b0;
        if (v_ln == v_sy) begin vs <= 1'b1; vs_cnt <= 2'd2; end
    end
end

//-------------------------------------------------------------------- sound
logic signed [7:0] speech;
logic              speech_smp;
efo_sound3 #(.MAME_MODE(MAME_MODE), .HALF(HALF)) snd
(
    .clk, .ce_cpu(ce_snd), .ce_speech(ce_sp), .reset,
    .rom_we(rom_we && rom_a[14:13] == 2'b11), .rom_a(rom_a[12:0]), .rom_d,
    .cmd(din), .cmd_stb(io_wr && n == 3'd1),
    .speech_o(speech), .sample(speech_smp)
);
assign audio = stop ? 16'sd0 : {speech, 8'd0};

endmodule
