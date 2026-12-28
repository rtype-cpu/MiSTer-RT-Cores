// For the simulation of the program alone: the video memory without a picture
module video
(
	input clk, ce_pix, input [7:0] x, input [8:0] y, input hblank, line_end, flip, input [8:0] scroll, input [2:0] bg_color,
	input [9:0] a, input [7:0] din, input spr_we, fg_we, bg_we, output [7:0] spr_q, fg_q, bg_q,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data, output [11:0] rgb
);
assign rgb = 0;
reg [1:0] a0;
always @(posedge clk) a0 <= a[1:0];
wire [7:0] spr_qq[0:3], bg_q0, bg_q1;
assign spr_q = spr_qq[a0], bg_q = a0[0] ? bg_q1 : bg_q0;
dpram #(6) spr_ram0 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd0), .a_dout(spr_qq[0]), .b_addr(6'd0), .b_dout());
dpram #(6) spr_ram1 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd1), .a_dout(spr_qq[1]), .b_addr(6'd0), .b_dout());
dpram #(6) spr_ram2 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd2), .a_dout(spr_qq[2]), .b_addr(6'd0), .b_dout());
dpram #(6) spr_ram3 (.clk(clk), .a_addr(a[7:2]), .a_din(din), .a_we(spr_we && a[1:0] == 2'd3), .a_dout(spr_qq[3]), .b_addr(6'd0), .b_dout());
dpram #(9)  bg_ram0 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(bg_we & ~a[0]), .a_dout(bg_q0), .b_addr(9'd0), .b_dout());
dpram #(9)  bg_ram1 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(bg_we &  a[0]), .a_dout(bg_q1), .b_addr(9'd0), .b_dout());
dpram #(10) fg_ram  (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(fg_we),         .a_dout(fg_q),  .b_addr(10'd0), .b_dout());
endmodule
`ifdef NOSOUND
// The program does not hear the sound: without it the runs are much faster
module sound
(
	input clk, reset, cpu_reset, cen_e, cen_q, cen_a, cen_d, ce_ym, ce_opl, pause, latch_wr, input [7:0] latch_d,
	input rom_wr, input [14:0] rom_addr, input [7:0] rom_data, output signed [15:0] audio
);
assign audio = 0;
wire [15:0] a = 0; wire [7:0] dout = 0; wire rnw = 1;
endmodule
`endif
