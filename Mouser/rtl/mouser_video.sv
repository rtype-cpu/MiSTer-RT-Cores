//============================================================================
//  Mouser: picture
//
//  32 x 32 characters, every column scrolls by itself, and 15 sprites of
//  16 x 16. A line is put together in one buffer while the other one is shown.
//
//  Colours stay where they are when a column scrolls: the colour cell is taken
//  for each dot. MAME takes one colour for a whole character (as_mame).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module mouser_video
(
	input             clk,
	input             ce_pix,
	input             as_mame,

	input       [8:0] h, v,
	input             line_start,     // h and v change with this clock
	input             flip_x, flip_y, // of the board
	input             turn,           // whole picture turned by 180 degrees (added)

	output reg  [9:0] vram_a,         // character and colour RAM
	input       [7:0] vram_q, cram_q,
	output reg  [7:0] sram_a,         // columns 00-1F, sprites 84-9F and C4-E3
	input       [7:0] sram_q,
	output reg [12:0] gfx_a,
	input       [7:0] gfx0_q, gfx1_q,

	output reg  [5:0] pen
);

// ---------------------------------------------------------------- line buffers

reg        bank = 0;
reg        we = 0;
reg  [7:0] wx;
reg  [5:0] wd;
reg  [5:0] buf_mem[0:511];
reg  [5:0] buf_q;
always @(posedge clk) begin
	if (we) buf_mem[{bank, wx}] <= wd;
	buf_q <= buf_mem[{~bank, h[7:0] ^ {8{turn}}}];
end
always @(posedge clk) if (ce_pix) pen <= buf_q;

// ---------------------------------------------------------------- the line to make

wire [8:0] v_next = (v == 9'd263) ? 9'd0 : v + 1'd1;
reg  [7:0] y;                     // line in the picture of the game
reg        fx, fy;

typedef enum logic [3:0] {IDLE, SCROLL, SCROLL2, CELL, CELL2, GFX, GFX2, DOTS, SPR, SPR2, SGFX, SGFX2, SDOTS} state_t;
state_t    state = IDLE;
reg  [1:0] n;                     // byte of a sprite
reg  [4:0] col;
reg  [2:0] dot;
reg  [7:0] p0, p1;
reg  [3:0] colour;
reg        spr;                   // dots of a sprite

// character: line of the character RAM and of the colour RAM
wire [7:0] scrolled = (y + sram_q) ^ {8{fy}};
wire [7:0] top      = {scrolled[7:3], 3'd0} - sram_q;    // where MAME takes the colour
wire [7:0] cline    = as_mame ? top : (y ^ {8{fy}});
reg  [7:0] sl;
reg  [4:0] vrow, crow;
reg  [7:0] code;

// sprites
reg  [7:0] sp;
reg  [7:0] s0, s1, s2;
reg  [8:0] sx;                    // left edge, 9 bits signed
reg  [3:0] srow;
reg        half;
wire [7:0] sy_game = fy ? (s2 - 8'd1) : (8'hEF - s2);
wire [7:0] sy_diff = y - sy_game;
wire       spr_on  = s1[4] && !sy_diff[7:4];
wire       sfx     = s0[6] ^ fx;
wire       sfy     = s0[7] ^ fy;
wire [8:0] dx      = sx + {5'd0, half, dot};

wire [2:0] bitno = (spr ? sfx : fx) ? dot : ~dot;
wire [1:0] pix   = {p1[bitno], p0[bitno]};

always @(posedge clk) begin
	we <= 0;
	case (state)
		IDLE: ;
		// ---- characters, left to right on the screen
		SCROLL:  begin sram_a <= {3'd0, col ^ {5{fx}}}; state <= SCROLL2; n <= 0; end
		SCROLL2: begin n <= n + 1'd1; if (n == 2) begin sl <= scrolled; vrow <= scrolled[7:3]; crow <= cline[7:3]; state <= CELL; end end
		CELL:    begin vram_a <= {vrow, col ^ {5{fx}}}; n <= 0; state <= CELL2; end
		CELL2:   begin
			n <= n + 1'd1;
			if (n == 0) vram_a <= {crow, col ^ {5{fx}}};
			if (n == 1) code <= vram_q;
			if (n == 3) begin
				colour <= cram_q[3:0];
				gfx_a  <= {cram_q[6] | cram_q[4], cram_q[5], code, sl[2:0]};
				state  <= GFX;
			end
		end
		GFX:     state <= GFX2;
		GFX2:    begin n <= n + 1'd1; if (n == 1) begin {p1, p0} <= {gfx1_q, gfx0_q}; dot <= 0; spr <= 0; state <= DOTS; end end
		DOTS:    begin
			we <= 1; wx <= {col, dot}; wd <= {colour, pix};
			dot <= dot + 1'd1;
			if (&dot) begin
				col <= col + 1'd1;
				state <= (&col) ? SPR : SCROLL;
				sp <= 8'h84; n <= 0;
			end
		end
		// ---- sprites, a later one covers an earlier one
		SPR:     begin sram_a <= {sp[7:2], n}; state <= SPR2; half <= 0; end
		SPR2:    begin
			half <= ~half;
			if (half) begin
				state <= SPR; n <= n + 1'd1;
				case (n)
					0: s0 <= sram_q;
					1: s1 <= sram_q;
					2: s2 <= sram_q;
					3: begin sx <= fx ? 9'd240 - {1'b0, sram_q} : {1'b0, sram_q}; srow <= sy_diff[3:0] ^ {4{sfy}}; state <= spr_on ? SGFX : IDLE; end
				endcase
				if (n == 3 && !spr_on) begin
					sp <= (sp == 8'h9C) ? 8'hC4 : sp + 8'd4;
					state <= (sp == 8'hE0) ? IDLE : SPR;
				end
			end
		end
		SGFX:    begin gfx_a <= {1'b1, s1[5], s0[5:0], srow[3], half ^ sfx, srow[2:0]}; n <= 0; state <= SGFX2; end
		SGFX2:   begin n <= n + 1'd1; if (n == 2) begin {p1, p0} <= {gfx1_q, gfx0_q}; dot <= 0; spr <= 1; colour <= s1[3:0]; state <= SDOTS; end end
		SDOTS:   begin
			we <= |pix && !dx[8]; wx <= dx[7:0]; wd <= {colour, pix};
			dot <= dot + 1'd1;
			if (&dot) begin
				half <= ~half; n <= 0;
				if (!half) state <= SGFX;
				else begin
					sp <= (sp == 8'h9C) ? 8'hC4 : sp + 8'd4;
					state <= (sp == 8'hE0) ? IDLE : SPR;
				end
			end
		end
		default: state <= IDLE;
	endcase

	if (line_start) begin
		bank  <= ~bank;
		// one line is shown while the next is made: this one is two lines ahead
		y     <= (v_next == 9'd263 ? 8'd0 : v_next[7:0] + 1'd1) ^ {8{turn}};
		{fx, fy} <= {flip_x, flip_y};
		col   <= 0;
		state <= SCROLL;
	end
end

endmodule
