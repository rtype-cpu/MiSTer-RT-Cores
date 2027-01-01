//============================================================================
//  El Fin Del Tiempo: stars and coloured sky behind the picture
//
//  MAME has neither. Both are derived from photos and a video of the board:
//
//  Stars: the 17 bit shift register of Galaxian, two steps for each dot, in
//  its first state one dot before the start of the second visible line. Two
//  photos fit with less than half a dot of error, and both give this place
//  against the characters. They do not scroll. As on Scramble they
//  blink in four steps, measured at 1.23 s each: a few stars, a few others,
//  every other pair of lines, all. Which few is known from the video only: the
//  star is seen in steps 0 and 1 if two bits of its colour are 0.
//
//  Sky: blue at the start or at the end of the scan line, fading to black.
//  Its shape and strength are estimated from the photos.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The stars blink in steps of 1.23 s, measured in a video of a real board; MAME does not model
// them.
module background
(
	input            clk,
	input            ce_pix,
	input            reset,
	input            pause,

	input      [8:0] h, v,
	input            turn,         // whole picture turned by 180 degrees (added)
	input            stars_on,     // B403
	input            sky_on,       // B406
	input            sky_left,     // B405: 1 start of the line (top of the monitor), 0 end of it

	output reg [5:0] star,         // RRGGBB
	output reg [7:0] sky
);

// ---------------------------------------------------------------- stars

localparam [16:0] FIRST = 17'h18000;  // state 2: first dot of line 17
localparam [16:0] LAST  = 17'h1EF98;  // state 114177: last dot of line 239

function [16:0] fwd(input [16:0] s); fwd = {s[12] ^ ~s[0], s[16:1]}; endfunction
function [16:0] bwd(input [16:0] s); bwd = {s[15:0], ~(s[16] ^ s[11])}; endfunction

reg  [16:0] s = 0;
wire [16:0] s1 = turn ? bwd(s)  : fwd(s);
wire [16:0] s2 = turn ? bwd(s1) : fwd(s1);
wire        visible = !h[8] && v >= 9'd16 && v < 9'd240;

wire        hit0 = s [16:9]  == 8'hFF && !s [0];
wire        hit1 = s1[16:9]  == 8'hFF && !s1[0];
wire  [5:0] col0 = ~s [8:3], col1 = ~s1[8:3];

// blinking: 1.23 s for each step
reg [22:0] slow = 0;
reg  [1:0] blink = 0;
always @(posedge clk) if (ce_pix && !pause) begin
	if (slow == 23'd7557119) begin slow <= 0; blink <= blink + 1'd1; end
	else slow <= slow + 1'd1;
	if (reset) begin slow <= 0; blink <= 0; end
end

wire [7:0] y = v[7:0] ^ {8{turn}};
wire [7:0] x = h[7:0] ^ {8{turn}};
wire [7:0] sy = y - 1'd1, sx = x + 1'd1;       // place in the star field
wire       gate = (sy[0] == sx[3]) && (blink != 2 || sy[1]) && y != 8'd16;

function shown(input [5:0] c); shown = blink == 0 ? c[4:3] == 0 : blink == 1 ? c[2:1] == 0 : 1'b1; endfunction

always @(posedge clk) if (ce_pix) begin
	if (v == 9'd15 || (v == 9'd16 && !turn)) s <= turn ? LAST : FIRST;
	else if (visible) s <= s2;
	star <= (!visible || !gate || !stars_on) ? 6'd0 :
	        (hit1 && shown(col1)) ? col1 :
	        (hit0 && shown(col0)) ? col0 : 6'd0;
end

// ---------------------------------------------------------------- sky

// a capacitor charges and discharges with 18 dots, in steps of 1/256
localparam [15:0] FULL = 16'd80 << 8;
reg  [7:0] ramp[0:511];                    // {left, dot}
integer i, a, b;
initial begin
	a = FULL; b = 0;
	for (i = 0; i < 256; i = i + 1) begin
		if (i >= 72)  a = a - a / 18;
		if (i >= 152) b = b + (FULL - b) / 18;
		ramp[256 + i] = a >> 8;
		ramp[i]       = (i >= 248) ? 0 : b >> 8;
	end
end

reg [7:0] ramp_q;
always @(posedge clk) begin
	ramp_q <= ramp[{sky_left, x}];
	if (ce_pix) sky <= (visible && sky_on) ? ramp_q : 8'd0;
end

endmodule
