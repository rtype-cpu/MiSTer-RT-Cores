//============================================================================
//  Joinem board: characters and sprites
//
//  One plane of 32 x 32 characters, stored in columns from the bottom to the
//  top, and 32 sprites of 8 x 8 made of the same pictures. On the later boards
//  every column scrolls by itself. A line is put together in one buffer while
//  the other one is shown.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video
(
	input             clk,
	input             ce_pix,

	input             jack,           // board of Jack: 2 bits for each dot, no scroll
	input             sprites_on,

	input       [8:0] v,
	input       [7:0] h,
	input             line_start,     // h and v change with this clock
	input             flip,           // picture turned by 180 degrees
	input       [1:0] bank,           // of the colours

	output reg  [9:0] vram_a,         // character and colour RAM
	input       [7:0] vram_q, cram_q,
	output reg  [7:0] sram_a,         // 00-7F sprites, 80-FF scroll
	input       [7:0] sram_q,
	output reg [12:0] gfx_a,
	input      [23:0] gfx_q,          // three planes, 23-16 is the highest

	output reg  [7:0] pen             // colour bank, colour, dot
);

// ---------------------------------------------------------------- line buffers

reg        side = 0;
reg        we = 0;
reg  [7:0] wx;
reg  [7:0] wd;
reg  [7:0] buf_mem[0:511];
reg  [7:0] buf_q;
always @(posedge clk) begin
	if (we) buf_mem[{side, wx}] <= wd;
	buf_q <= buf_mem[{~side, h ^ {8{flip}}}];
end
always @(posedge clk) if (ce_pix) pen <= buf_q;

// ---------------------------------------------------------------- the line to make

wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
reg  [7:0] y;

typedef enum logic [2:0] {IDLE, COL, COLW, GFX, DOTS, SPR, SPRW} state_t;
state_t    state = IDLE;
reg  [2:0] n;
reg  [4:0] col;
reg  [2:0] dot;
reg  [4:0] num;
reg        spr;

reg  [2:0] colour;
reg [23:0] g;
reg  [7:0] s0, s1, s2;
wire [7:0] ys = jack ? y : y - sram_q;
reg  [2:0] row;

wire [8:0] sy  = {1'b0, y} - {1'b0, s0};
wire       son = sy[8:3] == 0;
wire [8:0] sx  = {1'b0, s1} + {6'd0, dot};

reg        fx;
wire [2:0] bitno = fx ? dot : ~dot;
wire [2:0] pix   = {g[{2'd2, bitno}], g[{2'd1, bitno}], g[{2'd0, bitno}]};

always @(posedge clk) begin
	we <= 0;
	n  <= n + 1'd1;
	case (state)
		IDLE: ;
		// ---- characters, 32 columns
		COL:  begin sram_a <= {1'b1, col, 2'd0}; n <= 0; state <= COLW; end
		COLW: case (n)
			1: begin vram_a <= {col, ~ys[7:3]}; row <= ys[2:0]; end
			3: begin
				gfx_a  <= {jack ? cram_q[4:3] : cram_q[1:0], vram_q, row};
				colour <= jack ? cram_q[2:0] : cram_q[5:3];
				fx <= 0; spr <= 0; n <= 0; state <= GFX;
			end
			default: ;
		endcase
		GFX:  if (n == 1) begin g <= gfx_q; dot <= 0; state <= DOTS; end
		DOTS: begin
			we  <= spr ? (pix != 0 && !sx[8]) : 1'b1;
			wx  <= spr ? sx[7:0] : {col, dot};
			wd  <= {bank, colour, pix};
			dot <= dot + 1'd1;
			if (&dot) begin
				if (spr) begin num <= num - 1'd1; state <= (num == 0) ? IDLE : SPR; end
				else begin
					col   <= col + 1'd1;
					state <= !(&col) ? COL : sprites_on ? SPR : IDLE;
					num   <= 5'd31;
				end
			end
		end
		// ---- sprites, the first one is in front
		SPR:  begin sram_a <= {1'b0, num, 2'd0}; n <= 0; state <= SPRW; end
		SPRW: case (n)
			0: sram_a[1:0] <= 1;
			1: begin s0 <= sram_q; sram_a[1:0] <= 2; end
			2: begin
				s1 <= sram_q; sram_a[1:0] <= 3;
				if (!son) begin num <= num - 1'd1; state <= (num == 0) ? IDLE : SPR; end
			end
			3: s2 <= sram_q;
			4: begin
				gfx_a  <= {jack ? {1'b0, sram_q[3]} : sram_q[1:0], s2, sy[2:0] ^ {3{sram_q[6]}}};
				colour <= jack ? sram_q[2:0] : sram_q[5:3];
				fx <= sram_q[7]; spr <= 1; n <= 0; state <= GFX;
			end
			default: ;
		endcase
		default: state <= IDLE;
	endcase

	if (line_start) begin
		side  <= ~side;
		// one line is shown while the next is made: this one is two lines ahead
		y     <= (v_next == 9'd263 ? 8'd0 : v_next[7:0] + 1'd1) ^ {8{flip}};
		col   <= 0;
		state <= COL;
	end
end

endmodule
