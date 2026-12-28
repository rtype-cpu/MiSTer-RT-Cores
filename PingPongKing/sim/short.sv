// For the simulation of the programs alone: the video memory without a picture
module video #(parameter AS_MAME = 0)
(
	input             clk, ce_pix, line_end, act, input [7:0] x, y, input flip, spr_buf,
	input      [11:0] a, input [7:0] din, input [2:0] spr_we, input scr_we, fgs_we, att_we, input [1:0] pal_we, input vid_we, col_we, txt_we,
	output      [7:0] spr_q0, spr_q1, spr_q2, pal_q0, pal_q1, vid_q, col_q, txt_q,
	input             rom_wr, input [17:0] rom_addr, input [7:0] rom_data, output [14:0] rgb
);
assign rgb = 0;
reg [7:0] scroll[0:15]; reg [7:0] fg_scroll = 0; reg [1:0] fg_bank = 0;
dpram #(11) vid_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(vid_we), .a_dout(vid_q), .b_addr(11'd0), .b_dout());
dpram #(11) col_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(col_we), .a_dout(col_q), .b_addr(11'd0), .b_dout());
dpram #(11) txt_ram (.clk(clk), .a_addr(a[10:0]), .a_din(din), .a_we(txt_we), .a_dout(txt_q), .b_addr(11'd0), .b_dout());
dpram #(10) spr_ram0 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(spr_we[0]), .a_dout(spr_q0), .b_addr(10'd0), .b_dout());
dpram #(10) spr_ram1 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(spr_we[1]), .a_dout(spr_q1), .b_addr(10'd0), .b_dout());
dpram #(10) spr_ram2 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(spr_we[2]), .a_dout(spr_q2), .b_addr(10'd0), .b_dout());
dpram #(10) pal_ram0 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(pal_we[0]), .a_dout(pal_q0), .b_addr(10'd0), .b_dout());
dpram #(10) pal_ram1 (.clk(clk), .a_addr(a[9:0]), .a_din(din), .a_we(pal_we[1]), .a_dout(pal_q1), .b_addr(10'd0), .b_dout());
endmodule
