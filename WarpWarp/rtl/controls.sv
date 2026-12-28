//============================================================================
//  Turns MiSTer controls into what each game's input ports expect
//
//  The games are played in turns, so every connected control works for the
//  player whose turn it is. flip_latch tells when a cocktail game reads the
//  second player's side.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             frame,        // one pulse per picture

	input       [2:0] game,         // as in warpwarp_board
	input             tokki,        // Kaitei Takara Sagashi by K'K-Tokki
	input             flip_latch,
	input             coin_open,    // from the board, for the coin lockout

	input      [10:0] joy,          // coin 2, pause, service, coin, start 2, start 1, button, up, down, left, right
	input       [7:0] stick_0,      // signed, right is positive
	input       [7:0] stick_1,
	input       [7:0] paddle_0,     // 0-255, right is high
	input       [7:0] paddle_1,
	input       [8:0] spinner_0,    // signed movement, [8] toggles
	input       [8:0] spinner_1,
	input      [24:0] mouse,

	input       [1:0] speed,
	input             reverse,
	input             test_mode,    // service switch of the games that have one
	input             upright,      // cabinet switch of the colour boards
	input       [7:0] dip,

	output reg  [7:0] sw0,
	output reg  [7:0] sw1,
	output reg  [7:0] dsw,
	output reg  [7:0] vol
);

localparam [2:0] GAME_GEEBEE = 3'd0, GAME_KAITEI = 3'd2, GAME_BOMBBEE = 3'd4, GAME_WARPWARP = 3'd5;

wire right   = joy[0];
wire left    = joy[1];
wire down    = joy[2];
wire up      = joy[3];
wire paddle_game = (game == GAME_GEEBEE) || (game == GAME_BOMBBEE);
wire button  = joy[4] | (paddle_game & mouse[0]);
wire start1  = joy[5];
wire start2  = joy[6];

// While the lockout coil is off the coin door returns every coin. A coin that is
// already in is counted.
reg  coin_ok, coin2_ok;
always @(posedge clk) begin
	if (!joy[7])  coin_ok  <= coin_open;
	if (!joy[10]) coin2_ok <= coin_open;
end
wire coin    = joy[7]  & coin_ok;
wire coin2   = joy[10] & coin2_ok;     // the paddle games have a second coin slot

wire service = joy[8];

wire button_p1 = button & ~flip_latch;
wire button_p2 = button &  flip_latch;

// ---------------------------------------------------------------- one direction
// Warp & Warp's stick makes one voltage for each direction. When two are
// pressed the newest wins.
reg [3:0] dir, dir_old;
wire [3:0] now = {up, down, left, right};
wire [3:0] fresh = now & ~dir_old;
always @(posedge clk) begin
	dir_old <= now;
	if      (fresh[0]) dir <= 4'b0001;
	else if (fresh[1]) dir <= 4'b0010;
	else if (fresh[2]) dir <= 4'b0100;
	else if (fresh[3]) dir <= 4'b1000;
	else if ((dir & now) == 0) dir <= now[0] ? 4'b0001 : now[1] ? 4'b0010 : now[2] ? 4'b0100 : now[3] ? 4'b1000 : 4'b0000;
end

// ---------------------------------------------------------------- paddle
// Position from left to right in 1/16 steps of the control voltage.
// Sticks and paddles give the position directly, as soon as they are moved.
// Digital directions, spinners and mice move it.

wire  [7:0] top   = (game == GAME_GEEBEE) ? 8'hA0 : 8'hAC;
wire  [7:0] range = (game == GAME_GEEBEE) ? 8'd144 : 8'd152;
wire signed [13:0] limit = {2'b00, range, 4'd0};

reg [7:0] step;
reg [5:0] gain;
always @(*) case (speed)
	2'd0: begin step = 8'd72;  gain = 6'd16; end   // normal
	2'd1: begin step = 8'd104; gain = 6'd24; end   // fast
	2'd2: begin step = 8'd144; gain = 6'd32; end   // faster
	2'd3: begin step = 8'd44;  gain = 6'd8;  end   // slow
endcase

reg  signed [13:0] pos = 14'sd1152;
reg  signed  [8:0] move;
reg                move_en;
reg          [2:0] tog;
reg                started = 0;

