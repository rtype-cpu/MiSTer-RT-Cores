module tb_top
(
	input clk, reset, pause, load, load_wr, input [7:0] load_data, output load_wait,
	input [15:0] sr_t, coin_t, input use_joy, input [14:0] joy1, joy2, input [4:0] dip, input updown, both, input big_text, horizontal, flip, fill, input mains_x, turbo,
	output io_we, output [15:0] io_a, io_d, output iack, halted, done, overflow, output pt,
	output ce_pix, hblank, vblank, hsync, vsync, frame, output [7:0] level,
	output mw, output [15:0] ma, md, ipc, output irq, lks_ie, tick
);
wire [15:0] sr_c, coin_c; controls controls(.clk, .reset, .joy1, .joy2, .dip, .updown, .both, .sr(sr_c), .coin(coin_c));
wire [15:0] sr = use_joy ? sr_c : sr_t, coin = use_joy ? coin_c : coin_t;
wire [11:0] u, v; wire [3:0] amp;
board board(.*, .mains((turbo ? mains_x : frame) & ~pause));
assign ipc = board.ipc; assign irq = board.irq; assign lks_ie = board.lks_ie; assign tick = board.mains; assign mw = board.we; assign ma = board.ma; assign md = board.md;
screen screen(.*, .h_adj(4'd0), .v_adj(4'd0));
endmodule
