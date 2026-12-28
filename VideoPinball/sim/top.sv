// Board and controls together, as in the MiSTer core
module top
#(parameter [8:0] VB_READ = 9'd240)
(
	input clk, reset, pause, flip, io_wr, test, game,
	input [7:0] dsw, stick_y, input [15:0] joy, input [3:0] h_adj, v_adj,
	input bytes, input [14:0] io_addr, input [7:0] io_data,
	output ce_pix, hblank, vblank, hsync, vsync, video, outline, lamp, lamp_lit, output [31:0] leds, output signed [15:0] audio
);
wire [7:0] in0; wire nudge_n, pull; wire [12:0] pull_min;
wire rom_wr; wire [13:0] rom_addr; wire [7:0] rom_data;
loader loader (.*, .wr(io_wr), .addr(io_addr), .data(io_data));
controls controls (.*, .pause());
videopin_board #(VB_READ, "../rtl/table.hex") board (.*, .coin_counter(), .lockout());
endmodule
