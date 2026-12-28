// The sound alone: effects of 3 pictures, a lost ball (60 pictures), the tune for 8 s. Writes snd.txt, 50 kHz
module snd_tb;
reg clk = 0, reset = 1; reg [3:0] gate = 0; reg [7:0] v = 0; reg [10:0] d = 0; wire signed [15:0] audio; integer f, n = 0, l = 0;
wire line = (d == 2047);
sound s(.clk(clk), .reset(reset), .ce_pix(&d[2:0]), .line_in(line), .v(v), .gate(gate), .halt(1'b0), .audio(audio));
always #1 clk = ~clk;
always @(posedge clk) begin
	d <= d + 1'd1; if (line) begin v <= v + 1'd1; l <= l + 1; end
	n <= (n == 639) ? 0 : n + 1; if (n == 0) $fdisplay(f, "%0d", audio);
	if (l == 4) reset <= 0;
	gate[0] <= (l >= 1000 && l < 1768) || (l >= 32000 && l < 47360);
	gate[1] <= (l >= 12000 && l < 12768);
	gate[2] <= (l >= 22000 && l < 22768);
	gate[3] <= (l >= 60000 && l < 185000);
	if (l == 195000) $finish;
end
initial f = $fopen("obj/snd.txt", "w");
endmodule
