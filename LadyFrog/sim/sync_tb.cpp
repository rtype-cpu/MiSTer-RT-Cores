// all 256 H/V Position values: line and picture length, length of the sync pulses, sync only in the blanking; values also change in mid picture
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int argc, char **argv) {
	auto *t = new Vvideo_timing; long clk = 0; int bad = 0, badmove = 0;
	auto run = [&](long n, bool check, int &err) { static bool ph = 0, pv = 0; static long lh = 0, lv = 0, rh = 0, rv = 0; int lines = 0;
		static int skip = 0; if (!check) skip = 0;
		for (long i = 0; i < n; i++) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
			bool h = t->hsync, v = t->vsync;
			if (h && !ph) { if (check && clk - rh != 3060) err++; rh = clk; }
			if (!h && ph && check && clk - rh != 28 * 8) err++;
			if (v && !pv) { if (check && clk - rv != 3060 * 262) err++; rv = clk; }
			if (!v && pv && check && clk - rv != 3060 * 3) err++;
			if (check && ((h && !t->hblank) || (v && !t->vblank))) err++;
			ph = h; pv = v; } };
	int dummy = 0; const long P = 3060 * 262;
	for (int q = atoi(argv[1]); q < atoi(argv[2]); q++) { t->h_adj = q & 15; t->v_adj = q >> 4; run(P * 5 / 2, false, dummy); int e = 0; run(P * 3, true, e); if (e) { bad++; printf("H %d V %d: %d faults\n", q & 15, q >> 4, e); } }
	printf("values with a fault: %d in %s to %s\n", bad, argv[1], argv[2]);
	return 0;
}
