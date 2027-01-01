// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Colours of the Video IV board
//
//  Worked out from the board's schematics by sim/colours/colours.py: Y, R-Y and B-Y of each
//  video chip go through a resistor matrix and a transistor pair per colour, then the
//  two chips meet through 470 ohm each. Typical chip levels (black 2.3 V, white 1.0 V
//  above it); the white of one chip alone is 255. The table is the same both ways round.
//============================================================================

// The colours come from Y, R-Y and B-Y through the board's own resistors, from the schematics
// in the manual; this differs from MAME, whose formula gives stronger colours.
module video4_colours
(
    input  logic        clk, reset,
    input  logic  [3:0] c1, c2,
    output logic [23:0] rgb
);

wire [3:0] a = c1 < c2 ? c1 : c2;
wire [3:0] b = c1 < c2 ? c2 : c1;
logic [23:0] q;
always_comb case ({a, b})
    8'h02: q = 24'h499054;
    8'h03: q = 24'h73B27C;
    8'h04: q = 24'h4B4F8F;
    8'h05: q = 24'h6C70AD;
    8'h06: q = 24'h895D51;
    8'h07: q = 24'h70C1CA;
    8'h08: q = 24'hA8695B;
    8'h09: q = 24'hD4907C;
    8'h0A: q = 24'hB7B674;
    8'h0B: q = 24'hCDC893;
    8'h0C: q = 24'h427C4A;
    8'h0D: q = 24'h8E6988;
    8'h0E: q = 24'hC0C5BE;
    8'h0F: q = 24'hFFFFFF;
    8'h12: q = 24'h499054;
    8'h13: q = 24'h73B27C;
    8'h14: q = 24'h4B4F8F;
    8'h15: q = 24'h6C70AD;
    8'h16: q = 24'h895D51;
    8'h17: q = 24'h70C1CA;
    8'h18: q = 24'hA8695B;
    8'h19: q = 24'hD4907C;
    8'h1A: q = 24'hB7B674;
    8'h1B: q = 24'hCDC893;
    8'h1C: q = 24'h427C4A;
    8'h1D: q = 24'h8E6988;
    8'h1E: q = 24'hC0C5BE;
    8'h1F: q = 24'hFFFFFF;
    8'h22: q = 24'h8CFFA0;
    8'h23: q = 24'hB0FFC3;
    8'h24: q = 24'h8ECFD1;
    8'h25: q = 24'hAAEBE5;
    8'h26: q = 24'hC0DC9E;
    8'h27: q = 24'hAEFFF9;
    8'h28: q = 24'hD5E6A7;
    8'h29: q = 24'hF2FFC3;
    8'h2A: q = 24'hDFFFBC;
    8'h2B: q = 24'hEDFFD4;
    8'h2C: q = 24'h85F497;
    8'h2D: q = 24'hC4E6CC;
    8'h2E: q = 24'hE5FFF1;
    8'h2F: q = 24'hFFFFFF;
    8'h33: q = 24'hD3FFE5;
    8'h34: q = 24'hB2E9F3;
    8'h35: q = 24'hCDFFFF;
    8'h36: q = 24'hE3F5C0;
    8'h37: q = 24'hD1FFFF;
    8'h38: q = 24'hF7FFC9;
    8'h39: q = 24'hFFFFE5;
    8'h3A: q = 24'hFFFFDE;
    8'h3B: q = 24'hFFFFF6;
    8'h3C: q = 24'hAAFFBA;
    8'h3D: q = 24'hE6FFEE;
    8'h3E: q = 24'hFFFFFF;
    8'h3F: q = 24'hFFFFFF;
    8'h44: q = 24'h909BFF;
    8'h45: q = 24'hACB7FF;
    8'h46: q = 24'hC2A8CF;
    8'h47: q = 24'hB0F4FF;
    8'h48: q = 24'hD7B1D7;
    8'h49: q = 24'hF4CFF3;
    8'h4A: q = 24'hE0ECEC;
    8'h4B: q = 24'hEFF9FF;
    8'h4C: q = 24'h87C0C8;
    8'h4D: q = 24'hC5B1FC;
    8'h4E: q = 24'hE6F7FF;
    8'h4F: q = 24'hFFFFFF;
    8'h55: q = 24'hC7D2FF;
    8'h56: q = 24'hDDC3E3;
    8'h57: q = 24'hCBFFFF;
    8'h58: q = 24'hF1CDEB;
    8'h59: q = 24'hFFEBFF;
    8'h5A: q = 24'hFBFFFF;
    8'h5B: q = 24'hFFFFFF;
    8'h5C: q = 24'hA4DCDD;
    8'h5D: q = 24'hE0CDFF;
    8'h5E: q = 24'hFFFFFF;
    8'h5F: q = 24'hFFFFFF;
    8'h66: q = 24'hF2B49B;
    8'h67: q = 24'hE0FFF6;
    8'h68: q = 24'hFFBEA4;
    8'h69: q = 24'hFFDCC0;
    8'h6A: q = 24'hFFF8BA;
    8'h6B: q = 24'hFFFFD1;
    8'h6C: q = 24'hBACD95;
    8'h6D: q = 24'hF6BECA;
    8'h6E: q = 24'hFFFFEE;
    8'h6F: q = 24'hFFFFFF;
    8'h77: q = 24'hCFFFFF;
    8'h78: q = 24'hF5FFFF;
    8'h79: q = 24'hFFFFFF;
    8'h7A: q = 24'hFEFFFF;
    8'h7B: q = 24'hFFFFFF;
    8'h7C: q = 24'hA7FFF0;
    8'h7D: q = 24'hE4FFFF;
    8'h7E: q = 24'hFFFFFF;
    8'h7F: q = 24'hFFFFFF;
    8'h88: q = 24'hFFC8AD;
    8'h89: q = 24'hFFE6C9;
    8'h8A: q = 24'hFFFFC3;
    8'h8B: q = 24'hFFFFDA;
    8'h8C: q = 24'hCFD79E;
    8'h8D: q = 24'hFFC8D3;
    8'h8E: q = 24'hFFFFF7;
    8'h8F: q = 24'hFFFFFF;
    8'h99: q = 24'hFFFFE5;
    8'h9A: q = 24'hFFFFDE;
    8'h9B: q = 24'hFFFFF6;
    8'h9C: q = 24'hECF4BA;
    8'h9D: q = 24'hFFE5EE;
    8'h9E: q = 24'hFFFFFF;
    8'h9F: q = 24'hFFFFFF;
    8'hAA: q = 24'hFFFFD8;
    8'hAB: q = 24'hFFFFEF;
    8'hAC: q = 24'hD9FFB3;
    8'hAD: q = 24'hFFFFE8;
    8'hAE: q = 24'hFFFFFF;
    8'hAF: q = 24'hFFFFFF;
    8'hBB: q = 24'hFFFFFF;
    8'hBC: q = 24'hE7FFCB;
    8'hBD: q = 24'hFFFFFF;
    8'hBE: q = 24'hFFFFFF;
    8'hBF: q = 24'hFFFFFF;
    8'hCC: q = 24'h7FE58E;
    8'hCD: q = 24'hBDD6C4;
    8'hCE: q = 24'hDEFFE8;
    8'hCF: q = 24'hFFFFFF;
    8'hDD: q = 24'hF9C7F7;
    8'hDE: q = 24'hFFFFFF;
    8'hDF: q = 24'hFFFFFF;
    8'hEE: q = 24'hFFFFFF;
    8'hEF: q = 24'hFFFFFF;
    8'hFF: q = 24'hFFFFFF;
    default: q = 24'd0;
endcase
always_ff @(posedge clk) rgb <= reset ? 24'd0 : q;

endmodule
