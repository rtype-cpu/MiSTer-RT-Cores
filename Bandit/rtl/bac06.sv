//============================================================================
//  One BAC06 tile layer
//
//  Works one line ahead: during a line it fetches the 33 groups of 8 dots of
//  the next one. A group is 32 bits of dots and 4 of colour. All scroll rules
//  are those worked out for the chip in MAME (decbac06.cpp), written new here.
//  In the column major mode the chip counts X backwards, so the picture runs the
//  other way: MAME describes the same thing as mirrored tiles and a negative
//  scroll.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// TEXT: 8 x 8 tiles, otherwise 16 x 16. HALF: the ROMs hold 2048 tiles, the rest is clear.
module bac06 #(parameter TEXT = 0, HALF = 0, AW = 10)
(
	input             clk,
	input             reset,

	// 68000
	input      [12:1] cpu_a,
	input      [15:0] cpu_d,
	input       [1:0] we_ctrl,     // cpu_a[4:1], 0-3 control, 8-11 scroll
	input       [1:0] we_col, we_row, we_vram,
	output     [15:0] q_col, q_row, q_vram,

	input             mame,        // simulation: the shape 1 rule of MAME

	input             start,       // one clock, first of the line
	input             run,         // the next line is part of the picture
	input       [7:0] y,           // next line, turned already
	input             bank,        // buffer that is shown

	output            rom_req,
	output     [18:3] rom_addr,
	input             rom_gnt,
	input      [63:0] rom_q,
	input             rom_ok,

	input       [7:0] x,           // dot to show, turned already
	output      [3:0] pen,         // two clocks later
	output      [3:0] colour,
	output            flip_bit,
	output reg        busy = 0
);

////////////////////   REGISTERS   ////////////////////

reg [15:0] ctrl0 = 0, sx = 0, sy = 0;
reg  [1:0] shape = 0;
reg  [3:0] csh = 0, rsh = 0;
always @(posedge clk) begin
	case (cpu_a[4:1])
		4'd0: begin if (we_ctrl[1]) ctrl0[15:8] <= cpu_d[15:8]; if (we_ctrl[0]) ctrl0[7:0] <= cpu_d[7:0]; end
		4'd3: if (we_ctrl[0]) shape <= cpu_d[1:0];
		4'd8: begin if (we_ctrl[1]) sx[15:8] <= cpu_d[15:8]; if (we_ctrl[0]) sx[7:0] <= cpu_d[7:0]; end
		4'd9: begin if (we_ctrl[1]) sy[15:8] <= cpu_d[15:8]; if (we_ctrl[0]) sy[7:0] <= cpu_d[7:0]; end
		4'd10: if (we_ctrl[0]) csh <= cpu_d[3:0];
		4'd11: if (we_ctrl[0]) rsh <= cpu_d[3:0];
		default: ;
	endcase
	if (reset) begin ctrl0 <= 0; sx <= 0; sy <= 0; shape <= 0; csh <= 0; rsh <= 0; end
end
wire   row_major = ctrl0[1];
assign flip_bit  = ctrl0[7];

////////////////////   MEMORIES   ////////////////////

reg      [5:0] col_a;
reg      [8:0] row_a;
reg   [AW-1:0] map_a;
wire    [15:0] col_v, row_v, map_v;
ram16 #(6)  ram_col (.clk(clk), .a_addr(cpu_a[6:1]),  .a_din(cpu_d), .a_we(we_col),  .a_dout(q_col),  .b_addr(col_a), .b_dout(col_v));
ram16 #(9)  ram_row (.clk(clk), .a_addr(cpu_a[9:1]),  .a_din(cpu_d), .a_we(we_row),  .a_dout(q_row),  .b_addr(row_a), .b_dout(row_v));
ram16 #(AW) ram_map (.clk(clk), .a_addr(cpu_a[AW:1]), .a_din(cpu_d), .a_we(we_vram), .a_dout(q_vram), .b_addr(map_a), .b_dout(map_v));

////////////////////   LINE   ////////////////////

localparam [3:0] S_IDLE = 0, S_ROW = 1, S_ROW2 = 2, S_ROW3 = 3, S_COL = 4, S_COL2 = 5, S_COL3 = 6, S_MAP = 7, S_MAP2 = 8, S_MAP3 = 9, S_ROM = 10, S_PUT = 11;
reg  [3:0] st = S_IDLE;
reg  [5:0] k = 0;                     // group
reg [15:0] x0, y0;                    // map position of the left dot and of the line
reg  [2:0] fine[0:1];
reg  [9:0] yt;

