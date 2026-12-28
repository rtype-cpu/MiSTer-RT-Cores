// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Analogue part of the Looping sound board
//
//  Drawn from the schematics "I/O-Speech-Sound-Board" (Video Games GmbH, March
//  1982): a square wave made by the CPU (AFA) is given an envelope by a 470 uF
//  capacitor, goes through a volume divider (AVOL1, AVOL2) and four 4016
//  switches bring it, the AY-3-8910 and the speech chip to two amplifiers.
//  R24 has no value in the drawing, it is taken as 1.8k like R23.
//  Voltages are in mV.
//============================================================================

module looping_mix
(
    input  logic        clk,
    input  logic        ce_2m,
    input  logic        reset,

    input  logic  [7:0] ay_a, ay_b, ay_c,
    input  logic signed [7:0] speech,
    input  logic        ay_on, speech_on, balloon_on, synth_on,
    input  logic  [7:0] sen0,

    output logic signed [15:0] out
);

wire asov = sen0[1], avol2 = sen0[2], avol1 = sen0[3], adecay1 = sen0[4], adecay = sen0[5],
     asa  = sen0[6], afa   = sen0[7];

//---------------------------------------------------------- envelope capacitor
// One step every 64 us (128 / 2 MHz). A resistor R moves the voltage by
// dV * 64us / (R * 470uF): 1.2k 119/2^20, 1.8k 79, 2.7k 53, 3.9k 37.
// The current source (3.7 mA) adds 0.504 mV per step up to about 8.1 V.
logic  [6:0] div;
logic signed [27:0] vc;               // mV, 12 fraction bits
wire  signed [15:0] v = 16'(vc >>> 12);
logic signed [27:0] dv;
function automatic logic signed [27:0] f_r(input logic signed [15:0] d, input logic [7:0] k);
    f_r = 28'((32'(d) * $signed({24'd0, k})) >>> 8);
endfunction
always_comb begin
    dv = '0;
    if (asov)                    dv = dv + f_r(16'sd11900 - v, 8'd37);
    if (asa && v < 16'sd8100)    dv = dv + 28'sd2064;
    if (adecay1 && v > 16'sd900) dv = dv - f_r(v - 16'sd900, 8'd119);
    if (adecay  && v > 16'sd900) dv = dv - f_r(v - 16'sd900, 8'd53);
    if (!afa && v < 16'sd11400)  dv = dv + f_r(16'sd11400 - v, 8'd79);
end
always_ff @(posedge clk) begin
    if (ce_2m) begin
        div <= div + 7'd1;
        if (div == 0) vc <= vc + dv;
    end
    if (reset) vc <= '0;
end

//------------------------------------------- volume and the output transistors
// none 1, one 1/2.2, both 0.5/1.7; then 0.6 V less, then 1.2k / 5.9k
logic signed [15:0] vs;
logic signed [15:0] synth;
always_ff @(posedge clk) begin
    case ({avol1, avol2})
        2'b00:   vs <= v;
        2'b11:   vs <= 16'((32'(v) * 75) >>> 8);
        default: vs <= 16'((32'(v) * 116) >>> 8);
    endcase
    synth <= (afa || vs < 16'sd600) ? '0 : 16'(((32'(vs) - 32'sd600) * 52) >>> 8);
end

//------------------------------------------------------------------- switches
wire [9:0] ay_sum = {2'd0, ay_a} + {2'd0, ay_b} + {2'd0, ay_c};
logic signed [15:0] a1, a2;
always_ff @(posedge clk) begin
    a1 <= (ay_on     ? $signed({5'd0, ay_sum, 1'b0} + {6'd0, ay_sum}) : 16'sd0) + (synth_on   ? synth : 16'sd0);
    a2 <= (speech_on ? 16'(speech) * 16'sd10                          : 16'sd0) + (balloon_on ? synth : 16'sd0);
end

//------------------------------------------------------ coupling and amplifier
// 1 nF takes the edges off, 100 nF into the LM380 blocks the DC (about 10 Hz)
logic signed [31:0] lp, dc;
wire  signed [31:0] x  = (32'(a1) + 32'(a2)) <<< 14;
wire  signed [31:0] ac = lp - dc;
always_ff @(posedge clk) begin
    if (ce_2m) begin
        lp <= lp + ((x - lp) >>> 4);
        dc <= dc + ((lp - dc) >>> 15);
        out <= ac >>> 11 > 32'sd32767 ? 16'sd32767 : ac >>> 11 < -32'sd32768 ? -16'sd32768 : 16'(ac >>> 11);
    end
    if (reset) begin lp <= '0; dc <= '0; out <= '0; end
end

endmodule
