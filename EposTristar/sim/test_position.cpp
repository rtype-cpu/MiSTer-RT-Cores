// Changes H and V Position at random moments and measures every sync pulse.
//   test_position [changes]
// Every pulse must stay whole and no line or screen may lose its pulse for longer than one move explains.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
int main(int argc, char **argv)
{
	long want = argc > 1 ? atol(argv[1]) : 1000, done = 0, dot = 0, next = 200000;
	auto *t = new Vvideo_timing; std::mt19937 r(1);
	std::map<long, long> hw, vw, line, screen; long h0 = -1, v0 = -1; bool ph = false, pv = false;
	t->ce_pix = 1;
	for (; done < want || dot < next; dot++) {
		if (dot == next && done < want) { t->h_adj = r() & 15; t->v_adj = r() & 15; done++; next = dot + 1 + r() % 180000; }
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if (t->hsync && !ph) { if (h0 >= 0) line[dot - h0]++; h0 = dot; }
		if (!t->hsync && ph) hw[dot - h0]++;
		if (t->vsync && !pv) { if (v0 >= 0) screen[(dot - v0) / 352]++; v0 = dot; }
		if (!t->vsync && pv) vw[dot - v0]++;
		ph = t->hsync; pv = t->vsync;
	}
	printf("%ld changes, line pulse", done); for (auto &x : hw) printf(" %ld dots (%ld)", x.first, x.second);
	printf(", screen pulse"); for (auto &x : vw) printf(" %ld dots (%ld)", x.first, x.second);
	printf("\nline to line %ld to %ld dots, screen to screen %ld to %ld lines\n", line.begin()->first, line.rbegin()->first, screen.begin()->first, screen.rbegin()->first);
	bool ok = hw.size() == 1 && hw.count(16) && vw.size() == 1 && vw.count(704) && line.rbegin()->first < 704 && screen.rbegin()->first < 516;
	puts(ok ? "every pulse is whole" : "BROKEN PULSES"); return !ok;
}
