// The board with its SDRAM, for the simulation
// SPDX-License-Identifier: GPL-3.0-or-later
module sim_top
(
	input         clk, clk_cpu, reset, pause, hold, flip,
	output        paused,                   // the CPUs stand still because of pause
	input         rom_wr, rom_loading,
	input  [20:0] rom_addr,
	input   [7:0] rom_data,
	output        rom_ack,
	input   [7:0] in0, in1, in_sys, dsw1, dsw2, dsw3, dsw4,
	input         coin_button,              // through coin_pulse, as in DiveBomber.sv
	input   [3:0] h_adj, v_adj,
	output        ce_pix, hblank, vblank, hsync, vsync, late,
	output [23:0] rgb,
	output [15:0] audio,
	output [31:0] refreshes, errors
);

wire [12:0] a;
wire  [1:0] ba;
wire        ras_n, cas_n, we_n, dqml, dqmh;
wire [15:0] d_out, d_in, oe;

wire coin;
coin_pulse coin_pulse(.clk(clk), .reset(reset), .button(coin_button), .vblank(vblank), .pause(pause), .coin(coin));

divebomb_board board
(
	.clk(clk), .clk_cpu(clk_cpu), .clk_ready(1'b1), .reset(reset), .pause(pause), .hold(hold), .paused(paused), .flip(flip),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .rom_loading(rom_loading), .rom_ack(rom_ack),
	.in0(in0), .in1(in1), .in_sys(in_sys & ~{7'd0, coin}), .dsw1(dsw1), .dsw2(dsw2), .dsw3(dsw3), .dsw4(dsw4),
	.h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(ce_pix), .rgb4(), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync),
	.audio(audio), .sprites_late(late),
	.sd_a(a), .sd_ba(ba), .sd_ras_n(ras_n), .sd_cas_n(cas_n), .sd_we_n(we_n), .sd_dqml(dqml), .sd_dqmh(dqmh),
	.sd_dout(d_out), .sd_oe(oe), .sd_din(d_in)
);

sdram_model ram(.clk(clk), .a(a), .ba(ba), .ras_n(ras_n), .cas_n(cas_n), .we_n(we_n), .dqml(dqml), .dqmh(dqmh), .oe(&oe),
	.din(d_out), .dout(d_in), .refreshes(refreshes), .errors(errors));

endmodule
