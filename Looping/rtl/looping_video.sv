// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Looping video board
//
//  The board is a relative of the Galaxian video hardware: a 32x32 character
//  layer with one scroll value and one colour per column, 8 sprites of 16x16
//  and 8 shells, all drawn in the horizontal blank for the next line.
//
//  Counters: 384 x 264 at 6.144 MHz, 256 x 224 visible.
//  MAME_MODE = 1 draws 16 sprites and no shells the way MAME does. It is only
//  there to compare pictures in simulation.
//============================================================================

module looping_video
#(parameter MAME_MODE = 0)
(
    input  logic        clk,          // 8 x pixel clock
    input  logic        ce_pix,
    input  logic        reset,
    input  logic        flip_x,       // 1 = picture mirrored
    input  logic        flip_y,
    input  logic        latch_y,      // state of the board's own latch
    input  logic  [3:0] h_adj, v_adj, // sync position, signed

    output logic  [9:0] vram_a,
    input  logic  [7:0] vram_q,
    output logic  [6:0] obj_a,
    input  logic  [7:0] obj_q,

    input  logic        rom_we,       // 0000-0FFF graphics
    input  logic        prom_we,
    input  logic [11:0] rom_a,
    input  logic  [7:0] rom_d,

    output logic  [7:0] r, g, b,
    output logic        hs, vs, hb, vb,
    output logic        cpu_blank,    // CPU may use the screen memory
    output logic        vbl_irq,      // one clk at the start of line 240
    output logic        mid           // one clk at the start of line 128
);

//------------------------------------------------------------------- counters
logic [8:0] h, v;                     // h 0-255 visible, v 16-239 visible
logic [2:0] ph;                       // clk phase in the pixel
wire  hend = h == 9'd383;
wire [8:0] v_next = v == 9'd263 ? 9'd0 : v + 9'd1;

