#!/bin/bash
# mkcoin.sh: test top = the coin code of the real top file, word for word, in front of the board
{ cat <<'T'
module cointop(input clk_sys, reset, raw, input [1:0] game, input [7:0] sw, input [31:0] joy, input dl_wr, input [13:0] dl_addr, input [7:0] dl_data, output pulse_c, pulse_s, vblank);
T
sed -n '/^\/\/ Coin switches/,/^\/\/ With the cabinet/p' core/Arcade-RotaryFighter.sv | sed '$d'
cat <<'T'
wire [1:0] c = raw ? joy[8:7] : coin;
assign pulse_c = c[0], pulse_s = c[1];
board board(.clk(clk_sys), .reset(reset), .pause(1'b0), .paused(paused), .game(game), .coin(c[0]), .service(c[1] & ~rot), .test(1'b0), .fast_shot(1'b0),
	.start(2'd0), .fire(2'd0), .left(2'd0), .right(2'd0), .dsw(sw), .flip(1'b0), .overlay(1'b0), .red_flash(1'b0), .h_adj(4'd0), .v_adj(4'd0), .short_mode(2'd0),
	.ce_pix(), .hblank(), .vblank(vblank), .hsync(), .vsync(), .rgb(), .audio(), .coin_counter(), .award(),
	.dl_wr(dl_wr), .dl_addr(dl_addr), .dl_data(dl_data));
endmodule
T
} > sim/cointop.sv
export HOME=/tmp CCACHE_DISABLE=1
verilator --cc --exe --build -j 2 -O3 --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH --top-module cointop --Mdir sim/objc -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -CFLAGS "-march=native -O3" core/rtl/i808x.sv core/rtl/sound.sv core/rtl/shorter.sv core/rtl/board.sv sim/cointop.sv sim/coin.cpp -o coin > sim/objc.log 2>&1 || { grep -A6 -E '%Error|error:' sim/objc.log | head -40; exit 1; }
echo built
