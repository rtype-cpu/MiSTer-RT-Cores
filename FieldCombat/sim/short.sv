// For the simulation of the program alone: video memory without a picture, and silent sound chips (the program reads their registers)
module video
(
	input             clk,
	input             ce_pix,      // one of 8 clocks

	input       [8:0] h,
	input       [7:0] v,
	input             line_end,
	input             flip,        // added: the whole picture by 180 degrees

	// e800
	input             turned,      // player 2 in a cocktail table
	input       [1:0] char_pal,
	input             char_bank,
	input       [1:0] spr_bank,
	input      [12:0] scroll_x,
	input       [7:0] scroll_y,

	// processor
	input      [10:0] a,
	input       [7:0] din,
	input             vram_we,     // d000-d7ff
	input             obj_we,      // d800-d8ff
	output      [7:0] vram_q,
	output      [7:0] obj_q,

	input             rom_wr,
	input      [17:0] rom_addr,
	input       [7:0] rom_data,

	output      [7:0] color
);

assign color = 0;
dpram #(11) vram (.clk(clk), .a_addr(a), .a_din(din), .a_we(vram_we), .a_dout(vram_q), .b_addr(11'd0), .b_dout());
dpram #(8) obj_ram (.clk(clk), .a_addr(a[7:0]), .a_din(din), .a_we(obj_we), .a_dout(obj_q), .b_addr(8'd0), .b_dout());
endmodule

module jt49 #(parameter [2:0] COMP = 0, parameter MUTE_NULL_PERIOD = 1) (input rst_n, clk, clk_en, input [3:0] addr, input cs_n, wr_n, input [7:0] din, input sel,
	output [7:0] dout, output [9:0] sound, output [7:0] A, B, C, output sample,
	input [7:0] IOA_in, output [7:0] IOA_out, output IOA_oe, input [7:0] IOB_in, output [7:0] IOB_out, output IOB_oe);
reg [7:0] regs[0:15];
initial for (int i = 0; i < 16; i++) regs[i] = 0;
always @(posedge clk) if (~(cs_n | wr_n)) regs[addr] <= din;
assign dout = regs[addr]; assign sound = 0;
endmodule