always_ff @(posedge clk) begin
    vbl_irq <= 1'b0;
    mid     <= 1'b0;
    ph <= ce_pix ? 3'd0 : ph + 3'd1;
    if (ce_pix) begin
        h <= hend ? 9'd0 : h + 9'd1;
        if (hend) begin
            v <= v_next;
            if (v == 9'd239) vbl_irq <= 1'b1;
            if (v == 9'd127) mid     <= 1'b1;
        end
    end
    if (reset) begin h <= '0; v <= '0; end
end

wire hblank = h[8];
wire vblank = v < 9'd16 || v >= 9'd240;
assign cpu_blank = hblank || vblank;

//---------------------------------------------------------------- characters
wire [7:0] lx = h[7:0] ^ {8{flip_x}};
wire [7:0] ly = v[7:0] ^ {8{flip_y}};
logic [7:0] ty;
logic [2:0] col;
logic [6:0] tile_oa;
logic [10:0] tile_ga;
logic [7:0] g0_q, g1_q;

assign tile_oa = {1'b0, lx[7:3], ph != 3'd0};
always_ff @(posedge clk) begin
    if (ph == 3'd1) ty  <= ly + obj_q;
    if (ph == 3'd2) col <= obj_q[2:0];
end
assign vram_a  = {ty[7:3], lx[7:3]};
assign tile_ga = {vram_q, ty[2:0]};

//------------------------------------------------------------------- sprites
typedef enum logic [2:0] { O_IDLE, O_READ, O_CALC, O_GFX, O_GFXW, O_DRAW, O_NEXT } ost_t;
ost_t ost;
logic  [4:0] n;                       // object number
logic  [2:0] rd;
logic  [7:0] ob[0:3];
logic  [3:0] px;
logic [15:0] s0, s1;
logic        half;
logic  [7:0] lnext;                   // picture line to draw
logic  [3:0] row;
logic        hit;

// The vertical counter only advances at the start of the horizontal sync, the
// first three objects still see the line before. That is the next picture line
// when the latch makes the counters run backwards, as it is in normal play.
wire  [7:0] vcmp  = lnext + ((MAME_MODE || n[2:0] >= 3'd3) ? 8'd0 : latch_y ? 8'd1 : 8'hff);
wire  [7:0] ysum  = vcmp + ob[0] + 8'd16;
wire  [7:0] shsum = vcmp + ob[1];
wire        shell = n[3] && !MAME_MODE;
wire  [6:0] oa    = {1'b1, MAME_MODE ? n[3:0] : (n[3] ? {1'b1, n[2:0]} : {1'b0, n[2:0]}), rd[1:0]};
wire  [3:0] fx    = px ^ {4{ob[1][6]}};
wire  [1:0] sp_px = {s1[4'd15 - fx], s0[4'd15 - fx]};

logic [10:0] sp_ga;
assign sp_ga = {ob[1][5:0], row[3], half, row[2:0]};

assign obj_a = hblank ? oa : tile_oa;

// line buffer: {shell, colour, pixel}
logic  [7:0] lb_wa;
logic  [5:0] lb_wd, lb_q;
logic        lb_we;
wire   [7:0] lb_ra = lx;
wire         lb_clr = !hblank && ph == 3'd3;

dpram #(8, 6) linebuf (.clk, .a_addr(lb_ra), .a_din(6'd0), .a_we(lb_clr), .a_q(lb_q),
                       .b_addr(lb_wa), .b_din(lb_wd), .b_we(lb_we), .b_q());

wire [8:0] spx = {1'b0, ob[3]} + {5'd0, px} + (MAME_MODE ? 9'd0 : 9'd1);

always_ff @(posedge clk) begin
    lb_we <= 1'b0;
    case (ost)
        O_IDLE: if (ce_pix && h == 9'd256) begin
            // last write wins in the buffer, so the winning object is drawn last
            n     <= MAME_MODE ? 5'd0 : 5'd7;
            rd    <= '0;
            lnext <= v_next[7:0] ^ {8{flip_y}};
            ost   <= O_READ;
        end
        O_READ: begin
            if (rd != 0) ob[2'(rd - 3'd1)] <= obj_q;
            rd <= rd + 3'd1;
            if (rd == 3'd4) ost <= O_CALC;
        end
        O_CALC: begin
            row  <= ysum[3:0] ^ {4{ob[1][7]}};
            hit  <= shell ? (&shsum) : (ysum[7:4] == 4'd0);
            half <= 1'b0;
            px   <= '0;
            ost  <= O_GFX;
        end
        O_GFX:  ost <= !hit ? O_NEXT : shell ? O_DRAW : O_GFXW;
        O_GFXW: begin
            s0   <= {s0[7:0], g0_q};
            s1   <= {s1[7:0], g1_q};
            half <= 1'b1;
            ost  <= half ? O_DRAW : O_GFX;
        end
        O_DRAW: begin
            px <= px + 4'd1;
            if (shell) begin
                lb_wa <= 8'd251 - ob[3] + {4'd0, px};
                lb_wd <= 6'b100011;
                lb_we <= 1'b1;
                if (px == 4'd3) ost <= O_NEXT;
            end
            else begin
                lb_wa <= spx[7:0];
                lb_wd <= {1'b0, ob[2][2:0], sp_px};
                // the board hides the first 16 places of the line buffer
                lb_we <= sp_px != 0 && !spx[8] && (MAME_MODE || spx > 9'd16);
                if (px == 4'd15) ost <= O_NEXT;
            end
        end
        O_NEXT: begin
            rd <= '0;
            ost <= O_READ;
            if (MAME_MODE) begin
                n <= n + 5'd1;
                if (n == 5'd15) ost <= O_IDLE;
            end
            else begin
                // sprites 7..0, then shells 8..15
                n <= n == 5'd0 ? 5'd8 : n[3] ? n + 5'd1 : n - 5'd1;
                if (n == 5'd15) ost <= O_IDLE;
            end
        end
        default: ost <= O_IDLE;
    endcase
    if (reset) ost <= O_IDLE;
end

//------------------------------------------------------------- graphics ROMs
wire [10:0] ga = hblank ? sp_ga : tile_ga;
dpram #(11, 8) rom_a8 (.clk, .a_addr(ga), .a_din(8'd0), .a_we(1'b0), .a_q(g0_q),
                       .b_addr(rom_a[10:0]), .b_din(rom_d), .b_we(rom_we && !rom_a[11]), .b_q());
dpram #(11, 8) rom_a6 (.clk, .a_addr(ga), .a_din(8'd0), .a_we(1'b0), .a_q(g1_q),
                       .b_addr(rom_a[10:0]), .b_din(rom_d), .b_we(rom_we && rom_a[11]), .b_q());

//---------------------------------------------------------------- colour PROM
logic [7:0] prom[0:31];
logic [7:0] pal;
logic [5:0] lb_px;
wire  [1:0] t_px = {g1_q[3'd7 - lx[2:0]], g0_q[3'd7 - lx[2:0]]};
always_ff @(posedge clk) begin
    if (prom_we) prom[rom_a[4:0]] <= rom_d;
    if (ph == 3'd3) lb_px <= lb_q;
    if (ph == 3'd5) begin
        if (lb_px[5])              pal <= 8'hff;
        else if (lb_px[1:0] != 0)  pal <= prom[lb_px[4:0]];
        else if (t_px != 0)        pal <= prom[{col, t_px}];
        else                       pal <= 8'h00;
    end
end

// 1k / 470 / 220 ohm with 470 ohm to ground
function automatic logic [7:0] f_rg(input logic [2:0] c);
    case (c)
        3'd0: f_rg = 8'd0;   3'd1: f_rg = 8'd33;  3'd2: f_rg = 8'd71;  3'd3: f_rg = 8'd104;
        3'd4: f_rg = 8'd151; 3'd5: f_rg = 8'd184; 3'd6: f_rg = 8'd222; 3'd7: f_rg = 8'd255;
    endcase
endfunction
function automatic logic [7:0] f_b(input logic [1:0] c);
    case (c)
        2'd0: f_b = 8'd0; 2'd1: f_b = 8'd79; 2'd2: f_b = 8'd168; 2'd3: f_b = 8'd247;
    endcase
endfunction

// a new sync position is taken in mid picture, so no pulse is lost or cut short
logic [3:0] h_pos, v_pos;
always_ff @(posedge clk) if (mid) begin h_pos <= h_adj; v_pos <= v_adj; end
wire [8:0] hs_a = 9'd304 + {{5{h_pos[3]}}, h_pos};
wire [8:0] vs_a = 9'd256 + {{5{v_pos[3]}}, v_pos};
wire [8:0] vs_r = v - vs_a + (v < vs_a ? 9'd264 : 9'd0);
always_ff @(posedge clk) if (ce_pix) begin
    hb <= hblank;
    vb <= vblank;
    hs <= h >= hs_a && h < hs_a + 9'd32;
    if (h == hs_a) vs <= vs_r < 9'd8;
    {r, g, b} <= '0;
    if (!hblank && !vblank) begin
        r <= f_rg(pal[2:0]);
        g <= f_rg(pal[5:3]);
        b <= f_b(pal[7:6]);
    end
end

endmodule
