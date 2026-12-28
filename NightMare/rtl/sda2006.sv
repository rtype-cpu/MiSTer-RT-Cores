// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Siemens SDA2006, 32 x 16 bit EEPROM with a serial port, 8 bit control word
//
//  Follows MAME's sda2006.cpp (Tomasz Slanina, BSD-3-Clause).
//  Stream, first bit first: 16 data bits (only to write), 5 address bits,
//  3 command bits, everything LSB first.
//============================================================================

module sda2006
(
    input  logic       clk,
    input  logic       reset,

    input  logic       sclk,
    input  logic       rec,           // control data comes in
    input  logic       di,
    input  logic       di_stb,        // the port that drives rec and di was written
    output logic       dq_n,

    // saved copy
    input  logic [5:0] nv_a,
    input  logic [7:0] nv_din,
    input  logic       nv_we,
    output logic [7:0] nv_dout,
    output logic       written        // one clk per written word
);

logic [15:0] mem[0:31];
logic [31:0] sr;
logic        latch, clk_old, rec_old, stop, reading;
logic  [4:0] ra;
logic  [3:0] pos;

assign dq_n    = !latch;
wire [15:0] nv_w = mem[nv_a[5:1]];
assign nv_dout = nv_a[0] ? nv_w[15:8] : nv_w[7:0];

always_ff @(posedge clk) begin
    written <= 1'b0;
    clk_old <= sclk;
    rec_old <= rec;
    if (di_stb) latch <= di;
    if (rec_old && !rec) stop <= 1'b1;

    if (clk_old && !sclk) begin
        if (reading) begin
            latch <= mem[ra][pos];
            pos   <= pos + 4'd1;
            if (&pos) begin
                reading <= 1'b0;
                sr <= '0;
            end
        end
        else if (stop) begin
            stop <= 1'b0;
            sr   <= '0;
            case (sr[30:29])
                2'b00: begin mem[sr[28:24]] <= sr[23:8]; written <= 1'b1; end
                2'b10: begin ra <= sr[28:24]; pos <= '0; reading <= 1'b1; end
                default: ;
            endcase
        end
        else if (rec) sr <= {latch, sr[31:1]};
    end

    if (nv_we) begin
        // whole words: Quartus 17.0 gets writes to half a word of an array wrong
        mem[nv_a[5:1]] <= nv_a[0] ? {nv_din, nv_w[7:0]} : {nv_w[15:8], nv_din};
    end
    if (reset) begin
        latch <= 1'b0; stop <= 1'b0; reading <= 1'b0; sr <= '0;
        ra <= '0; pos <= '0; clk_old <= 1'b0; rec_old <= 1'b0;
    end
end

endmodule
