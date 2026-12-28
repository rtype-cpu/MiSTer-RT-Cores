// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  EFO Sound-3 speech board: CDP1802, CDP1824 RAM, EFO 90503 (TMS5220)
//============================================================================

module efo_sound3
#(parameter MAME_MODE = 0, HALF = 0)
(
    input  logic        clk,
    input  logic        ce_cpu,       // 2.95 MHz
    input  logic        ce_speech,    // 640 kHz
    input  logic        reset,

    input  logic        rom_we,
    input  logic [12:0] rom_a,
    input  logic  [7:0] rom_d,

    input  logic  [7:0] cmd,          // from the main board
    input  logic        cmd_stb,

    output logic signed [7:0] speech_o,
    output logic        sample
);

logic [15:0] addr;
logic  [7:0] din, dout, rom_q, ram_q, io_din, sp_q;
logic        wr_stb, io_out, io_inp, io_stb, q, irq_n, ready;
logic  [2:0] n;
logic  [3:0] ef;
logic        dbg_inst;
logic [15:0] dbg_pc;
logic  [7:0] dbg_op, dbg_d;

cdp1802 #(.MAME_MODE(MAME_MODE), .HALF(HALF)) cpu
(
    .clk, .ce(ce_cpu), .clear(reset), .irq(!irq_n), .ef,
    .addr, .din, .dout, .wr_stb, .n, .io_out, .io_inp, .io_stb, .io_din, .q,
    .dbg_inst, .dbg_pc, .dbg_op, .dbg_d
);

wire cs_ram = addr[13];
dpram #(13, 8) rom (.clk, .a_addr(addr[12:0]), .a_din(8'd0), .a_we(1'b0), .a_q(rom_q),
                    .b_addr(rom_a), .b_din(rom_d), .b_we(rom_we), .b_q());
logic [7:0] ram[0:31];
always_ff @(posedge clk) begin
    ram_q <= ram[addr[4:0]];
    if (wr_stb && cs_ram) ram[addr[4:0]] <= dout;
end
assign din = cs_ram ? ram_q : rom_q;

// IC7: byte from the main board, its service request drives EF2
logic [7:0] in_d;
logic       in_req;
always_ff @(posedge clk) begin
    if (io_inp && io_stb && n[1:0] == 2'd2) in_req <= 1'b0;
    if (cmd_stb) begin in_d <= cmd; in_req <= 1'b1; end
    if (reset) in_req <= 1'b0;
end
assign io_din = n[1:0] == 2'd2 ? in_d : 8'h00;

// IC8: byte for the synthesizer, its service request is /WS
logic [7:0] sp_d;
logic       sp_req, taken;
wire        sp_wr = sp_req && !q;
wire        sp_rd = q;
always_ff @(posedge clk) begin
    if (sp_req && sp_wr && ready) sp_req <= 1'b0;
    if (io_out && io_stb && n[1:0] == 2'd1) begin sp_d <= dout_bus; sp_req <= 1'b1; end
    if (reset) sp_req <= 1'b0;
end
wire [7:0] dout_bus = din;            // OUT: the memory drives the bus

tms5220 speech
(
    .clk, .ce(ce_speech), .reset,
    .wr(sp_wr), .wr_stb(1'b0), .din(sp_d),
    .rd(sp_rd), .rd_stb(1'b0), .dout(sp_q),
    .ready, .irq_n, .sound(speech_o), .sample
);

// ready is only high here once an access is done; the pin rests at "ready"
wire pin_ready = !((sp_wr || sp_rd) && !ready);
wire [7:0] status = (sp_rd && ready) ? sp_q : 8'hff;
assign ef = {!status[7], !status[6], in_req, pin_ready};

endmodule
