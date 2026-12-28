// Every H and V position with every picture size: the sync must keep its length, its period and stay inside the blanking.
// Then new values at random moments. Times in clocks, 8 for a pixel.   sync_test [part of 4]
#include "Vsync_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <set>
#include <random>
int main(int argc, char **argv) {
	int part = argc > 1 ? atoi(argv[1]) : -1;
	auto *t = new Vsync_top; t->mame = 0; int bad = 0, set = 0; long n = 0; const long LINE = 320 * 8, PIC = LINE * 262;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; };
	// at 7/8 the last pixel stays one clock longer, until the next one of the board
	for (int s = 0; s < 3; s++) if (part < 0 || part == s) for (int hv = 0; hv < 256; hv++) {
		t->h_adj = hv & 15; t->v_adj = hv >> 4; t->shorter = s; set++;
		for (long i = 0; i < PIC; i++) tick();
		std::set<long> hl, hp, vl, vp, wd; long hs = -1, vs = -1, hb = -1, lines = 0; bool ph = t->hsync, pv = t->vsync, pb = t->hblank, out = false;
		for (long i = 0; i < PIC * 2 + LINE; i++) {
			tick();
			if (t->hsync && !ph) { if (hs >= 0) hp.insert(n - hs); hs = n; } if (!t->hsync && ph && hs >= 0) hl.insert(n - hs);
			if (t->vsync && !pv) { if (vs >= 0) vp.insert(n - vs); vs = n; } if (!t->vsync && pv && vs >= 0) vl.insert(n - vs);
			if (!t->hblank && pb) hb = n; if (t->hblank && !pb && hb >= 0 && !t->vblank) { wd.insert(n - hb); lines++; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) out = true;
			ph = t->hsync; pv = t->vsync; pb = t->hblank;
		}
		bool ok = !out && hl == std::set<long>{192} && hp == std::set<long>{LINE} && vl == std::set<long>{3 * LINE} && (vp.empty() || vp == std::set<long>{PIC}) && wd == std::set<long>{s == 0 ? 2048 : s == 1 ? 1920 : 1793} && lines >= 448 && lines <= 449;
		if (!ok) { bad++; printf("bad: size %d h %d v %d lines %ld\n", s, hv & 15, hv >> 4, lines); }
	}
	if (set) printf("%d settings, %d bad\n", set, bad);
	if (part >= 0 && part != 3) return bad != 0;
	std::mt19937 r(1); long next = 0, ch = 0, bh = 0, bv = 0, nh = 0, nv = 0, bb = 0, hs = -1, vs = -1; bool ph = t->hsync, pv = t->vsync;
	for (long i = 0, e = PIC * 1200; i < e; i++) {
		if (i >= next) { t->h_adj = r() & 15; t->v_adj = r() & 15; t->shorter = r() & 3; ch++; next = i + 1 + (r() % 4 ? r() % 1600000 : r() % 1600); }
		tick();
		if (t->hsync && !ph) { if (hs >= 0 && labs(n - hs - LINE) > 32 * 8) bh++; hs = n; } if (!t->hsync && ph && hs >= 0) { nh++; if (n - hs != 192) bh++; }
		if (t->vsync && !pv) vs = n; if (!t->vsync && pv && vs >= 0) { nv++; if (n - vs != 3 * LINE) bv++; }
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) bb++;
		ph = t->hsync; pv = t->vsync;
	}
	printf("%ld changes while running: %ld line pulses, %ld bad; %ld picture pulses, %ld bad; outside the blanking %ld\n", ch, nh, bh, nv, bv, bb);
	return bad || bh || bv || bb;
}
