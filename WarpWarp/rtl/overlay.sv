//============================================================================
//  Colour film overlays of the black and white games (Gee Bee, Navarone)
//
//  Positions and colours follow the CC0 artwork layouts geebee.lay and
//  navarone.lay (Navarone by hap). px/py are in the upright picture, 224 x 272.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module overlay
(
	input             enable,
	input             navarone,   // 0: Gee Bee, 1: Navarone
	input       [7:0] px,         // 0-223, left to right
	input       [8:0] py,         // 0-271, top to bottom
	output reg [23:0] film
);

localparam [23:0] WHITE  = 24'hFFFFFF;
localparam [23:0] PURPLE = 24'hA000E0;
localparam [23:0] PINK   = 24'hE000A0;
localparam [23:0] AMBER  = 24'hFFD000;
localparam [23:0] BLUE   = 24'h0055FF;

wire side_outer = (px < 8'd8)  || (px >= 8'd215);
wire side_inner = (px < 8'd32) || (px >= 8'd191);

always @(*) begin
	film = WHITE;
	if (!enable) film = WHITE;
	else if (navarone) begin
		film = 24'h33E6FF;
		if ((px >= 22) && (px < 202) && (py >= 33) && (py < 238)) film = 24'h33FF33;
		if ((((px >= 22) && (px < 25)) || ((px >= 199) && (px < 202))) && (py >= 23) && (py < 247)) film = 24'h33FF33;
		if ((px >= 97) && (px < 127) && (py >= 97) && (py < 127)) film = 24'hFFE633;
	end
	else begin
		if ((py >= 7) && (py < 40)) begin
			if ((px >= 23) && (px < 200) && (py < 32)) film = PINK;
			else if (side_inner) film = PURPLE;
			else film = AMBER;
		end
		else if ((py >= 40) && (py < 223)) begin
			if (side_outer) film = PURPLE;
			else if (side_inner) film = BLUE;
			else if ((px >= 103) && (px < 120) && (py >= 95) && (py < 104)) film = BLUE;
			else if ((py >= 168) && (py < 184) && (((px >= 80) && (px < 96)) || ((px >= 128) && (px < 144)))) film = BLUE;
		end
		else if ((py >= 223) && (py < 232)) film = PINK;
		else if ((py >= 232) && (py < 256)) film = PURPLE;
	end
end

endmodule
