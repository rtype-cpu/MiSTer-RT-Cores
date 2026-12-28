// The sync pulses while the picture position is changed at any moment.
// verilator --cc --exe --build -Mdir obj/sync --top-module video_timing ../rtl/video_timing.sv $PWD/tb_sync.cpp && obj/sync/Vvideo_timing
#include "Vvideo_timing.h"
#include <cstdio>
#include <random>
#include <set>
int main() {
	Vvideo_timing t; std::mt19937 rnd(1); std::set<int> seen;
	long dots = 0, bad = 0, hp = 0, vp = 0; int hw = 0, vw = 0, per_line = 0, per_frame = 0, ph = 0, pv = 0; long next = 0; bool phb = true, pvb = true, warm = false;
	auto dot = [&]() { t.ce_pix = 1; t.clk = 0; t.eval(); t.clk = 1; t.eval(); dots++; };
	for (long fr = 0; fr < 3000;) {
		if (dots >= next) { t.h_adj = rnd() & 15; t.v_adj = rnd() & 15; next = dots + (fr & 512 ? 1 + rnd() % 119472 : 119472 * 2 - rnd() % 456); }
		dot();
		if (t.hsync) hw++; if (t.vsync) vw++;
		if ((t.hsync && !t.hblank) || (t.vsync && !t.vblank)) { bad++; }
		if (!t.hsync && ph) { hp++; if (hw != 34 && warm) { bad++; printf("hsync %d dots\n", hw); } hw = 0; per_line++; }
		if (!t.vsync && pv) { vp++; if (vw != 3 * 456 && warm) { bad++; printf("vsync %d dots\n", vw); } vw = 0; per_frame++; }
		if (!t.hblank && phb) { if (per_line != 1 && warm && !t.vblank) { bad++; printf("%d hsync in a line\n", per_line); } per_line = 0; }
		if (!t.vblank && pvb) { fr++; if (per_frame != 1 && warm) { bad++; printf("%d vsync in a picture\n", per_frame); } per_frame = 0; warm = fr > 1; seen.insert(t.h_adj | t.v_adj << 4); }
		ph = t.hsync; pv = t.vsync; phb = t.hblank; pvb = t.vblank;
	}
	printf("%zu of 256 positions, 3000 pictures, %ld hsync, %ld vsync pulses, %ld faults\n", seen.size(), hp, vp, bad);
	return bad != 0;
}
