// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Looping CPU board: TMS9995, program ROM, RAM, latches and the COP420
//  protection controller
//============================================================================

// Each byte that is not from the work RAM costs a wait state and the screen memory is free
// only in the blank, from the schematics; MAME does not model this.
module looping_main
#(parameter NO_WAITS = 0)             // 1 = no wait states (MAME comparison)
(
    input  logic        clk,
    input  logic        ce_3m,
    input  logic        ce_cop,       // about 750 kHz
    input  logic        reset,

    input  logic        rom_we,       // 0000-7FFF, data bits as in the EPROMs
    input  logic        cop_we,       // 000-3FF
    input  logic [14:0] rom_a,
    input  logic  [7:0] rom_d,

    input  logic  [7:0] p1, p2, dsw,

    // video board
    input  logic  [9:0] vid_vram_a,
    output logic  [7:0] vid_vram_q,
    input  logic  [6:0] vid_obj_a,
    output logic  [7:0] vid_obj_q,
    input  logic        cpu_blank,
    input  logic        vbl_irq,
    output logic        flip_x_l, flip_y_l,

    // sound board
    output logic  [7:0] snd_latch,
    output logic        snd_wr,

    output logic        wdog_reset
);

//----------------------------------------------------------------------- CPU
logic [15:0] addr;
logic [15:0] cru_addr;
logic  [7:0] din, dout;
logic        rd, wr, wr_stb, iaq, cpu_ck, cru_out, cru_stb, ready;
logic        int1;
logic        dbg_inst;
logic [15:0] dbg_pc, dbg_wp, dbg_st;

wire cpu_reset = reset;

