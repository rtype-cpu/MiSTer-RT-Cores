// For the simulation of the program alone: the video memory without a picture
module video
(
	input             clk, ce_pix, input [7:0] x, y, input flip, input [9:0] scroll_x, input [8:0] scroll_y,
	input      [11:0] a, input [7:0] din, input pal_we, bg_we, fg_we, output [7:0] pal_q, bg_q, fg_q,
	input             rom_wr, input [17:0] rom_addr, input [7:0] rom_data, output [14:0] rgb
);
assign rgb = 0;
wire [7:0] bg_q0, bg_q1, fg_q0, fg_q1, pal_q0, pal_q1;
reg        a0;
always @(posedge clk) a0 <= a[0];
assign bg_q = a0 ? bg_q1 : bg_q0, fg_q = a0 ? fg_q1 : fg_q0, pal_q = a0 ? pal_q1 : pal_q0;
dpram #(10) bg_ram0 (.clk(clk), .a_addr(a[10:1]), .a_din(din), .a_we(bg_we & ~a[0]), .a_dout(bg_q0), .b_addr(10'd0), .b_dout());
dpram #(10) bg_ram1 (.clk(clk), .a_addr(a[10:1]), .a_din(din), .a_we(bg_we &  a[0]), .a_dout(bg_q1), .b_addr(10'd0), .b_dout());
dpram #(11) fg_ram0 (.clk(clk), .a_addr(a[11:1]), .a_din(din), .a_we(fg_we & ~a[0]), .a_dout(fg_q0), .b_addr(11'd0), .b_dout());
dpram #(11) fg_ram1 (.clk(clk), .a_addr(a[11:1]), .a_din(din), .a_we(fg_we &  a[0]), .a_dout(fg_q1), .b_addr(11'd0), .b_dout());
dpram #(9) pal_ram0 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(pal_we & ~a[0]), .a_dout(pal_q0), .b_addr(9'd0), .b_dout());
dpram #(9) pal_ram1 (.clk(clk), .a_addr(a[9:1]), .a_din(din), .a_we(pal_we &  a[0]), .a_dout(pal_q1), .b_addr(9'd0), .b_dout());
endmodule
