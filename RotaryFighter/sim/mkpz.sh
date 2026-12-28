#!/bin/bash
# mkpz.sh: test top for pauses and menu changes: the coin code of the real top file in front of the board
{ cat <<'T'
module pztop(input clk_sys, reset, pause, input [1:0] game, input [7:0] sw, input [31:0] joy, input flip, overlay, red, input [3:0] ha, va, input [1:0] sh, input dl_wr, input [13:0] dl_addr, input [7:0] dl_data,
 output hs, vs, hbl, vbl, ce_pix, output [23:0] rgb, output [15:0] audio, output held, output wr, io, output [15:0] a, output [7:0] d);
assign held = paused;
T
sed -n '/^\/\/ Coin switches/,/^\/\/ With the cabinet/p' core/Arcade-RotaryFighter.sv | sed '$d'
cat <<'T'
board board(.clk(clk_sys), .reset(reset), .pause(pause), .paused(paused), .game(game), .coin(coin[0]), .service(coin[1] & ~rot), .test(1'b0), .fast_shot(1'b0),
	.start(joy[6:5]), .fire({2{joy[4]}}), .left({2{joy[1]}}), .right({2{joy[0]}}), .dsw(sw), .flip(flip), .overlay(overlay), .red_flash(red), .h_adj(ha), .v_adj(va), .short_mode(sh),
	.ce_pix(ce_pix), .hblank(hbl), .vblank(vbl), .hsync(hs), .vsync(vs), .rgb(rgb), .audio(audio), .coin_counter(), .award(),
	.sim(1'b0), .sim_ce(1'b0), .sim_int(1'b0), .sim_int2(1'b0), .sim_vbl(1'b0), .dbg_wr(wr), .dbg_io(io), .dbg_a(a), .dbg_do(d),
	.dl_wr(dl_wr), .dl_addr(dl_addr), .dl_data(dl_data));
endmodule
T
} > sim/pztop.sv
export HOME=/tmp CCACHE_DISABLE=1
verilator --cc --exe --build -j 2 -O3 -DSIM --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH --top-module pztop --Mdir sim/objp -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -CFLAGS "-march=native -O3" core/rtl/i808x.sv core/rtl/sound.sv core/rtl/shorter.sv core/rtl/board.sv sim/pztop.sv sim/${EXE:-pz}.cpp -o ${EXE:-pz} > sim/objp.log 2>&1 || { grep -A6 -E '%Error|error:' sim/objp.log | head -40; exit 1; }
echo built
