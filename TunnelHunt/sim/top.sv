// Board, colours, sound and controls together, as in the MiSTer core
module top
#(parameter FAST = 0, MAME = 0)     // without colours and sound
(
	input clk, reset, pause, turn_v, turn_h,
	input rom_wr, input [13:0] rom_addr, input [7:0] rom_data,
	input [7:0] in0, dsw_b4, input [4:0] dsw_b3, input [7:0] pot_x, pot_y,
	output [7:0] seen_in0, seen_x, seen_y,
	input controls_on, input [15:0] joy, input test,     // controls_on: buttons go through rtl/controls.sv
	output ce_half, hblank, vblank, hsync, vsync,
	output [7:0] color, output [8:0] h, output [7:0] vpos, output [7:0] out0,
	output [15:0] vol0, vol1, output pokey_ce,
	output ce_pix, o_hb, o_vb, o_hs, o_vs, output [23:0] rgb,
	output signed [15:0] audio
);
wire [3:0] shade; wire [7:0] prom_bg, prom_r;
wire [7:0] c_in0, c_x, c_y;
controls controls (.clk(clk), .reset(reset), .frame(vblank), .paused(pause), .joy(joy), .stick_x(8'd0), .stick_y(8'd0), .test(test), .speed(2'd0), .teach_off(1'b0),
	.in0(c_in0), .pot_x(c_x), .pot_y(c_y), .pause());
tunhunt_board #(MAME) board (.*, .in0(seen_in0), .pot_x(seen_x), .pot_y(seen_y));
assign {seen_in0, seen_x, seen_y} = controls_on ? {c_in0, c_x, c_y} : {in0, pot_x, pot_y};
assign color = board.color_q;
generate if (!FAST) begin : out
video_out video_out
(
	.clk(clk), .ce(ce_half), .turn_h(turn_h), .h_adj(4'd0), .v_adj(4'd0),
	.shade(shade), .prom_bg(prom_bg), .prom_r(prom_r), .hblank(hblank), .vblank(vblank), .h(h),
	.ce_pix(ce_pix), .o_hblank(o_hb), .o_vblank(o_vb), .o_hsync(o_hs), .o_vsync(o_vs), .rgb(rgb)
);
sound sound (.clk(clk), .reset(reset), .pause(pause), .vol0(vol0), .vol1(vol1), .audio(audio));
end endgenerate
endmodule
