//============================================================================
//  Super Wing: picture
//
//  Two layers of 8 x 8 characters that lie side by side: the front layer covers
//  dots 0-223, the back layer dots 224-255. The first 64 bytes of the back
//  layer are the list of 32 sprites of 16 x 16; the first in the list is on top.
//  A line is put together in one buffer while the other one is shown.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module superwng_video
(
	input             clk,
	input             ce_pix,

	input       [8:0] h, v,
	input             line_start,     // h and v change with this clock
	input             flip,           // of the board
	input             turn,           // whole picture turned by 180 degrees (added)
	input             tile_bank,

	output reg [10:0] vram_a,         // bit 10: front layer
	input       [7:0] code_q, attr_q,
	output reg [13:0] gfx_a,
	input       [7:0] gfx_q,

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
reg  [7:0] y;                     // line on the screen of the game
reg        fl;

typedef enum logic [2:0] {IDLE, CELL, CELL2, GFX, DOTS, SPR, SPR2} state_t;
state_t    state = IDLE;
reg  [1:0] n;
reg  [4:0] col;                   // on the screen
reg  [1:0] dot;
reg        half;                  // right half of a character
reg  [7:0] p;
reg  [3:0] colour;
reg        spr;                   // dots of a sprite
reg        rev;                   // dots run from right to left

// characters: cell under the beam, seen from the program
wire [4:0] tcol = col ^ {5{fl}};
wire       front = tcol < 5'd28;
wire [4:0] mcol = front ? tcol : tcol + 5'd8;     // the back layer lies 64 dots further
wire [7:0] ty   = y ^ {8{fl}};

// sprites
reg  [4:0] sp;
reg        second;                // second byte pair of a sprite
reg  [7:0] s0, s2;
reg  [1:0] quad;                  // four dots at a time
reg  [8:0] sx;
wire [7:0] sy_diff = y - attr_q;  // only used while the pair is read
reg  [3:0] srow;
wire [8:0] dx = sx + {5'd0, quad, dot};

wire [1:0] bitno = rev ? dot : ~dot;
wire [1:0] pix   = {p[{1'b1, bitno}], p[{1'b0, bitno}]};

always @(posedge clk) begin
	we <= 0;
	case (state)
		IDLE: ;
		// ---- characters, left to right on the screen
		CELL:    begin vram_a <= {front, ty[7:3], mcol}; n <= 0; state <= CELL2; end
		CELL2:   begin
			n <= n + 1'd1;
			if (n == 2) begin
				colour <= attr_q[3:0];
				rev    <= attr_q[7] ^ fl;
				// left half of a character is its second group of 8 bytes
				gfx_a  <= {tile_bank, code_q[7], attr_q[6], code_q[6:0], ~(attr_q[7] ^ fl), ty[2:0] ^ {3{attr_q[7]}}};
				half <= 0; spr <= 0; n <= 0; state <= GFX;
			end
		end
		GFX:     begin n <= n + 1'd1; if (n == 2) begin p <= gfx_q; dot <= 0; state <= DOTS; end end
		DOTS:    begin
			we  <= !spr || (|pix && !dx[8]);
			wx  <= spr ? dx[7:0] : {col, half, dot};
			wd  <= {colour, pix};
			dot <= dot + 1'd1;
			if (&dot) begin
				n <= 0;
				if (!spr) begin
					half     <= ~half;
					gfx_a[3] <= ~gfx_a[3];
					if (!half) state <= GFX;
					else begin
						col   <= col + 1'd1;
						state <= (&col) ? SPR : CELL;
						sp <= 5'd31; second <= 0;
					end
				end
				else begin
					quad     <= quad + 1'd1;
					gfx_a[3] <= ~gfx_a[3];
					if (quad[0]) gfx_a[4] <= ~gfx_a[4];
					if (&quad) begin sp <= sp - 1'd1; second <= 0; state <= |sp ? SPR : IDLE; end
					else state <= GFX;
				end
			end
		end
		// ---- sprites, from the last to the first
		SPR:     begin vram_a <= {5'd0, sp, second}; n <= 0; state <= SPR2; end
		SPR2:    begin
			n <= n + 1'd1;
			if (n == 2) begin
				n <= 0; second <= 1; state <= SPR;
				if (!second) begin
					s0   <= code_q;
					srow <= sy_diff[3:0] ^ {4{~code_q[1]}};
					// MAME does not wrap a sprite around: y can not be less than its line
					if (!code_q[0] || y < attr_q || |sy_diff[7:4]) begin
						second <= 0; sp <= sp - 1'd1; state <= |sp ? SPR : IDLE;
					end
				end
				else begin
					sx     <= 9'd240 - {1'b0, code_q};
					colour <= attr_q[3:0];
					rev    <= ~s0[1];
					quad   <= 0; spr <= 1;
					gfx_a  <= {2'b01, s0[7:2], srow[3], ~s0[1], s0[1], srow[2:0]};
					state  <= GFX;
				end
			end
		end
		default: state <= IDLE;
	endcase

	if (line_start) begin
		bank  <= ~bank;
		// one line is shown while the next is made: this one is two lines ahead
		y     <= (v_next == 9'd263 ? 8'd0 : v_next[7:0] + 1'd1) ^ {8{turn}};
		fl    <= flip;
		col   <= 0;
		state <= CELL;
	end
end

endmodule
