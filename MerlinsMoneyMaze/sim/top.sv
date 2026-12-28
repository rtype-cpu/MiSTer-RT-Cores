// Board and controls together, as in the MiSTer core
module top #(parameter AS_MAME = 0, DOT = 2)
(
	input clk, reset, pause, rom_wr, use_joy, turn, input [3:0] h_adj, v_adj,
	input [7:0] in0, in1, in2, in3, in4, input [15:0] joy,
	input [15:0] rom_addr, input [7:0] rom_data,
	input [10:0] nv_addr, input [7:0] nv_din, input nv_we, output [7:0] nv_q, output nv_changed,
	output ce_pix, hblank, vblank, hsync, vsync, output [7:0] prom_q, output signed [15:0] audio, output [7:0] coin_open, pay,
	output [15:0] s_a, output [7:0] s_dout, output s_wr, s_frame
);
wire [3:0] coin, stick; wire start, service, tick;
controls controls (.clk(clk), .reset(reset), .tick(tick), .joy_0(joy), .joy_1(16'd0), .coin_open(coin_open[3:0]), .coin(coin), .stick(stick), .start(start), .service(service), .pause());
merlin_board #(.DOT(DOT), .AS_MAME(AS_MAME)) board (.*, .picture_end(s_frame), .running(),
	.in0(use_joy ? {in0[7:6], ~service & in0[5], in0[4:0]} : in0),
	.in1(use_joy ? ~{stick[1], stick[0], stick[3], start, stick[2], 3'b000} : in1),
	.in4(use_joy ? {~coin, in4[3:0]} : in4));
assign s_a = board.a, s_dout = board.dout, s_wr = board.wr;
endmodule
