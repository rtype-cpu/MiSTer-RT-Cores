// H and V Position changed at random moments while the picture runs: cut, doubled or missing sync pulses
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
#include <random>
int main(int c, char **a) { int N = c > 1 ? atoi(a[1]) : 1000; std::mt19937 r(7); auto *t = new Vvideo_timing; t->ce_pix = 1; t->h_adj = t->v_adj = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	const long F = 384 * 263; for (int i = 0; i < 2 * F; i++) tick();
	bool ph = t->hsync, pv = t->vsync, h0 = false, v0 = false; long T = 0, hb = -1, vb = -1, lasth = -1, lastv = -1, next = r() % (2 * F);
	long hs = 0, vs = 0, badh = 0, badv = 0, gaph = 0, gapv = 0, inpic = 0, moved = 0, inh = 0, inv = 0; int done = 0;
	for (long end = -1; end < 0 || T < end; T++) {
		if (done < N && T == next) {     // half of the changes near or in a pulse on purpose
			int k = done % 4; if (k == 1 && !t->hsync) { next++; } else if (k == 2 && !(t->vsync)) { next++; }
			else { inh += t->hsync; inv += t->vsync; if (r() & 1) t->h_adj = r() & 15; else t->v_adj = r() & 15; if (r() % 4 == 0) { t->h_adj = r() & 15; t->v_adj = r() & 15; }
				done++; next = T + 1 + r() % (2 * F); if (done == N) end = T + 4 * F; } }
		tick();
		if (t->hsync && !ph) { hs++; if (lasth >= 0) { long g = T - lasth; if (g < 384 - 30 || g > 384 + 30) gaph++; else if (g != 384) moved++; } lasth = hb = T; h0 = true; }
		if (!t->hsync && ph && h0 && T - hb != 29) badh++;
		if (t->vsync && !pv) { vs++; if (lastv >= 0) { long g = T - lastv; if (g < F - 15 * 384 - 30 || g > F + 15 * 384 + 30) gapv++; } lastv = vb = T; v0 = true; }
		if (!t->vsync && pv && v0 && T - vb != 3 * 384) badv++;
		if ((t->hsync && !t->hblank && t->h > 0) || (t->vsync && !t->vblank)) inpic++;
		ph = t->hsync; pv = t->vsync; }
	printf("%d changes (%ld inside a line pulse, %ld inside a picture pulse), %ld pictures: %ld line pulses, %ld of wrong length, %ld with a wrong distance, %ld moved once; %ld picture pulses, %ld of wrong length, %ld with a wrong distance; %ld dots of sync in the picture\n",
		done, inh, inv, T / F, hs, badh, gaph, moved, vs, badv, gapv, inpic);
	return badh || badv || gaph || gapv || inpic; }
