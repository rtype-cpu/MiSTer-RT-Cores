// Moves the picture at random moments and checks that every sync pulse stays whole.
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
int main()
{
	Vvideo_timing t; srand(5); long hw = 0, vw = 0, hn = 0, vn = 0, bad = 0, changes = 0, last_h = -1, last_v = -1, i = 0, next = 0, hmin = 1e9, hmax = 0, vmin = 1e9, vmax = 0; bool ph = 0, pv = 0;
	t.ce_pix = 1; t.mame_t = 0;
	for (; changes < 1000 || i < next; i++) {
		if (i >= next) { t.h_adj = rand() & 15; t.v_adj = rand() & 15; changes++; next = i + rand() % 250000; }
		t.clk = 0; t.eval(); t.clk = 1; t.eval();
		if (t.hsync && !ph) { if (last_h >= 0) { long p = i - last_h; hmin = p < hmin ? p : hmin; hmax = p > hmax ? p : hmax; } last_h = i; hn++; hw = 0; }
		if (t.vsync && !pv) { if (last_v >= 0) { long p = i - last_v; vmin = p < vmin ? p : vmin; vmax = p > vmax ? p : vmax; } last_v = i; vn++; vw = 0; }
		hw += t.hsync; vw += t.vsync;
		if (!t.hsync && ph && hw != 30) bad++;
		if (!t.vsync && pv && vw != 4 * 384) bad++;
		ph = t.hsync; pv = t.vsync;
	}
	printf("%ld changes, %ld line and %ld picture pulses in %.1f pictures (%.0f lines), %ld of wrong length; line distance %ld to %ld dots, picture distance %ld to %ld dots\n", changes, hn, vn, i / 101376.0, i / 384.0, bad, hmin, hmax, vmin, vmax);
	return bad != 0;
}
