// H and V Position and Line Rate changed at random moments: cut, doubled or missing sync pulses, lines of a wrong length
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
#include <random>
int main(int c, char **a)
{
	int N = c > 1 ? atoi(a[1]) : 1000, done = 0; std::mt19937 r(7); auto *t = new Vvideo_timing; t->ce_pix = 1;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int i = 0; i < 220000; i++) tick();
	bool ph = t->hsync, pv = t->vsync, h0 = false, v0 = false; long T = 0, hb = 0, vb = 0, lh = -1, lv = -1, next = 1000, end = -1, lines = 0;
	long inh = 0, inv = 0, hs = 0, vs = 0, badh = 0, badv = 0, gaph = 0, gapv = 0, moved = 0, inpic = 0, badline = 0, linestart = -1; int oldh = t->h;
	for (; end < 0 || T < end; T++) {
		if (done < N && T >= next && !(done % 4 == 1 && !t->hsync) && !(done % 4 == 2 && !t->vsync)) {   // half of them inside a pulse
			inh += t->hsync; inv += t->vsync;
			switch (r() % 4) { case 0: t->h_adj = r() & 15; break; case 1: t->v_adj = r() & 15; break; case 2: t->slow = r() & 1; break; default: t->h_adj = r() & 15; t->v_adj = r() & 15; t->slow = r() & 1; }
			next = T + 1 + r() % 200000; if (++done == N) end = T + 400000;
		}
		tick();
		if (t->h == 0 && oldh) { if (linestart >= 0) { long g = T - linestart; lines++; if (g != 384 && g != 391) badline++; } linestart = T; } oldh = t->h;
		if (t->hsync && !ph) { hs++; if (lh >= 0) { long g = T - lh; if (g < 384 - 30 || g > 391 + 30) gaph++; else if (g != 384 && g != 391) moved++; } lh = hb = T; h0 = true; }
		if (!t->hsync && ph && h0 && T - hb != 29) badh++;
		if (t->vsync && !pv) { vs++; if (lv >= 0) { long g = T - lv; if (g < 384 * 249 - 30 || g > 391 * 279 + 30) gapv++; } lv = vb = T; v0 = true; }
		if (!t->vsync && pv && v0 && T - vb != 3 * 384 && T - vb != 3 * 391) badv++;
		if ((t->hsync && !t->hblank && t->h > 0) || (t->vsync && !t->vblank)) inpic++;
		ph = t->hsync; pv = t->vsync;
	}
	printf("%d changes (%ld in a line pulse, %ld in a picture pulse); %ld lines, %ld of wrong length; %ld line pulses, %ld cut, %ld wrong distance, %ld moved once; %ld picture pulses, %ld cut, %ld wrong distance; %ld dots of sync in the picture\n",
		done, inh, inv, lines, badline, hs, badh, gaph, moved, vs, badv, gapv, inpic);
	return badline || badh || badv || gaph || gapv || inpic;
}
