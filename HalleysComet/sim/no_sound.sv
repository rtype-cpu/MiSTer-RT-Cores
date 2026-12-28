// In place of the sound board: the main board does not hear back from it, so it can run by itself (tb_sound)
module sound_board
(
	input clk, reset, run, output [15:0] rom_a, output rom_rd, input [7:0] rom_q, input command_wr, input [7:0] command, output [15:0] audio
);
assign audio = 0;
assign rom_rd = 0;
assign rom_a = 0;
endmodule
