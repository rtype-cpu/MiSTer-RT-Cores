// H and V position changed at random moments, <n> times: every sync pulse must stay whole.   tb_move [changes] [seed]
#include "Vron2_timing.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
int main(int c, char **v) {
	long want = c > 1 ? atol(v[1]) : 1000; std::mt19937 g(c > 2 ? atol(v[2]) : 1);
	auto *t = new Vron2_timing; t->as_mame = 0; t->ce_pix = 0; t->h_adj = t->v_adj = 0; t->shorter = 0;
	auto step = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	const int DOT = 6; const long LINE = 328 * DOT, PIC = LINE * 262; std::map<long, long> hw, vw, hp, vp, perpic; long k = 0, n = 0, next = PIC, inpic = 0, hs0 = 0, vs0 = 0, hn = 0, vn = 0, off = 0, sh = 0, in_h = 0, in_v = 0, lines = 0; bool hs = 0, vs = 0;
	while (n < want || k < next + 2 * PIC) {
		if (n < want && k >= next) {         // half of them aimed at the sync pulses, the rest anywhere; single steps as in the menu, and jumps
			bool aim = g() & 1; if (aim && !(t->hsync || t->vsync)) { }
			else {
				if (t->hsync) in_h++; if (t->vsync) in_v++;
				if (g() & 1) { if (g() & 1) t->h_adj = (t->h_adj + (g() & 1 ? 1 : 15)) & 15; else t->v_adj = (t->v_adj + (g() & 1 ? 1 : 15)) & 15; } else { t->h_adj = g() & 15; t->v_adj = g() & 15; }
				if ((g() & 3) == 0) { t->shorter = g() & 3; sh++; }
				n++; next = k + g() % (g() & 1 ? 3 * PIC : 2 * LINE);
			}
		}
		t->ce_pix = k % DOT == DOT - 1; step(); k++;
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++;
		if (t->hsync && !hs) { if (hn++) hp[k - hs0]++; hs0 = k; lines++; } if (!t->hsync && hs) hw[k - hs0]++;
		if (t->vsync != vs && !(t->hsync && !hs)) off++;
		if (t->vsync && !vs) { if (vn++) { vp[k - vs0]++; perpic[lines]++; } vs0 = k; lines = 0; } if (!t->vsync && vs) vw[k - vs0]++;
		hs = t->hsync; vs = t->vsync;
	}
	auto show = [](const char *s, std::map<long, long> &m, double d) { printf("%s: %.2f to %.2f, %zu values\n", s, m.begin()->first / d, m.rbegin()->first / d, m.size()); };
	printf("%ld changes, %ld with Shorter Picture too, %ld of them during a line pulse, %ld during a picture pulse; %ld line pulses, %ld picture pulses\n", n, sh, in_h, in_v, hn, vn);
	show("line pulse, dots", hw, DOT); show("picture pulse, lines", vw, LINE); show("from line pulse to line pulse, dots", hp, DOT); show("from picture pulse to picture pulse, lines", vp, LINE);
	long bh = 0, bv = 0; for (auto &x : hw) if (x.first != 24 * DOT) bh += x.second; for (auto &x : vw) if (x.first != 4 * LINE) bv += x.second;
	printf("line pulses not whole %ld, picture pulses not whole %ld, picture pulses that do not begin or end with a line pulse %ld, sync in the picture %ld: %s\n", bh, bv, off, inpic, bh || bv || off || inpic ? "BAD" : "GOOD");
}
