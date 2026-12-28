// H and V Position changed at random moments, 1000 times and more: every sync pulse must be whole
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <map>
int main(int argc, char **argv)
{
	int ce = 8, N = argc > 1 ? atoi(argv[1]) : 1000; uint64_t z = 0x9E3779B97F4A7C15ull; auto rn = [&](uint32_t n) { z ^= z << 13; z ^= z >> 7; z ^= z << 17; return (long)((uint32_t)(z >> 20) % n); };
	auto *t = new Vvideo_timing; std::map<long, long> hw, vw, hd, vd; long bad = 0, n = 0, next = 0, lh = -1, lv = -1; int done = 0; bool hs = 0, vs = 0; long same = 0;
	while (done < N || n < next) {
		if (n == next && done < N) { t->h_adj = rn(16); t->v_adj = rn(16); done++; same += rn(4) == 0;
			next = n + 1 + (rn(3) ? rn(392 * 256 * 8 * 2) : rn(40000)); if (done == N) next = n + 392 * 256 * 8 * 3; }
		t->ce_pix = n % ce == ce - 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++;
		if (t->hsync && !hs) { if (lh >= 0) hd[(n - lh) / ce]++; lh = n; }
		if (!t->hsync && hs) hw[n - lh]++;
		if (t->vsync && !vs) { if (lv >= 0) vd[(n - lv) / ce]++; lv = n; }
		if (!t->vsync && vs && lv >= 0) vw[n - lv]++;
		if (t->ce_pix && ((t->hsync && !t->hblank) || (t->vsync && !t->vblank))) bad++;
		hs = t->hsync; vs = t->vsync;
	}
	auto show = [](const char *s, std::map<long, long> &m, long d) { long c = 0; for (auto &i : m) c += i.second; printf("%s: %ld,", s, c); if (m.size() < 5) for (auto &i : m) printf(" %ld x %.3f", i.second, (double)i.first / d); else printf(" from %ld to %ld", m.begin()->first / d, m.rbegin()->first / d); printf("\n"); };
	printf("changes %d in %.1f pictures\n", done, n / 802816.); show("hsync pulses, pixels long", hw, 8); show("vsync pulses, lines long", vw, 8 * 392); show("pixels from hsync to hsync", hd, 1); show("pixels from vsync to vsync", vd, 1); printf("pixels with sync inside the picture: %ld\n", bad);
}
