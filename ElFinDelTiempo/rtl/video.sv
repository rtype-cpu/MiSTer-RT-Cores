//============================================================================
//  El Fin Del Tiempo: characters, sprites and shots
//
//  Two planes of 32 x 32 characters: a fixed one with one colour, and in front
//  of it one with 8 colours whose columns scroll one by one. Then 8 sprites of
//  16 x 16 and 8 shots. A line is put together in one buffer while the other
//  one is shown.
//
//  Video RAM: 000 characters, 800 scroll and colour of each column, 840
//  sprites, 860 shots, C00 characters of the fixed plane.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Shots are dashes of four dots, as in a video of a real board; this differs from MAME, which
// draws one dot.
module video
(
	input             clk,
	input             ce_pix,
	input             as_mame,        // shots and order of the sprites as in MAME

	input       [8:0] v,
	input       [7:0] h,
	input             line_start,     // h and v change with this clock
	input             turn,           // whole picture turned by 180 degrees (added)
	input       [2:0] bank,

	output reg [11:0] vram_a,
	input       [7:0] vram_q,
	output reg [13:0] gfx_a,
	input      [23:0] gfx_q,          // three planes, 23-16 is the highest
	output reg [10:0] fix_a,
	input       [7:0] fix_q,

	output reg  [7:0] pen,            // colour and dot, dot 0 is transparent
	output reg        fixed,          // dot of the fixed plane
	output reg        shot
);

// ---------------------------------------------------------------- line buffers

reg        side = 0;
reg        we = 0;
reg  [7:0] wx;
reg  [9:0] wd;                        // shot, fixed, colour, dot
reg  [9:0] buf_mem[0:511];
reg  [9:0] buf_q;
always @(posedge clk) begin
	if (we) buf_mem[{side, wx}] <= wd;
	buf_q <= buf_mem[{~side, h ^ {8{turn}}}];
end
always @(posedge clk) if (ce_pix) {shot, fixed, pen} <= buf_q;

// what is already in the line made now: sprites do not cover earlier ones
reg [255:0] taken;

// ---------------------------------------------------------------- the line to make

wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
reg  [7:0] y;

typedef enum logic [3:0] {IDLE, COL, COLW, GFX, DOTS, SPR, SPRW, SGFX, SDOTS, SHOT, SHOTW, SHOTD} state_t;
state_t    state = IDLE;
reg  [2:0] n;
reg  [4:0] col;
reg  [2:0] dot;
reg  [2:0] num;
reg        half;

reg  [7:0] scroll;
reg  [4:0] colour;
reg [23:0] g;
reg  [7:0] f;
wire [7:0] ys = y + scroll;

reg  [7:0] b0, b1, b3;
wire [7:0] sy  = y - (8'd240 - b0);
wire       son = !sy[7:4] && (b0 != 0 || b3 != 0);
wire [3:0] row = sy[3:0] ^ {4{b1[7]}};
wire [8:0] sx  = {1'b0, b3} + {5'd0, half, dot};

wire [2:0] bitno = (state == SDOTS && b1[6]) ? dot : ~dot;
wire [2:0] pix   = {g[{2'd2, bitno}], g[{2'd1, bitno}], g[{2'd0, bitno}]};
wire       fpix  = f[~dot];

// shots: MAME draws one dot, a Galaxian board four
wire [7:0] shot_x = as_mame ? 8'd248 - b3 : 8'd251 - b3 + {6'd0, dot[1:0]};
wire       shot_y = y == 8'd0 - b1;

always @(posedge clk) begin
	we <= 0;
	n  <= n + 1'd1;
	case (state)
		IDLE: ;
		// ---- both planes, 32 columns
		COL:  begin vram_a <= {6'b100000, col, 1'b0}; n <= 0; state <= COLW; end
		COLW: case (n)
			0: vram_a <= {6'b100000, col, 1'b1};
			1: begin scroll <= vram_q; vram_a <= {2'b11, y[7:3], col}; end
			2: begin colour <= vram_q[4:0]; vram_a <= {2'b00, ys[7:3], col}; end
			3: fix_a <= {vram_q, y[2:0]};
			4: begin gfx_a <= {bank, vram_q, ys[2:0]}; n <= 0; state <= GFX; end
			default: ;
		endcase
		GFX:  if (n == 2) begin g <= gfx_q; f <= fix_q; dot <= 0; state <= DOTS; end
		DOTS: begin
			we  <= 1; wx <= {col, dot};
			wd  <= pix != 0 ? {2'b00, colour, pix} : {1'b0, fpix, 8'd0};
			dot <= dot + 1'd1;
			if (&dot) begin
				col   <= col + 1'd1;
				state <= (&col) ? SPR : COL;
				num   <= 0;
			end
		end
		// ---- sprites
		SPR:  begin vram_a <= {7'b1000010, num, 2'd0}; n <= 0; half <= 0; state <= SPRW; end
		SPRW: case (n)
			0: vram_a[1:0] <= 1;
			1: begin b0 <= vram_q; vram_a[1:0] <= 2; end
			2: begin b1 <= vram_q; vram_a[1:0] <= 3; end
			3: colour <= {2'b00, vram_q[2:0]};
			4: b3 <= vram_q;
			5: begin
				n <= 0;
				if (son) state <= SGFX;
				else begin num <= num + 1'd1; state <= (&num) ? SHOT : SPR; end
			end
			default: ;
		endcase
		SGFX: begin
			if (n == 0) gfx_a <= {bank, b1[5:0], row[3], half ^ b1[6], row[2:0]};
			if (n == 3) begin g <= gfx_q; dot <= 0; state <= SDOTS; end
		end
		SDOTS: begin
			if (pix != 0 && !sx[8] && (as_mame || !taken[sx[7:0]])) begin
				we <= 1; wx <= sx[7:0]; wd <= {2'b00, colour, pix};
				taken[sx[7:0]] <= 1;
			end
			dot <= dot + 1'd1;
			if (&dot) begin
				half <= 1; n <= 0; state <= SGFX;
				if (half) begin num <= num + 1'd1; state <= (&num) ? SHOT : SPR; end
			end
		end
		// ---- shots
		SHOT:  begin vram_a <= {7'b1000011, num, 2'd1}; n <= 0; state <= SHOTW; end
		SHOTW: case (n)
			0: vram_a[1:0] <= 3;
			1: b1 <= vram_q;
			2: begin b3 <= vram_q; dot <= 0; state <= SHOTD; end
			default: ;
		endcase
		SHOTD: begin
			we  <= shot_y; wx <= shot_x; wd <= 10'h200;
			dot <= dot + 1'd1;
			if (as_mame || dot[1:0] == 3) begin num <= num + 1'd1; state <= (&num) ? IDLE : SHOT; end
		end
		default: state <= IDLE;
	endcase

	if (line_start) begin
		side  <= ~side;
		// one line is shown while the next is made: this one is two lines ahead
		y     <= (v_next == 9'd263 ? 8'd0 : v_next[7:0] + 1'd1) ^ {8{turn}};
		col   <= 0;
		taken <= 0;
		state <= COL;
	end
end

endmodule
