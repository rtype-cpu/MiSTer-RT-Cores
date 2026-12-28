// SPDX-License-Identifier: MIT
// Six-byte 80286 instruction prefetch storage.
// Fetch address generation and bus transactions remain outside this module.
`timescale 1ns/1ps

module spk286_prefetch_queue (
    input  logic       clk, ce,
    input  logic       reset,
    input  logic       flush,
    input  logic       fill_valid,
    input  logic [15:0] fill_data,
    input  logic [1:0] fill_count,
    output logic       fill_ready,
    output logic       consume_valid,
    output logic [7:0] consume_data,
    input  logic       consume_ready,
    output logic [3:0] count
);
    localparam logic [4:0] CAPACITY = 5'd6;

    // Changed for pntnpuzls: a shift register in place of a ring, so that the byte that goes to the
    // decoder comes straight from flip-flops. The behaviour at the ports is the same.
    logic [7:0] storage_q [0:5];
    logic [3:0] count_q;
    logic do_fill, do_consume;

    assign count = count_q;
    assign consume_valid = (count_q != 4'd0);
    assign consume_data = storage_q[0];
    assign fill_ready = (fill_count != 2'd0) &&
                        ({1'b0, count_q} + {2'b00, fill_count} <= CAPACITY);
    assign do_consume = consume_valid && consume_ready;
    assign do_fill = fill_valid && fill_ready;

    always_ff @(posedge clk) if (ce) begin
        if (reset || flush) count_q <= 4'd0;
        else begin
            for (int i = 0; i < 6; i++) begin
                // without a consumed byte the new ones go to count and count + 1, else one place lower
                if (do_consume) begin
                    if (do_fill && count_q == 4'(i + 1)) storage_q[i] <= fill_data[7:0];
                    else if (do_fill && count_q == 4'(i)) storage_q[i] <= fill_data[15:8];
                    else if (i < 5) storage_q[i] <= storage_q[(i < 5) ? i + 1 : 5];
                end
                else if (do_fill && count_q == 4'(i)) storage_q[i] <= fill_data[7:0];
                else if (do_fill && count_q + 4'd1 == 4'(i)) storage_q[i] <= fill_data[15:8];
            end
            count_q <= count_q + (do_fill ? {2'b00, fill_count} : 4'd0) - {3'd0, do_consume};
        end
    end
endmodule