wire [15:0] gx  = x0 + {7'd0, k, 3'd0};               // counts up from left to right
wire  [9:0] u   = row_major ? gx[9:0] : ~gx[9:0];     // position in the map
wire [15:0] row_i = (y0 >> rsh) & (16'h01FF >> rsh);
wire [15:0] col_i = ({3'd0, gx[15:3]} >> csh) & (16'h003F >> csh);
wire  [5:0] c = u[9:4], r = yt[9:4];                  // tiles of 16 dots

reg [11:0] at;
always @* begin
	if (TEXT) case (shape)
		2'd0:    at = {u[9:8], yt[7:3], u[7:3]};
		2'd2:    at = {yt[9:3], u[7:3]};
		default: at = {u[8], yt[8], yt[7:3], u[7:3]};
	endcase
	else case (shape)
		2'd0:    at = row_major ? {2'd0, c[5:4], r[3:0], c[3:0]} : {2'd0, c, r[3:0]};
		2'd2:    at = {2'd0, r, c[3:0]};
		// the end of the game has this map in the other order
		default: at = (row_major | mame) ? {2'd0, c[4], r[4:0], c[3:0]} : {2'd0, r[4], c[4:0], r[3:0]};
	endcase
end

wire [15:0] want = TEXT ? {1'b0, map_v[11:0], yt[2:1]} : {map_v[11:0], yt[3:0]};
reg  [15:0] have_a;
reg         have = 0, sent = 0;
reg  [63:0] data;
assign rom_req  = (st == S_ROM) & ~sent & ~(have & (have_a == want));
assign rom_addr = want;

// the 8 dots, left one first in the highest bits of each plane
wire        half = TEXT ? yt[0] : u[3];
function [31:0] sort(input [63:0] d, input half, input forward);
	reg [31:0] b;
	reg  [2:0] n;
	begin
		b = TEXT ? (half ? d[63:32] : d[31:0])
		         : (half ? {d[63:56], d[47:40], d[31:24], d[15:8]} : {d[55:48], d[39:32], d[23:16], d[7:0]});
		for (int i = 0; i < 8; i++) begin
			n = forward ? ~i[2:0] : i[2:0];
			sort[4 * i +: 4] = {b[{2'd3, n}], b[{2'd2, n}], b[{2'd1, n}], b[{2'd0, n}]};
		end
	end
endfunction
reg         put = 0;
reg   [6:0] put_a;
reg  [35:0] put_d;                    // dot 0 in the lowest bits

always @(posedge clk) begin
	put <= 0;
	case (st)
		S_ROW:  begin row_a <= row_i[8:0]; st <= S_ROW2; end
		S_ROW2: st <= S_ROW3;
		S_ROW3: begin x0 <= x0 + (ctrl0[2] ? row_v : 16'd0); k <= 0; have <= 0; st <= S_COL; end
		S_COL:  begin fine[~bank] <= x0[2:0]; col_a <= col_i[5:0]; st <= S_COL2; end
		S_COL2: st <= S_COL3;
		S_COL3: begin yt <= y0[9:0] + (ctrl0[3] ? col_v[9:0] : 10'd0); st <= S_MAP; end
		S_MAP:  begin map_a <= at[AW-1:0]; st <= S_MAP2; end
		S_MAP2: st <= S_MAP3;
		S_MAP3: begin sent <= 0; st <= S_ROM; end
		S_ROM: begin
			if (have & (have_a == want)) st <= S_PUT;
			if (rom_gnt) sent <= 1;
			if (rom_ok) begin data <= rom_q; have <= 1; have_a <= want; st <= S_PUT; end
		end
		S_PUT: begin
			put <= 1; put_a <= {~bank, k}; put_d <= {map_v[15:12], (HALF && map_v[11]) ? 32'd0 : sort(data, half, row_major)};
			k <= k + 1'd1; st <= (k == 6'd32) ? S_IDLE : S_COL; if (k == 6'd32) busy <= 0;
		end
		default: ;
	endcase
	if (start) begin
		x0 <= row_major ? sx : -sx - 16'h0100;
		y0 <= sy + {8'd0, y};
		st <= run ? S_ROW : S_IDLE; busy <= run; sent <= 0;
	end
end

////////////////////   BUFFERS   ////////////////////

wire  [8:0] p = {1'b0, x} + {6'd0, fine[bank]};
reg   [2:0] p_r;
wire [35:0] g;
ram1 #(7, 36) lines (.clk(clk), .we(put), .waddr(put_a), .din(put_d), .addr({bank, p[8:3]}), .dout(g));
always @(posedge clk) p_r <= p[2:0];
assign pen    = g[{p_r, 2'd0} +: 4];
assign colour = g[35:32];

endmodule
