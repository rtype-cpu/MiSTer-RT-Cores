// Changes the picture position 1000 times at random moments and checks that
// every sync pulse stays whole:  sync_tb v_first v_last v_sync
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int argc, char **argv)
{
	auto *t = new Vvideo_timing;
	t->v_first = atoi(argv[1]); t->v_last = atoi(argv[2]); t->v_sync = atoi(argv[3]); t->ce_pix = 1;
	srand(7);
	long bad = 0, changes = 0, next = 100000, hr = 0, vr = 0, hn = 0, vn = 0, n = 0, end = 0;
	long hmin = 1e9, hmax = 0, vmin = 1e9, vmax = 0; bool ph = false, pv = false;
	for (; !end || n < end; n++) {
		if (n == next && changes < 1000) {
			if (rand() & 1) t->h_adj = rand() & 15;
			if (rand() & 1) t->v_adj = rand() & 15;
			changes++; next = n + 1 + rand() % 60000;
			if (changes == 1000) end = n + 400000;
		}
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if (t->hsync && !ph) { if (hn++) { long p = n - hr; if (p < hmin) hmin = p; if (p > hmax) hmax = p; } hr = n; }
		if (!t->hsync && ph && n - hr != 24) bad++;
		if (t->vsync && !pv) { if (vn++) { long p = n - vr; if (p < vmin) vmin = p; if (p > vmax) vmax = p; } vr = n; }
		if (!t->vsync && pv && n - vr != 2560) bad++;
		ph = t->hsync; pv = t->vsync;
	}
	long lines = n / 320, screens = n / 81920;
	bool ok = !bad && labs(hn - lines) < 2 && labs(vn - screens) < 2 && hmin >= 290 && hmax <= 350 && vmin >= 81920 - 15 * 320 && vmax <= 81920 + 15 * 320;
	printf("%ld changes, %ld line syncs in %ld lines, %ld screen syncs in %ld screens, wrong length %ld, line %ld-%ld pixels, screen %.1f-%.1f lines: %s\n",
		changes, hn, lines, vn, screens, bad, hmin, hmax, vmin / 320.0, vmax / 320.0, ok ? "PASS" : "FAIL");
	return !ok;
}
