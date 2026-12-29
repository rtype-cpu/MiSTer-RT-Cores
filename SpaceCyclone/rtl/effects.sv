//============================================================================
//  The two SN76477 of Space Cyclone: large objects, and the player's ship
//
//  THIS IS A GUESS. The program switches the two chips through port 0E, and
//  what is on the screen then tells what each code is for. The resistors and
//  capacitors that make the sound are not known, and MAME is silent here.
//  The menu can turn this off.
//
//  low  half of port 0E: 5 the saucer flies, D another large object, 7 the saucer is hit
//  high half of port 0E: F a shot flies, D the ship explodes
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module effects
(
	input                    clk,
	input                    reset,
	input                    tick,      // 48 kHz
	input              [7:0] port,
	output reg signed [15:0] sound
);

wire saucer = (port[3:0] != 0) & ~port[1];
wire hit    = (port[3:0] != 0) &  port[1];
wire shot   = (port[7:4] != 0) &  port[5];
wire crash  = (port[7:4] != 0) & ~port[5];

reg [16:0] noise;
reg  [3:0] cnt;
reg        low_noise, down, hit_l, shot_l, crash_l;
reg [11:0] slow;                        // pitch of the saucer, goes up and down
reg [15:0] saucer_ph, shot_ph;
reg [18:0] shot_f;                      // pitch of the shot, falls
reg [23:0] hit_lv, shot_lv, crash_lv;   // loudness, fades out

wire [2:0] rate = port[3] ? 3'd7 : 3'd3;

function signed [15:0] wave(input s, input [23:0] lv);
	wave = s ? $signed({4'd0, lv[23:12]}) : -$signed({4'd0, lv[23:12]});
endfunction

always @(posedge clk) if (tick) begin
	noise <= {noise[15:0], ~(noise[16] ^ noise[13])};
	cnt   <= cnt + 1'd1;
	if (cnt == 0) low_noise <= noise[0];
	{hit_l, shot_l, crash_l} <= {hit, shot, crash};

	if (down) begin slow <= slow - rate; if (slow < 12'd600)  down <= 0; end
	else      begin slow <= slow + rate; if (slow > 12'd1500) down <= 1; end
	saucer_ph <= saucer_ph + slow;

	shot_ph <= shot_ph + shot_f[18:6];
	if (shot & ~shot_l) begin shot_f <= {13'd3400, 6'd0}; shot_lv <= 24'd8000000; end
	else begin
		shot_f  <= shot_f - shot_f[18:13];
		shot_lv <= shot_lv - (shot ? shot_lv[23:13] : shot_lv[23:8]);
	end

	if (hit & ~hit_l) hit_lv <= 24'd9000000;
	else              hit_lv <= hit_lv - (hit ? hit_lv[23:14] : hit_lv[23:8]);

	if (crash & ~crash_l) crash_lv <= 24'd12000000;
	else                  crash_lv <= crash_lv - (crash ? crash_lv[23:14] : crash_lv[23:8]);

	sound <= (saucer ? (saucer_ph[15] ? 16'sd1000 : -16'sd1000) : 16'sd0)
	       + wave(noise[0], hit_lv) + wave(shot_ph[15], shot_lv) + (wave(low_noise, crash_lv) <<< 1);

	if (reset) begin
		sound <= 0; noise <= 0; cnt <= 0; slow <= 12'd600; down <= 0;
		shot_lv <= 0; hit_lv <= 0; crash_lv <= 0; shot_f <= 0;
	end
end

endmodule
