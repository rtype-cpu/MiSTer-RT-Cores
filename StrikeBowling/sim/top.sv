// The board as in the MiSTer core, with another clock generator that needs
// only 6 clocks for one of the processor. mame_rate=1 makes 60 pictures of
// 262 lines per second from the same processor clock, as MAME does, instead of
// the 59.54 of the board.
module top
(
	input clk, reset, pause, mame_rate, osd_flip, wide, rom_wr,
	input [7:0] in0, in1, dsw0, dsw1, ball_x, ball_y, input [3:0] h_adj, v_adj,
	input [14:0] rom_addr, input [7:0] rom_data,
	output hblank, vblank, hsync, vsync, output [7:0] system, sounds, output [23:0] rgb, output [9:0] audio,
	output reg ce_pix
);
reg cpu_f1, cpu_f2, ce_ay;
wire hold_point;
reg [2:0] cpu = 0;
reg [5:0] ay = 0;
reg [9:0] acc = 0;
wire [9:0] next = acc + (mame_rate ? 10'd131 : 10'd130);
always @(posedge clk) begin
	ce_pix <= (next >= 312);
	acc    <= (next >= 312) ? next - 10'd312 : next;
	cpu_f1 <= 0; cpu_f2 <= 0; ce_ay <= 0;
	if (!pause) begin
		cpu    <= (cpu == 5) ? 3'd0 : cpu + 1'd1;
		cpu_f1 <= (cpu == 0);
		cpu_f2 <= (cpu == 3);
		ay     <= (ay >= 43) ? ay - 6'd43 : ay + 6'd5;
		ce_ay  <= (ay >= 43);
	end
end
strikebowling_board board (.*);
endmodule
