// One trackball: collects movement and hands it out as single encoder steps,
// the way the board's 4-bit counters see them (at most one step per line).
module trackball
(
	input               clk,
	input               reset,
	input               tick,       // once per line
	input               active,     // this ball is the one the board is listening to
	input               add,        // new movement, one clk
	input signed  [9:0] dx,         // right positive
	input signed  [9:0] dy,         // down positive
	output reg          sx, sy,     // step pulses, one clk
	output reg          nx, ny      // direction: x negative, y positive
);

reg signed [10:0] px, py;
function signed [10:0] sat(input signed [11:0] v);
	sat = (v > 12'sd500) ? 11'sd500 : (v < -12'sd500) ? -11'sd500 : v[10:0];
endfunction

wire signed [11:0] ax = px + (add ? dx : 10'sd0);
wire signed [11:0] ay = py + (add ? dy : 10'sd0);

always @(posedge clk) begin
	sx <= 0; sy <= 0;
	if (reset) begin px <= 0; py <= 0; nx <= 0; ny <= 0; end
	else if (!active) begin px <= 0; py <= 0; end   // a ball the board is not reading loses its steps
	else begin
		px <= sat(ax);
		py <= sat(ay);
		if (tick && active) begin
			if (ax != 0) begin sx <= 1; nx <= ax[11];  px <= sat(ax[11] ? ax + 12'sd1 : ax - 12'sd1); end
			if (ay != 0) begin sy <= 1; ny <= ~ay[11]; py <= sat(ay[11] ? ay + 12'sd1 : ay - 12'sd1); end
		end
	end
end
endmodule