wire [7:0] abs_in[4];
assign abs_in[0] = {~stick_0[7], stick_0[6:0]};
assign abs_in[1] = {~stick_1[7], stick_1[6:0]};
assign abs_in[2] = paddle_0;
assign abs_in[3] = paddle_1;

reg  [7:0] abs_ref[4];
reg        follow = 0;
reg  [1:0] src;
reg  [1:0] scan;
wire [7:0] scan_in  = abs_in[scan];
wire [7:0] scan_ref = abs_ref[scan];
wire [7:0] scan_d   = (scan_in > scan_ref) ? scan_in - scan_ref : scan_ref - scan_in;

wire [7:0] abs_now = reverse ? ~abs_in[src] : abs_in[src];
reg [15:0] abs_pos;
always @(posedge clk) abs_pos <= abs_now * range;               // 1/256 steps

wire signed [14:0] scaled = $signed(reverse ? -move : move) * $signed({1'b0, gain});
wire signed [15:0] next   = pos + scaled;

always @(posedge clk) begin
	started <= 1;
	tog     <= {mouse[24], spinner_1[8], spinner_0[8]};
	move_en <= 1;
	if      (tog[0] != spinner_0[8]) move <= {spinner_0[7], spinner_0[7:0]};
	else if (tog[1] != spinner_1[8]) move <= {spinner_1[7], spinner_1[7:0]};
	else if (tog[2] != mouse[24])    move <= {mouse[4], mouse[15:8]};
	else move_en <= 0;
	if (!started) move_en <= 0;

	// look for a stick or paddle that has been moved
	scan <= scan + 1'd1;
	if (!started) begin
		abs_ref[0] <= 8'h80;
		abs_ref[1] <= 8'h80;
		abs_ref[2] <= 8'h00;
		abs_ref[3] <= 8'h00;
	end
	else if (scan_d > 8'd8) begin
		abs_ref[scan] <= scan_in;
		src    <= scan;
		follow <= 1;
	end

	if (move_en) begin
		follow <= 0;
		pos <= (next < 0) ? 14'sd0 : (next > limit) ? limit : next[13:0];
	end
	else if (frame && (left ^ right)) begin
		follow <= 0;
		if (right ^ reverse) pos <= (pos + $signed({6'd0, step}) > limit) ? limit  : pos + $signed({6'd0, step});
		else                 pos <= (pos < $signed({6'd0, step}))         ? 14'sd0 : pos - $signed({6'd0, step});
	end
	else if (follow && frame) pos <= {2'b00, abs_pos[15:4]};
end

wire [7:0] paddle_vol = top - pos[11:4];

// ---------------------------------------------------------------- ports

always @(posedge clk) begin
	sw1 <= 8'hFF;
	dsw <= {2'b11, dip[5:0]};
	case (game)
		GAME_GEEBEE: begin
			sw0 <= ~{2'b00, test_mode, button, start2, start1, coin2, coin};
			vol <= paddle_vol;
		end
		GAME_BOMBBEE: begin
			sw0 <= {~service, upright, ~{test_mode, button, start2, start1, coin2, coin}};
			dsw <= dip;
			vol <= paddle_vol;
		end
		GAME_WARPWARP: begin
			sw0 <= {~service, upright, ~{test_mode, button_p1, start2, start1, button_p2, coin}};
			dsw <= dip;
			vol <= dir[2] ? 8'h0F : dir[3] ? 8'h3F : dir[1] ? 8'h6F : dir[0] ? 8'h9F : 8'hFF;
		end
		default: begin                       // Navarone, Kaitein, SOS: two-way stick as two voltages
			sw0 <= ~{2'b00, service, button_p1, start2, start1, button_p2, coin};
			vol <= left ? 8'h9F : right ? 8'h0F : 8'h60;
		end
	endcase
	if (game == GAME_KAITEI && tokki) begin
		// the fixed bits are checked by the game
		sw0 <= {4'b1010, ~start2, ~start1, 1'b0, ~coin};
		sw1 <= {2'b10, ~{button_p2, left & flip_latch, right & flip_latch, button_p1, left & ~flip_latch, right & ~flip_latch}};
		dsw <= {2'b10, dip[5:0]};
		vol <= 8'h80;
	end
end

endmodule
