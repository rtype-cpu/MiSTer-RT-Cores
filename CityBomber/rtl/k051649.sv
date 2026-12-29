//============================================================================
//  Konami 051649 (SCC) sound: five channels that play waves of 32 signed bytes.
//  Channels 4 and 5 share one wave.
//
//  A channel with a period below 9 stands still. A write to its period makes
//  the channel take its byte, volume and key again at the next clock.
//  The test register at E0 is left out, the program never writes it.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module k051649
(
	input             clk,
	input             reset,
	input             cen,         // 3.58 MHz

	input             wr,          // one clock
	input       [7:0] addr,
	input       [7:0] din,
	output      [7:0] dout,        // waves

	output reg signed [10:0] audio
);

wire       wr_wave = wr & ~addr[7];
wire       wr_reg  = wr & (addr[7:5] == 3'b100);
wire [3:0] r = addr[3:0];
reg  [4:0] key = 0;
always @(posedge clk) begin
	if (wr_reg & (r == 4'hF)) key <= din[4:0];
	if (reset) key <= 0;
end
ram1 #(7) copy (.clk(clk), .we(wr_wave), .waddr(addr[6:0]), .din(din), .addr(addr[6:0]), .dout(dout));

wire signed [7:0] s[0:4];
genvar g;
generate for (g = 0; g < 5; g = g + 1) begin : ch
	localparam [1:0] W = (g == 4) ? 2'd3 : 2'(g);
	reg  [11:0] period = 0, cnt = 0;
	reg   [3:0] vol = 4'hF;
	reg   [4:0] pos = 0;
	reg         again = 0;                       // take the byte again
	reg   [1:0] get = 0;
	wire signed [7:0] b;
	reg signed [7:0] o = 0;
	assign s[g] = o;
	wire signed [12:0] m = b * $signed({1'b0, vol});
	ram1 #(5) wave (.clk(clk), .we(wr_wave & (addr[6:5] == W)), .waddr(addr[4:0]), .din(din), .addr(pos), .dout(b));
	always @(posedge clk) begin
		get <= {get[0], 1'b0};
		if (get[1]) o <= key[g] ? m[11:4] : 8'sd0;
		if (cen & (period > 12'd8)) begin
			if (again) begin again <= 0; cnt <= 0; get[0] <= 1; end
			else if (cnt >= period) begin cnt <= 0; pos <= pos + 1'd1; get[0] <= 1; end
			else cnt <= cnt + 1'd1;
		end
		if (wr_reg & (r == 4'(2 * g)))     begin period[7:0]  <= din;      again <= 1; end
		if (wr_reg & (r == 4'(2 * g + 1))) begin period[11:8] <= din[3:0]; again <= 1; end
		if (wr_reg & (r == 4'(10 + g))) vol <= din[3:0];
		if (reset) begin period <= 0; vol <= 4'hF; pos <= 0; cnt <= 0; again <= 0; o <= 0; end
	end
end endgenerate

always @(posedge clk) audio <= 11'(s[0]) + 11'(s[1]) + 11'(s[2]) + 11'(s[3]) + 11'(s[4]);

endmodule