tms9995 cpu
(
    .clk, .ce(ce_3m), .reset(cpu_reset),
    .addr, .din, .dout, .rd, .wr, .wr_stb, .iaq, .clkout(cpu_ck), .ready,
    .cru_addr, .cru_out, .cru_stb, .cru_in(1'b1),
    .int1, .nmi(1'b0),
    .dbg_inst, .dbg_pc, .dbg_wp, .dbg_st
);

//-------------------------------------------------------------------- decode
wire cs_rom  = !addr[15] && addr[14:12] != 3'd7;                 // 0000-6FFF
wire cs_prot = addr[15:12] == 4'h7;                              // 7000-7FFF
wire cs_vram = addr[15:12] == 4'h9 && addr[11:10] == 2'b00;      // 9000-93FF
wire cs_obj  = addr[15:11] == 5'b10011;                          // 9800-9FFF
wire cs_vlat = addr[15:11] == 5'b10110;                          // B000-B7FF
wire cs_ram  = addr[15:12] == 4'he;                              // E000-EFFF
wire cs_io   = addr[15:10] == 6'b111110;                         // F800-FBFF

//--------------------------------------------------------------- wait states
// A flip-flop on the board adds one CLKOUT cycle to every byte that does not
// come from the RAM next to the CPU, and the screen memory is only given to
// the CPU while the beam is in a blank.
logic waited;
wire  bus = rd || wr;
wire  one_wait = !cs_ram && !waited;
wire  vid_wait = cs_vram && !cpu_blank;
assign ready = NO_WAITS ? 1'b1 : !(one_wait || vid_wait);
always_ff @(posedge clk) begin
    if (!bus) waited <= 1'b0;
    else if (cpu_ck) waited <= ready ? 1'b0 : 1'b1;
end

//-------------------------------------------------------------------- memory
logic [7:0] rom_q, ram_q, vram_q, obj_q;
// D0-D7 of the EPROMs are wired to the TMS9995 the other way round
wire  [7:0] rom_dr = {rom_d[0], rom_d[1], rom_d[2], rom_d[3], rom_d[4], rom_d[5], rom_d[6], rom_d[7]};

dpram #(15, 8) rom  (.clk, .a_addr(addr[14:0]), .a_din(8'd0), .a_we(1'b0), .a_q(rom_q),
                     .b_addr(rom_a), .b_din(rom_dr), .b_we(rom_we), .b_q());
dpram #(12, 8) ram  (.clk, .a_addr(addr[11:0]), .a_din(dout), .a_we(cs_ram && wr_stb), .a_q(ram_q),
                     .b_addr(12'd0), .b_din(8'd0), .b_we(1'b0), .b_q());
dpram #(10, 8) vram (.clk, .a_addr(addr[9:0]), .a_din(dout), .a_we(cs_vram && wr_stb), .a_q(vram_q),
                     .b_addr(vid_vram_a), .b_din(8'd0), .b_we(1'b0), .b_q(vid_vram_q));
// 9800-98FF: column scroll and colour, objects, spare RAM
logic [7:0] vid_q8;
dpram #(8, 8)  obj  (.clk, .a_addr(addr[7:0]), .a_din(dout), .a_we(cs_obj && wr_stb), .a_q(obj_q),
                     .b_addr({1'b0, vid_obj_a}), .b_din(8'd0), .b_we(1'b0), .b_q(vid_q8));
assign vid_obj_q = vid_q8;

logic [7:0] prot_latch;
always_comb begin
    din = 8'hff;
    if (cs_rom)  din = rom_q;
    if (cs_prot) din = prot_latch;
    if (cs_vram) din = vram_q;
    if (cs_obj)  din = obj_q;
    if (cs_ram)  din = ram_q;
    if (cs_io) case (addr[1:0])
        2'd0: din = p1;
        2'd1: din = p2;
        2'd2: din = dsw;
        2'd3: din = 8'hff;            // A/D converter, not used by the games
    endcase
end

//------------------------------------------------------------------- latches
logic [7:0] mlatch, vlatch;
always_ff @(posedge clk) begin
    snd_wr <= 1'b0;
    if (cru_stb && cru_addr[15:4] == 12'h080) mlatch[cru_addr[3:1]] <= cru_out;
    if (wr_stb && cs_vlat) vlatch[addr[2:0]] <= dout[0];
    if (wr_stb && cs_io && addr[1:0] == 2'd1) begin
        snd_latch <= dout;
        snd_wr    <= 1'b1;
    end
    if (reset) begin
        mlatch <= '0;
        vlatch <= '0;
        snd_latch <= '0;
    end
end
assign flip_x_l = vlatch[6];
assign flip_y_l = vlatch[7];

// vertical blank interrupt, cleared by the main latch
always_ff @(posedge clk) begin
    if (vbl_irq && !vlatch[1]) int1 <= 1'b1;
    if (reset || !mlatch[6])   int1 <= 1'b0;
end

//------------------------------------------------------------------ watchdog
// The program pulses latch output 7. About 3 s without a pulse resets the board.
logic [23:0] wd;
logic        wd_d;
always_ff @(posedge clk) begin
    wdog_reset <= 1'b0;
    wd_d <= mlatch[7];
    if (ce_3m) begin
        wd <= wd + 24'd1;
        if (wd == 24'd9000000) begin wdog_reset <= 1'b1; wd <= '0; end
    end
    if (reset || wd_d != mlatch[7]) wd <= '0;
end

//---------------------------------------------------------------- protection
// The controller sees A1-A4 of the last read and answers through a latch that
// it clocks itself.
logic [15:0] prot_a;
logic  [9:0] cop_pa;
logic  [7:0] cop_pd, cop_l;
logic  [3:0] cop_d;
logic        cop_d1;
always_ff @(posedge clk) begin
    if (rd && cs_prot && cpu_ck && ready) prot_a <= ~addr;
    cop_d1 <= cop_d[1];
    if (cop_d[1] && !cop_d1) prot_latch <= cop_l;
    if (reset) begin
        prot_a <= 16'hffff;
        prot_latch <= 8'hff;
    end
end

dpram #(10, 8) cop_rom (.clk, .a_addr(cop_pa), .a_din(8'd0), .a_we(1'b0), .a_q(cop_pd),
                        .b_addr(rom_a[9:0]), .b_din(rom_d), .b_we(cop_we), .b_q());

`ifdef VERILATOR
wire cop_clk = ce_cop | (reset & clk);     // same result, much faster to simulate
`else
wire cop_clk = clk;
`endif
cop420 cop
(
    .clk_i(cop_clk), .ce_i(ce_cop), .reset_n_i(!reset),
    .rom_addr_o(cop_pa), .rom_data_i(cop_pd),
    .l_o(cop_l), .d_o(cop_d),
    .g_i({3'b000, prot_a[3]}),
    .in_i({prot_a[4], prot_a[2], prot_a[1], 1'b0})
);

endmodule
