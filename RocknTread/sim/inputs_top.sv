// rtl/controls.sv and rtl/board.sv wired as in RocknTread.sv, for tb_inputs.
module inputs_top (
	input  logic        clk, reset, first,
	input  logic [31:0] joystick_0, joystick_1,
	input  logic [10:0] ps2_key,
	input  logic [15:0] dsw,
	output logic        prg_req, output logic [16:0] prg_ra, input logic prg_ok, input logic [63:0] prg_rd,
	output logic        pause, t_rd, output logic [23:0] t_a, output logic [15:0] t_q
);
	logic [15:0] in_players, in_system;
	controls controls (.clk, .reset, .joy(joystick_0 | joystick_1), .ps2_key, .players(in_players), .system(in_system), .pause);
	board u_b (.clk, .reset, .pause, .first, .prot(3'd4), .in_players, .in_system, .dsw, .flip_osd(1'b0), .layer_off(4'd0), .hpos(5'sd0),
		.prg_req, .prg_ra, .prg_ok, .prg_rd,
		.fg_ok(1'b1), .bg_ok(1'b1), .ro_ok(1'b1), .sp_ok(1'b1), .snd_ok(1'b1), .tile_rd(64'd0), .sp_rd(64'd0), .snd_rd(64'd0),
		.nv_a(13'd0), .nv_we(1'b0), .nv_d(16'd0));
	logic dq; always_ff @(posedge clk) dq <= u_b.done;
	assign t_rd = u_b.done && !dq && u_b.rw; assign t_a = u_b.a; assign t_q = u_b.di;
endmodule
