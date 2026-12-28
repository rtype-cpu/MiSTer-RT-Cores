// The sound board alone, fed with the port and window writes of MAME's main program at MAME's times
module snd_top (input clk, reset, input io_wr, win_wr, input [15:0] a, input [7:0] d, output signed [15:0] audio, output sn_w, output [15:0] sn_a, output [7:0] sn_d, output run_sn);
wire [7:0] pa48, pb48, pb49;
z80pio pio0 (.clk(clk), .reset(reset), .wr(io_wr & a[7:2] == 6'b001000), .addr(a[1:0]), .din(d), .dout(), .pa_i(8'hFF), .pb_i(8'hFF), .pa_o(pa48), .pb_o(pb48), .pa_wr(), .pb_wr());
z80pio pio1 (.clk(clk), .reset(reset), .wr(io_wr & a[7:2] == 6'b010000), .addr(a[1:0]), .din(d), .dout(), .pa_i(8'hFF), .pb_i({3'b111, run_sn, 4'hF}), .pa_o(), .pb_o(pb49), .pa_wr(), .pb_wr());
wire sel_win = (pa48[6:5] == 2'd2) & (a[15:14] == 2'b11);
sound sound (.clk(clk), .reset(reset), .pause(1'b0), .cpu_reset(pb49[6]), .run(pb49[5]), .running(run_sn), .win_addr({pb49[3:2], a[13:0]}), .win_din(d),
	.win_we(win_wr & sel_win & (pb49[6:5] == 0)), .win_q(), .cmd_wr(io_wr & a[7:0] == 8'hFF), .cmd(d), .audio(audio));
assign sn_w = sound.io_wr_stb; assign sn_a = sound.a; assign sn_d = sound.dout;
endmodule
