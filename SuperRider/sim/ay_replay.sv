// The two sound chips of the board alone with their output, as in rtl/board.sv. OLD = 1: as before the
// repair, period 0 mutes and there is no average before the 48 kHz.
module ay_replay #(parameter OLD = 0)(input clk, cen, rst_n, input [1:0] bdir, bc1, input [7:0] din, output [15:0] audio);
wire [9:0] s1, s2;
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(OLD)) ay1(.rst_n(rst_n), .clk(clk), .clk_en(cen), .bdir(bdir[0]), .bc1(bc1[0]), .din(din), .sel(1'b1),
	.dout(), .sound(s1), .A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe());
jt49_bus #(.COMP(3'd5), .MUTE_NULL_PERIOD(OLD)) ay2(.rst_n(rst_n), .clk(clk), .clk_en(cen), .bdir(bdir[1]), .bc1(bc1[1]), .din(din), .sel(1'b1),
	.dout(), .sound(s2), .A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe());
wire [15:0] now;
sound_mix mix(.clk(clk), .cen(cen), .mute(1'b0), .a(s1), .b(s2), .audio(now));
wire signed [16:0] raw = $signed({2'b00, {1'b0, s1} + {1'b0, s2}, 4'd0});
reg  signed [31:0] level = 0;
wire signed [16:0] ac = raw - $signed(level[31:15]);
always @(posedge clk) if (cen) level <= level + ac;
assign audio = OLD ? ac[15:0] : now;
endmodule
