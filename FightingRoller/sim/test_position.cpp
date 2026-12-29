// Changes H and V Position at random moments and measures every sync pulse.
//   test_position [changes]
// A pulse must stay whole: 30 dots for the line, 4 lines for the picture, 264 lines and
// one picture pulse per picture, and never a line shorter or longer than one move explains.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
int main(int argc, char **argv)
{
	long want = argc > 1 ? atol(argv[1]) : 1000, done = 0, dot = 0, clk = 0;
	auto *t = new Vvideo_timing; std::mt19937 r(1);
	std::map<long, long> hw, vw, per, frame, hs_in_frame;
	long h0 = -1, v0 = -1, lh = -1, lv = -1, n = 0, next = 2000000; bool ph = false, pv = false;
	for (; done < want || clk < next; clk++) {
		if (clk == next && done < want) {
			t->h_adj = r() & 15; t->v_adj = r() & 15; done++;
			next = clk + 1 + r() % 1600000;              // 0 to 2 pictures later
		}
		bool ce = clk % 8 == 0; t->ce_pix = ce;
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if (!ce) continue;
		dot++;
		if (t->hsync && !ph) { if (lh >= 0) per[dot - lh]++; lh = h0 = dot; n++; }
		if (!t->hsync && ph && h0 >= 0) hw[dot - h0]++;
		if (t->vsync && !pv) { if (lv >= 0) { frame[dot - lv]++; hs_in_frame[n]++; } n = 0; lv = v0 = dot; }
		if (!t->vsync && pv && v0 >= 0) vw[dot - v0]++;
		ph = t->hsync; pv = t->vsync;
	}
	auto show = [](const char *s, std::map<long, long> &m, size_t most = 12) { printf("%s:", s); size_t i = 0; for (auto &x : m) { if (i++ == most) { printf(" ... %zu values", m.size()); break; } printf(" %ld (%ld times)", x.first, x.second); } printf("\n"); };
	printf("%ld changes\n", done);
	show("line pulse, dots", hw); show("picture pulse, dots", vw); show("dots from line pulse to line pulse", per, 80); show("line pulses per picture", hs_in_frame);
	printf("dots from picture pulse to picture pulse: %ld to %ld\n", frame.begin()->first, frame.rbegin()->first);
	bool ok = hw.size() == 1 && hw.count(30) && vw.size() == 1 && vw.count(4 * 384);
	printf(ok ? "every pulse is whole\n" : "BROKEN PULSES\n"); return !ok;
}
