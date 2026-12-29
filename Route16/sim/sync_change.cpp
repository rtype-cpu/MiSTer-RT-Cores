// H and V Position and Shorter Picture changed at random moments while the picture runs: cut, doubled or missing sync pulses
// verilator --cc --exe --build --top-module video ../rtl/video.sv sync_change.cpp
#include "Vvideo.h"
#include <cstdio>
#include <cstdlib>
#include <random>
int main(int c, char **a)
{
	const long N = c > 1 ? atoi(a[1]) : 1000, W = 320, F = W * 260; std::mt19937 r(7); auto *t = new Vvideo; t->ce_pix = 1;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int i = 0; i < 2 * F; i++) tick();
	bool ph = t->hsync, pv = t->vsync, h0 = false, v0 = false; long lh = -1, lv = -1, next = r() % (2 * F), done = 0, end = -1, T = 0;
	long hs = 0, vs = 0, badh = 0, badv = 0, gaph = 0, gapv = 0, inpic = 0, inh = 0, inv = 0, seen = 0;
	for (; end < 0 || T < end; T++) {
		if (done < N && T == next) {      // a quarter each on purpose in a line pulse and in a picture pulse
			if ((done % 4 == 1 && !t->hsync) || (done % 4 == 2 && !t->vsync)) next++;
			else { inh += t->hsync; inv += t->vsync; int k = r() % 4; if (k == 3 || r() % 4 == 0) t->shorter = r() & 3; if (k != 1 && k != 3) t->h_adj = r() & 15; if (k != 0 && k != 3) t->v_adj = r() % 13; done++; next = T + 1 + r() % (2 * F); if (done == N) end = T + 4 * F; }
		}
		tick();
		if (t->hsync && !ph) { hs++; if (h0) { long g = T - lh; if (g < W - 30 || g > W + 30) gaph++; else if (g != W) seen++; } lh = T; h0 = true; }
		if (!t->hsync && ph && h0 && T - lh != 24) badh++;
		if (t->vsync && !pv) { vs++; if (v0) { long g = T - lv; if (g < F - 13 * W - 30 || g > F + 13 * W + 30) gapv++; } lv = T; v0 = true; }
		if (!t->vsync && pv && v0 && T - lv != 4 * W) badv++;
		inpic += (t->hsync && !t->hblank) || (t->vsync && !t->vblank);
		ph = t->hsync; pv = t->vsync;
	}
	printf("%ld changes (%ld in a line pulse, %ld in a picture pulse), %ld pictures: %ld line pulses, %ld of wrong length, %ld with a wrong distance, %ld moved; %ld picture pulses, %ld of wrong length, %ld with a wrong distance; %ld dots of sync in the picture\n",
		done, inh, inv, T / F, hs, badh, gaph, seen, vs, badv, gapv, inpic);
	return badh || badv || gaph || gapv || inpic;
}
