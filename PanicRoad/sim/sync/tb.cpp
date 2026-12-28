// Every value of H and V Position: 3 pictures each. The sync pulses must have one length and one distance and stay in the blanking.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <set>
int main()
{
	auto *t = new Vvideo_timing; long bad = 0, change = 0; std::set<long> lines, pics, hw, vw; long hmin = 999, hmax = -1; int vmin = 999, vmax = -1;
	auto step = [&]() { t->ce_pix = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int k = 0; k < 512; k++) {               // the second time in another order, so with larger steps
		int c = k < 256 ? k : (k * 97 + 13) & 255; long when = ((k * 7919L + 31) * 6151) % (392 * 256);      // changes at any moment of the picture
		bool hs = t->hsync, vs = t->vsync; long n = 0, lh = -1, lv = -1, rh = 0, rv = 0;
		for (; n < 392 * 256 * 4; n++) {
			if (n == when) { t->h_adj = c & 15; t->v_adj = c >> 4; }
			step(); bool steady = n > 392 * 256 * 2;
			if (t->hsync && !hs) { if (lh >= 0) { if (steady) lines.insert(n - lh); else if (n - lh < 360 || n - lh > 424) change++; } lh = n; }
			if (!t->hsync && hs && lh >= 0) hw.insert(n - lh);
			if (t->vsync && !vs) { if (lv >= 392 * 256 * 2) pics.insert(n - lv); lv = n; }
			if (!t->vsync && vs && lv >= 0) vw.insert(n - lv);
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) bad++;
			hs = t->hsync; vs = t->vsync;
		}
	}
	auto show = [](const char *s, std::set<long> &x) { printf("%s:", s); for (long i : x) printf(" %ld", i); printf("\n"); };
	show("pixels per line", lines); show("pixels per picture", pics); show("length of hsync", hw); show("length of vsync", vw);
	printf("sync inside the picture: %ld clocks, lines more than 32 pixels off while a value changes: %ld\n", bad, change);
}
