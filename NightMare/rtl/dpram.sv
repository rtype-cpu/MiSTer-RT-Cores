// SPDX-License-Identifier: GPL-3.0-or-later
// Dual port block RAM, one clock, registered outputs (new data on a write).
module dpram #(parameter AW = 10, DW = 8)
(
    input  logic          clk,
    input  logic [AW-1:0] a_addr,
    input  logic [DW-1:0] a_din,
    input  logic          a_we,
    output reg   [DW-1:0] a_q,
    input  logic [AW-1:0] b_addr,
    input  logic [DW-1:0] b_din,
    input  logic          b_we,
    output reg   [DW-1:0] b_q
);

reg [DW-1:0] mem[0:(1<<AW)-1];
`ifdef VERILATOR
initial for (int i = 0; i < (1 << AW); i++) mem[i] = '0;
`endif

always @(posedge clk) begin
    if (a_we) begin
        mem[a_addr] <= a_din;
        a_q <= a_din;
    end
    else a_q <= mem[a_addr];
end
always @(posedge clk) begin
    if (b_we) begin
        mem[b_addr] <= b_din;
        b_q <= b_din;
    end
    else b_q <= mem[b_addr];
end

endmodule
