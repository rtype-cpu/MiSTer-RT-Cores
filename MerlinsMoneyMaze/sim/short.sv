// For the simulation of the program alone: no picture
module video #(parameter AS_MAME = 0)
(
	input clk, ce_pix, input [8:0] h, v, input line_start, turn, output [10:0] vram_a, input [7:0] vram_q, output [6:0] oram_a, input [7:0] oram_q,
	input rom_wr, input [15:0] rom_addr, input [7:0] rom_data, output [7:0] prom_q
);
assign vram_a = 0, oram_a = 0, prom_q = 0;
endmodule
