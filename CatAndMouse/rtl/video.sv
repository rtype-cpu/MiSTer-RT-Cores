//============================================================================
//  Picture of the Zaccaria 1B11106 board (Cat'n Mouse), after the circuit
//  diagram of its sister Lazarian: 32 x 32 characters, one TTL object of
//  32 x 32 dots, one shell per line, two area effects and three Signetics
//  2636. A PLA (82S100) mixes them.
//
//  h and v are the counters of the board. The first dot of a line is h = 8,
//  the lines are v = 8 to 254.
//
//  Everything is worked out from h and v without shift registers, so that the
//  picture can be turned. The delays of the board are in the formulas:
//    characters   loaded when h ends in 7: tile c is seen at h = 8c + 8
//    shell, areas compared with h, seen one dot later (10I)
//    TTL object   loaded when the sum ends in 3: seen 4 dots later
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The first 8 dots of a line are empty, from the schematics of Lazarian; this differs from
// MAME, which shows characters there.
//
// The large object loses its last 3 dots and wraps round at the edges, from the schematics of
// Lazarian; this differs from MAME.
module video #(parameter MAME = 0)
(
	input             clk,
	input             ce_dot,       // last clk of a dot
	input             ce_pla,       // three clk before: everything the PLA needs is there
	input             eff1_time,    // the line's first effect byte is read (colour burst on the board)

	input       [7:0] h,            // already turned
	input       [8:0] v,
	input       [2:0] pvi_n,        // colours of the 2636, active low
	input             blank,

	// characters and effects
	output      [9:0] bg_a,
	input       [7:0] bg_q,
	output      [8:0] eff_a,
	input       [7:0] eff_q,

	// registers
	input       [7:0] cnt_eff,
	input       [7:0] cnt_nav,
	input       [7:0] wcoh,
	input       [7:0] wcov,
	input             nav_bank,
	input             coarse,       // the changed comparator 13I: shell in steps of 4 dots

	input             rom_wr,
	input      [15:0] rom_addr,     // 6000 characters 3 x 2K, 8000 object 4K, 9000 PLA
	input       [7:0] rom_data,

	output reg [23:0] rgb
);

// ---------------------------------------------------------------- characters

