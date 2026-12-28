// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Looping sound board: TMS9980A, AY-3-8910, TMS5220
//============================================================================

module looping_sound
#(parameter NO_WAITS = 0)             // 1 = the CPU never waits for the speech chip
(
    input  logic        clk,
    input  logic        ce_2m,
    input  logic        ce_speech,    // 640 kHz
    input  logic        reset,

    input  logic        rom_we,       // 0000-37FF
    input  logic [13:0] rom_a,
    input  logic  [7:0] rom_d,

    input  logic  [7:0] latch,
    input  logic        latch_wr,

    output logic  [7:0] ay_a, ay_b, ay_c,
    output logic signed [7:0] speech,
    output logic        speech_smp,
    output logic        ay_on, speech_on, balloon_on, synth_on,
    output logic  [7:0] sen0
);

logic [13:0] addr;
logic  [7:0] din, dout;
logic        rd, wr, rd_stb, wr_stb, iaq, ready;
logic [11:0] cru_addr;
logic        cru_out, cru_stb;
logic        irq;
logic  [3:0] irq_level;
logic        dbg_inst;
logic [15:0] dbg_pc, dbg_wp, dbg_st;

tms9980 cpu
(
    .clk, .ce(ce_2m), .reset,
    .addr, .din, .dout, .rd, .wr, .rd_stb, .wr_stb, .iaq, .ready,
    .cru_addr, .cru_out, .cru_stb, .cru_in(1'b1),
    .irq, .irq_level,
    .dbg_inst, .dbg_pc, .dbg_wp, .dbg_st
);

wire cs_rom = addr < 14'h3800;
wire cs_ram = addr[13:10] == 4'b1110;                    // 3800-3BFF
wire cs_ay  = addr[13:8] == 6'h3c && !addr[3];
wire cs_sp  = addr[13:8] == 6'h3e && !addr[3];

logic [7:0] rom_q, ram_q, ay_q, sp_q;
dpram #(14, 8) rom (.clk, .a_addr(addr), .a_din(8'd0), .a_we(1'b0), .a_q(rom_q),
                    .b_addr(rom_a), .b_din(rom_d), .b_we(rom_we), .b_q());
dpram #(10, 8) ram (.clk, .a_addr(addr[9:0]), .a_din(dout), .a_we(cs_ram && wr_stb), .a_q(ram_q),
                    .b_addr(10'd0), .b_din(8'd0), .b_we(1'b0), .b_q());

always_comb begin
    din = 8'h00;
    if (cs_rom) din = rom_q;
    if (cs_ram) din = ram_q;
    if (cs_ay && addr[1:0] == 2'd0) din = ay_q;
    if (cs_sp && addr[1:0] == 2'd2) din = sp_q;
end

//------------------------------------------------------------------- latches
logic [7:0] sen1;
logic       pending;
always_ff @(posedge clk) begin
    if (cru_stb && cru_addr[11:4] == 8'h00) sen0[cru_addr[3:1]] <= cru_out;
    if (cru_stb && cru_addr[11:4] == 8'h01) sen1[cru_addr[3:1]] <= cru_out;
    if (latch_wr) pending <= 1'b1;
    if (!sen0[0]) pending <= 1'b0;
    if (reset) begin
        sen0 <= '0;
        sen1 <= '0;
        pending <= 1'b0;
    end
end
assign ay_on      = sen1[0];
assign speech_on  = sen1[1];
assign balloon_on = sen1[2];
assign synth_on   = sen1[3];

// 74148: the sound latch goes first
wire sp_irq_n;
assign irq       = pending || !sp_irq_n;
assign irq_level = pending ? 4'd2 : 4'd4;

//--------------------------------------------------------------------- AY
logic [3:0] ay_reg;
always_ff @(posedge clk) begin
    if (cs_ay && wr_stb && addr[1:0] == 2'd0) ay_reg <= dout[3:0];
    if (reset) ay_reg <= '0;
end

// COMP 7: the volume levels and 16 envelope steps of the AY-3-8910
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay
(
    .rst_n(!reset), .clk, .clk_en(ce_2m),
    .addr(ay_reg), .cs_n(1'b0), .wr_n(!(cs_ay && wr_stb && addr[1:0] == 2'd2)),
    .din(dout), .sel(1'b1), .dout(ay_q),
    .sound(), .A(ay_a), .B(ay_b), .C(ay_c), .sample(),
    .IOA_in(latch), .IOA_out(), .IOA_oe(), .IOB_in(8'hff), .IOB_out(), .IOB_oe()
);

//------------------------------------------------------------------- speech
logic sp_ready;
wire  sp_wr = cs_sp && wr && addr[1:0] == 2'd0;
wire  sp_rd = cs_sp && rd && addr[1:0] == 2'd2;
tms5220 #(.NO_WAITS(NO_WAITS)) speech_chip
(
    .clk, .ce(ce_speech), .reset,
    .wr(sp_wr), .wr_stb(sp_wr && wr_stb), .din(dout),
    .rd(sp_rd), .rd_stb(sp_rd && rd_stb), .dout(sp_q),
    .ready(sp_ready), .irq_n(sp_irq_n), .sound(speech), .sample(speech_smp)
);
assign ready = NO_WAITS ? 1'b1 : !((sp_wr || sp_rd) && !sp_ready);

endmodule
