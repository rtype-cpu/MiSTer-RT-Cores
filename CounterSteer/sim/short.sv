// For the simulation of the programs alone: the video memory without a picture
module video
(
	input clk, ce_pix, input [7:0] x, input [8:0] y, input hblank, line_end, flip, input [9:0] scroll_x, scroll_y, input [2:0] bg_color, turn, input [7:0] slope,
	input [9:0] ma, input [7:0] md, input spr_we, fg_we, attr_we, output [7:0] spr_q, fg_q, attr_q,
	input [11:0] map_a, input [7:0] sd, input map_we, output [7:0] map_q,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data, output [8:0] rgb
);
assign rgb = 0;
reg [1:0] m0;
always @(posedge clk) m0 <= ma[1:0];
wire [7:0] spr_qq[0:3];
assign spr_q = spr_qq[m0];
genvar g;
generate for (g = 0; g < 4; g = g + 1) begin : spr_rams
	dpram #(7) spr_ram (.clk(clk), .a_addr(ma[8:2]), .a_din(md), .a_we(spr_we && ma[1:0] == g), .a_dout(spr_qq[g]), .b_addr(7'd0), .b_dout());
end endgenerate
dpram #(10) fg_ram   (.clk(clk), .a_addr(ma), .a_din(md), .a_we(fg_we),   .a_dout(fg_q),   .b_addr(10'd0), .b_dout());
dpram #(10) attr_ram (.clk(clk), .a_addr(ma), .a_din(md), .a_we(attr_we), .a_dout(attr_q), .b_addr(10'd0), .b_dout());
ram2 #(12) map_ram (.clk(clk), .a_addr(map_a), .a_din(sd), .a_we(map_we), .a_dout(map_q), .b_addr(12'd0), .b_din(8'd0), .b_we(1'b0), .b_dout());
endmodule
