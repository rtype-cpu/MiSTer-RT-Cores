// Every H and V Position and Shorter Picture: one sync pulse of the same length in each line and in each picture, outside the
// visible part, 512 x 224 dots, lines of 2560 clocks. Then random changes at random clocks.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <set>
#include <algorithm>
typedef std::set<long> S;
static Vvideo_timing *t; static long n;
static void tick() { n++; t->ce_dot = !(n & 3); t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
int main(int argc, char **)   // any argument: only the random changes
{
	const long L = 2560, P = L * 264; int bad = 0; const long wmin[3] = {188, 187, 189};
	for (int s = argc > 1 ? 3 : 0; s < 3; s++) { S ces, mid; for (int ha = 0; ha < 16; ha++) for (int va = 0; va < 16; va++) {
		t = new Vvideo_timing; n = 0; t->h_adj = ha; t->v_adj = va; t->shorter = s;
		for (long i = 0; i < P + P / 2; i++) tick();                      // takes the settings over
		S hp, hw, vp, vw, dots, ce; long hr = -1, vr = -1, cl = -1, d = 0, a = -1, lit = 0, tl = -1; S vt; bool h = t->hsync, v = t->vsync, hb = t->hblank, overlap = 0;
		for (long i = 0; i < P * 5; i++) {
			t->ce_dot = !((n + 1) & 3); t->eval(); bool c = t->ce_pix; if (t->vbl_tick) { if (tl >= 0) vt.insert(n - tl); tl = n; } tick();
			if (c) { if (cl >= 0 && !t->hblank) { ce.insert(n - cl); } cl = n; if (!t->hblank) d++; }
			if (hb && !t->hblank) { a = n; } if (!hb && t->hblank) { if (a >= 0) { dots.insert(d); lit += !t->vblank; } d = 0; }
			if (t->hsync && !h) { if (hr >= 0) hp.insert(n - hr); hr = n; if (a > 0 && !ha) mid.insert((n - a) * 2); } if (!t->hsync && h && hr >= 0) hw.insert(n - hr);
			if (t->vsync && !v) { if (vr >= 0) vp.insert(n - vr); vr = n; } if (!t->vsync && v && vr >= 0) vw.insert(n - vr);
			h = t->hsync; v = t->vsync; hb = t->hblank;
			if ((h && !t->hblank) || (v && !t->vblank)) overlap = 1;
		}
		bool ok = hp == S{L} && hw.size() == 1 && *hw.begin() >= 187 && *hw.begin() <= 190 && vp == S{P} && vw == S{L * 3} && dots == S{512} && lit == 224 * 5 && vt == S{P} && !overlap;
		for (auto x : ce) ces.insert(x);
		if (!ok) { bad++; printf("shorter %d H %d V %d: line %ld picture %ld sync %ld %ld dots %ld lines %ld overlap %d\n", s, ha, va, *hp.begin(), *vp.begin(), *hw.begin(), *vw.begin(), *dots.begin(), lit, overlap); }
		delete t; }
		printf("shorter %d: clocks for a dot", s); for (auto x : ces) printf(" %ld", x);
		printf(", middle of the picture to the sync %.1f clocks\n", *mid.begin() / 2.0 - 512 * (4 - s / 4.0) / 2);
	}
	printf("%d settings, %d bad\n", 768, bad);
	long total = 0;
	for (int seed = 1; seed <= 3; seed++) {                                  // whole pulses, one in each line and one in each picture
		t = new Vvideo_timing; n = 0; t->h_adj = t->v_adj = 0; srand(seed);
		long odd = 0, dev = 0, at = 0, hr = 0, vr = 0, next = 1600000, lines = 0, wrong = 0, pics = 0, changes = 0, kinds = 0, tl = 0, cl = 0, d = 0; bool h = 0, v = 0, hb = 1;
		while (changes < 1000) {
			if (n == next) { int s = t->shorter; t->h_adj = rand() & 15; t->v_adj = rand() & 15; t->shorter = rand() % 3; kinds += s != t->shorter; changes++; at = n; next = n + 1 + rand() % 2000000; }
			t->ce_dot = !((n + 1) & 3); t->eval(); bool c = t->ce_pix; if (t->vbl_tick) { if (tl && n - tl != P) wrong++; tl = n; } tick();
			if (c) { if (n - cl < 3) wrong++; cl = n; if (!t->hblank) d++; }
			if (!hb && t->hblank) { if (lines > 2 && d != 512) wrong++; d = 0; }
			if (t->hsync && !h) { if (hr && n - hr != L) { odd++; dev = std::max(dev, labs(n - hr - L)); if (labs(n - hr - L) > 250 || n - at > P + L) wrong++; } hr = n; lines++; } if (!t->hsync && h && (n - hr < 187 || n - hr > 190)) wrong++;
			if (t->vsync && !v) { if (vr && (n - vr < L * 247 || n - vr > L * 281)) wrong++; vr = n; pics++; } if (!t->vsync && v && n - vr != L * 3) wrong++;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) wrong++;
			h = t->hsync; v = t->vsync; hb = t->hblank;
		}
		printf("%ld changes (%ld of Shorter Picture), %ld pictures, %ld lines, %ld of another length (once for a change, by up to %ld clocks), %ld wrong\n", changes, kinds, pics, lines, odd, dev, wrong); total += wrong; delete t;
	}
	return bad != 0 || total;
}
