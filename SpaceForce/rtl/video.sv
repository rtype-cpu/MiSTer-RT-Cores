//============================================================================
//  Space Force, picture
//
//  1024 characters of 8 x 8 dots, 32 x 32. Each one can be moved right and up
//  by 0-15 dots, so they overlap: the later one is on top, dots of colour 0 are
//  clear. A moved character is cut off at the edge of the picture.
//
//  Every line is drawn into a line buffer while the line before it is shown.
//  Up to 3 rows of characters (96) can touch a line.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input            clk,
	input            ce_pix,
	input      [1:0] div,           // 0 is the first clock of a dot
	input            flip,          // from the program: turned around 256 x 256 dots
	input            osd_flip,      // added: the shown 256 x 224 turned by exactly 180 degrees
	input      [8:0] h,
	input      [8:0] v,

	// 0000 red (4 KB)  1000 green  2000 blue
	input            rom_wr,
	input     [13:0] rom_addr,
	input      [7:0] rom_data,

	output     [9:0] ram_a,
	input      [7:0] code_q,
	input      [7:0] attr_q,        // 0 code bit 8, 4-6 let blue, green, red through
	input      [7:0] move_q,        // high half right, low half up

	output reg [2:0] rgb            // red, green, blue; stable at the end of the dot
);

reg  [11:0] cg_a;
wire  [7:0] cg_r, cg_g, cg_b;
dpram #(12) rom_r (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[13:12] == 2'd0)), .a_dout(), .b_addr(cg_a), .b_dout(cg_r));
dpram #(12) rom_g (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[13:12] == 2'd1)), .a_dout(), .b_addr(cg_a), .b_dout(cg_g));
dpram #(12) rom_b (.clk(clk), .a_addr(rom_addr[11:0]), .a_din(rom_data), .a_we(rom_wr & (rom_addr[13:12] == 2'd2)), .a_dout(), .b_addr(cg_a), .b_dout(cg_b));

// ---------------------------------------------------------------- the line to draw

wire       start  = (h == 0) & (div == 0);
wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
wire       draw   = (v_next < 9'd224);
reg        flip_now = 0, osd_now = 0;       // change between two pictures only
reg  [7:0] y;                               // line on the 256 x 256 field of the characters
wire [7:0] v_seen = osd_now ? 8'd223 - v_next[7:0] : v_next[7:0];
always @(posedge clk) begin
	if (ce_pix && v == 9'd240) begin flip_now <= flip; osd_now <= osd_flip; end
end

// ---------------------------------------------------------------- drawing
// A character in row r covers the lines 8r - up to 8r - up + 7. That leaves the
// rows from y / 8 to (y + 15) / 8.

localparam S_IDLE = 2'd0, S_READ = 2'd1, S_LOOK = 2'd2, S_DRAW = 2'd3;
reg  [1:0] state = S_IDLE;
reg  [9:0] n;
reg  [4:0] row_end;
reg  [2:0] dot;
reg        first;                           // ROM not read yet
reg  [8:0] sx;
reg  [2:0] mask;
assign ram_a = n;

wire [8:0] y_top  = {1'b0, y} + 9'd15;
wire [4:0] r_last = y_top[8] ? 5'd31 : y_top[7:3];
wire [8:0] line   = {1'b0, y} + {5'd0, move_q[3:0]} - {1'b0, n[9:5], 3'd0};   // 0-7 when the line is hit
reg        setup;

reg        p1 = 0;
reg  [2:0] pdot;
reg  [8:0] px;
reg  [2:0] pmask;
always @(posedge clk) begin
	p1 <= 0;
	setup <= start & draw;
	if (start) y <= flip_now ? ~v_seen : v_seen;
	case (state)
		S_READ: state <= S_LOOK;
		S_LOOK: begin
			sx    <= {1'b0, n[4:0], 3'd0} + {5'd0, move_q[7:4]};
			mask  <= {attr_q[4], attr_q[5], attr_q[6]};
			cg_a  <= {attr_q[0], code_q, line[2:0]};
			dot   <= 0;
			first <= 1;
			if (line[8:3] == 0) state <= S_DRAW;
			else begin n <= n + 1'd1; state <= (n == {row_end, 5'd31}) ? S_IDLE : S_READ; end
		end
		S_DRAW: begin
			first <= 0;
			if (!first) begin
				p1 <= 1; pdot <= ~dot; px <= sx + {6'd0, dot}; pmask <= mask;
				dot <= dot + 1'd1;
				if (&dot) begin n <= n + 1'd1; state <= (n == {row_end, 5'd31}) ? S_IDLE : S_READ; end
			end
		end
		default: ;
	endcase
	if (setup) begin n <= {y[7:3], 5'd0}; row_end <= r_last; state <= S_READ; end
end
wire [2:0] pen = {cg_b[pdot], cg_g[pdot], cg_r[pdot]};
wire       we  = p1 & (pen != 0) & ~px[8];
wire [2:0] col = {pen[0] & pmask[0], pen[1] & pmask[1], pen[2] & pmask[2]};

// ---------------------------------------------------------------- line buffers
// The half being shown is cleared behind the beam.

wire [7:0] show_x = h[7:0] ^ {8{flip_now ^ osd_now}};
wire       show   = v[0];
wire       wipe   = (div == 2'd3) & ~h[8];
wire [2:0] q0, q1;
dpram #(8, 3) buf0
(
	.clk(clk),
	.a_addr(show ? px[7:0] : show_x), .a_din(show ? col : 3'd0), .a_we(show ? we : wipe), .a_dout(),
	.b_addr(show_x), .b_dout(q0)
);
dpram #(8, 3) buf1
(
	.clk(clk),
	.a_addr(show ? show_x : px[7:0]), .a_din(show ? 3'd0 : col), .a_we(show ? wipe : we), .a_dout(),
	.b_addr(show_x), .b_dout(q1)
);
always @(posedge clk) if (div == 2'd2) rgb <= show ? q1 : q0;

endmodule