wire [7:0] bx = h - 8'd8;
assign bg_a = {v[7:3], bx[7:3]};
wire [10:0] gfx_a = {bg_q, v[2:0]};
wire  [7:0] gq[0:2];
genvar g;
generate for (g = 0; g < 3; g = g + 1) begin : gfx
	dpram #(11) rom
	(
		.clk(clk), .a_addr(rom_addr[10:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:11] == 5'd12 + g[4:0]), .a_dout(),
		.b_addr(gfx_a), .b_dout(gq[g])
	);
end endgenerate
// The shift registers are held clear in the blanking and first loaded at the
// end of h = 15, so the first 8 dots stay empty.
wire [2:0] bk = (h < 8'd16 && MAME == 0) ? 3'd0 : {gq[2][~bx[2:0]], gq[1][~bx[2:0]], gq[0][~bx[2:0]]};

// ---------------------------------------------------------------- effects

wire abeff1 = ~cnt_eff[0], abeff2 = ~cnt_eff[1], area2 = cnt_eff[2];
wire neg1 = ~cnt_eff[5], neg2 = ~cnt_eff[6];
assign eff_a = {eff1_time, v[7:0]};
reg [7:0] eff1_v;
reg       eff1_q;
always @(posedge clk) begin eff1_q <= eff1_time; if (eff1_q) eff1_v <= eff_q; end

wire [7:0] ex = (MAME != 0) ? h + 8'd1 : h - 8'd1;
wire       ex_on = (MAME != 0) || h != 8'd8;             // 10I is held clear in the blanking
wire [6:0] m2 = {5'd0, {2{coarse}}};
wire [6:0] l1 = ex[7] ? eff1_v[6:0] : ~eff1_v[6:0];
wire [6:0] l2 = (ex[7] ? eff_q[6:0] : ~eff_q[6:0]) | m2;
wire [6:0] e2 = ex[6:0] | m2;
wire cmp1  = ex[7] ? (ex[6:0] < l1) : (ex[6:0] > l1);
wire cmp2  = ex[7] ? (e2 < l2) : (e2 > l2);
wire eff1  = ex_on & abeff1 & (cmp1 ^ neg1);
wire eff2  = ex_on & abeff2 & (cmp2 ^ neg2) & area2;
wire shell = ex_on & abeff2 & ~area2 & ((ex | {1'b0, m2}) == (eff_q | {1'b0, m2}));

// ---------------------------------------------------------------- TTL object

wire [7:0] sh = h + wcoh - 8'd4;                          // 0-31 inside
wire [8:0] sv9 = {1'b0, v[7:0]} + {1'b0, wcov};
wire [7:0] sv = sv9[7:0];
// The enable (10I) is one dot late, so it cuts the last 3 dots, and the shift
// register is held clear until h = 9. MAME shows neither and doesn't wrap round.
wire [7:0] nav_x0 = 8'd5 - wcoh;
wire       nav_x = (MAME != 0) ? (sh < 8'd32 && {1'b0, h} + 9'd1 >= {1'b0, nav_x0}) : (sh < 8'd29 && h - {6'd0, sh[1:0]} >= 8'd10);
wire       nav_y = (sv < 8'd32) && (MAME == 0 || sv9[8] || wcov == 0);
wire [7:0] nq;
dpram #(12) nav_rom
(
	.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr && rom_addr[15:12] == 4'd8), .a_dout(),
	.b_addr({nav_bank, cnt_nav[7:5], sv[4:0], sh[4:2]}), .b_dout(nq)
);
wire [7:0] ns  = nq << {sh[1:0], 1'b0};
wire [1:0] nav = (nav_x && nav_y && !cnt_nav[0]) ? ns[7:6] : 2'd0;     // bit 0 NAV0

// ---------------------------------------------------------------- PLA
//
// 48 terms of 5 bytes: for each input two fuses (low byte first), 0 = the term
// wants the input low / high. The fifth byte: 0 = the term drives the output.
// The last byte turns outputs over.

// For each term which inputs may be high, which may be low, and its outputs
reg [15:0] fuse_1[0:47], fuse_0[0:47];
reg  [7:0] outs[0:47];
reg  [7:0] pla_xor = 0;
reg  [5:0] pn = 0;
reg  [2:0] pb = 0;
wire       pla_wr = rom_wr && rom_addr[15:8] == 8'h90;
always @(posedge clk) if (pla_wr) begin
	if (rom_addr[7:0] == 8'd3) begin pn <= 0; pb <= 0; end
	else if (rom_addr[7:0] > 8'd3) begin
		if (pn < 6'd48) begin
			if (pb == 3'd4) outs[pn] <= ~rom_data;
			else begin
				fuse_1[pn] <= {rom_data[6], rom_data[4], rom_data[2], rom_data[0], fuse_1[pn][15:4]};
				fuse_0[pn] <= {rom_data[7], rom_data[5], rom_data[3], rom_data[1], fuse_0[pn][15:4]};
			end
			pb <= (pb == 3'd4) ? 3'd0 : pb + 3'd1;
			if (pb == 3'd4) pn <= pn + 6'd1;
		end
		else if (rom_addr[7:0] == 8'd244) pla_xor <= rom_data;
	end
end

reg [15:0] pi;
always @(posedge clk) pi <= {cnt_eff[4:3], eff2, eff1, shell, bk, pvi_n, cnt_nav[3:1], nav};
reg [47:0] hit;
reg  [7:0] po;
integer i;
always @(posedge clk) if (ce_pla)
	for (i = 0; i < 48; i = i + 1) hit[i] <= ((pi & ~fuse_1[i]) | (~pi & ~fuse_0[i])) == 16'd0;
reg [7:0] sum;
reg       ce_sum;
always @(posedge clk) ce_sum <= ce_pla;
always @(posedge clk) if (ce_sum) begin
	sum = 0;
	for (i = 0; i < 48; i = i + 1) if (hit[i]) sum = sum | outs[i];
	po <= sum ^ pla_xor;
end

// ---------------------------------------------------------------- colours
//
// Three bits for red and green, two for blue, through open collector gates and
// emitter followers. The levels are MAME's reading of the resistors.

function [7:0] lev(input [2:0] n);
	case (n)
		3'd0: lev = 8'd0;   3'd1: lev = 8'd40;  3'd2: lev = 8'd51;  3'd3: lev = 8'd87;
		3'd4: lev = 8'd123; 3'd5: lev = 8'd189; 3'd6: lev = 8'd224; 3'd7: lev = 8'd255;
	endcase
endfunction
function [7:0] blev(input [1:0] n);
	case (n) 2'd0: blev = 8'd0; 2'd1: blev = 8'd70; 2'd2: blev = 8'd165; 2'd3: blev = 8'd255; endcase
endfunction
always @(posedge clk) if (ce_dot) rgb <= blank ? 24'd0 : {lev({po[3], po[0], po[6]}), lev({po[4], po[1], po[7]}), blev({po[5], po[2]})};

endmodule
