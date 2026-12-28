#!/bin/sh
# out.sh rom.bin : the picture on its way to the video output (block "VIDEO" of Arcade-TenSpot.sv) against the board's own output
cd "$(dirname "$0")"; O=/tmp/out; mkdir -p $O/r
{ echo 'module top_out(input clk, clk_vid, reset, rom_wr, input [17:0] rom_addr, input [7:0] rom_data, output ce_out, output [23:0] rgb_s, output reg ce_pix, output reg [23:0] rgb, output reg hblank, vblank, hsync, vsync, output frame);
wire hb_s, vb_s, hs_s, vs_s; initial ce_pix = 0;
tenspot_board board(.clk(clk), .reset(reset), .pause(1'"'b0), .waits(1'b1), .turn(1'b0), .names(1'b1), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .dsw(60'h310410410410400), .in0(8'd0), .in1(8'd0), .coin(2'd0), .start(2'd0), .next(1'b0), .h_adj(4'd0), .v_adj(4'd0), .solo(1'b0), .solo_game(4'd0), .solo_in(24'd0), .cmp(1'b0), .star_at(17'd0), .ce_out(ce_out), .rgb(rgb_s), .hblank(hb_s), .vblank(vb_s), .hsync(hs_s), .vsync(vs_s), .audio(), .frame(frame), .halt(), .game(), .coin_count());"
  sed -n '/^reg         tog = 0/,/^end/p' ../Arcade-TenSpot.sv | sed 's/, ce_pix = 0;/;/; /^reg  \[23:0\] rgb;/d; /^reg         hblank/d'; echo endmodule; } > $O/r/top_out.sv
cp ../rtl/*.sv ../rtl/*.vh fast.sv obj/cpu/T80pa.v $O/r/; sed -i 's/\bposedge\b/edge/g' $O/r/*
cat > $O/m.cpp <<'C'
#include "Vtop_out.h"
#include <vector>
#include <cstdio>
int main(int n, char **v) { auto *t = new Vtop_out; std::vector<unsigned char> r(0x3D000); FILE *f = fopen(v[1], "rb"); if (fread(r.data(), 1, r.size(), f) != r.size()) return 1;
	std::vector<unsigned> a, b; long bad = 0, ces = 0, early = 0, change = 0, since = 0, least = 99; bool on = 0;
	auto half = [&](bool sys) { bool ce = t->ce_pix; unsigned p = t->rgb, s = t->hsync << 3 | t->vsync << 2 | t->hblank << 1 | t->vblank; unsigned rs = t->rgb_s; bool c0 = t->ce_out;
		if (sys) t->clk = !t->clk; t->clk_vid = !t->clk_vid; t->eval();
		unsigned s2 = t->hsync << 3 | t->vsync << 2 | t->hblank << 1 | t->vblank;
		if (on && ce) { ces++; b.push_back(p); if (p != t->rgb || s != s2) bad++; }     // the edge that takes the picture: value before and after it
		if (on && !ce && t->ce_pix && rs != t->rgb) early++;                            // taken over from the board: the value that stood there before the edge
		since = rs != t->rgb_s ? 0 : since + 1; if (on && t->ce_pix && !ce && since < least) least = since;
		if (on && t->ce_out != c0) a.push_back(t->rgb_s); };
	t->reset = 1; t->eval(); half(1); half(0); for (size_t i = 0; i < r.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = r[i]; half(1); half(0); } t->rom_wr = 0; for (int i = 0; i < 999; i++) { half(1); half(0); } t->reset = 0;
	int fr = 0; while (fr < atoi(v[2])) { half(1); half(0); if (t->frame) fr++; if (fr == 20) on = 1; }
	long d = 0; size_t k = std::min(a.size(), b.size()); for (size_t i = 0; i < k; i++) d += a[i] != b[i]; long nz = 0; for (auto z : b) nz += z != 0;
	printf("points %ld, not black %ld; different before and after the edge: %ld; not the value before the edge: %ld; against the board's own output, %zu points: different %ld\n", ces, nz, bad, early, k, d); }
C
verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-timing --no-assert -DNOSOUND -I$O/r --top-module top_out -Mdir $O/o -o t $O/r/top_out.sv $O/r/tenspot_board.sv $O/r/names.sv $O/r/video.sv $O/r/video_timing.sv $O/r/dpram.sv $O/r/rom.sv $O/r/fast.sv $O/r/T80pa.v $O/m.cpp > $O/log 2>&1 || { tail -5 $O/log; exit 1; }
$O/o/t "$1" "${2:-150}"
