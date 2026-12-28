module snd_top(input clk, rst, input [15:0] ctl, input ld_we, input [17:0] ld_a, input [7:0] ld_d, output signed [15:0] audio, output signed [15:0] yl, yr, cvsd, output [7:0] dac, output ym_w, w_pia, output [15:0] wa, output [7:0] wd, input [31:0] dummy);
reg [7:0] m[0:262143]; wire req; wire [17:0] a; reg [7:0] q; reg [12:0] r;
always @(posedge clk) begin if (ld_we) m[ld_a] <= ld_d; r <= {r[11:0], req}; if (r[11]) q <= m[a]; end
sound_board b(.clk(clk), .rst(rst | ~ctl[10]), .run(1'b1), .data(ctl[7:0]), .strobe(ctl[8]), .cb2(ctl[9]), .rom_req(req), .rom_a(a), .rom_d(q), .audio(audio));
assign yl = b.yl; assign yr = b.yr; assign cvsd = b.cvsd; assign dac = b.pa; assign ym_w = b.wr & b.ym_cs; assign w_pia = b.wr & (b.a[15:13] != 0 | dummy[0]); assign wa = b.a; assign wd = b.dout;
endmodule
