// Board and controls together, as in the core, with its own timing
module top #(parameter M = 1) (input clk, ctl_clk, cpu_clk, snd_clk, output cpu_step, snd_step, input reset, pause, fast, turn, input [15:0] joy1, joy2, input [10:0] ps2_key, input [7:0] dsw, input [1:0] pitch, input [3:0] h_adj, v_adj, input [1:0] shorter,
	input rom_wr, input [15:0] rom_addr, input [7:0] rom_data, output ce_pix, output [2:0] rgb, output hblank, vblank, hsync, vsync, output signed [15:0] audio, output [3:0] mark1, mark2, output playing,
	output reg [2:0] q_rgb, output reg q_hblank, q_vblank, q_hsync, q_vsync, q_ce);
// what the rest of a MiSTer core gets: a register with ce_pix as its enable, so the values just before the edge
always @(posedge clk) begin q_ce <= ce_pix; if (ce_pix) {q_rgb, q_hblank, q_vblank, q_hsync, q_vsync} <= {rgb, hblank, vblank, hsync, vsync}; end
wire [22:0] panel1, panel2; wire coin;
controls #(.MS(15468 * M)) controls (.clk(ctl_clk), .joy1(joy1), .joy2(joy2), .ps2_key(ps2_key), .playing(playing), .turn(turn), .panel1(panel1), .panel2(panel2), .coin(coin), .mark1(mark1), .mark2(mark2), .pause());
ron2_board #(.MUL(M)) board (.clk(clk), .cpu_clk(cpu_clk), .cpu_step(cpu_step), .snd_clk(snd_clk), .snd_step(snd_step), .reset(reset), .pause(pause), .as_mame(1'b0), .mame_late(6'd1), .fast(fast), .give(1'b0), .give_d(8'd0),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .panel1(panel1), .panel2(panel2), .coin(coin), .dsw(dsw), .turn(turn), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .mark1(mark1), .mark2(mark2), .pitch(pitch),
	.playing(playing), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio));
endmodule
