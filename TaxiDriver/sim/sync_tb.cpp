// The picture counters and sync pulses alone (rtl/video_timing.sv), one clock per dot, while H and V Position change.
//   sync_tb <pictures> <seed> <mean dots between changes>
// First every value up and down for H, then for V, then random jumps of one or both.
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
int main(int argc, char **argv)
{
	long pics = atol(argv[1]), mean = atol(argv[3]); std::mt19937 rnd(atol(argv[2]));
	auto *t = new Vvideo_timing; t->ce_pix = 1; t->mame_rate = 0; t->h_adj = 0; t->v_adj = 0;
	const char *what[6] = {"dots from line pulse to line pulse", "dots of a line pulse", "lines from picture pulse to picture pulse",
		"dots of a picture pulse", "line pulses in a picture (264)", "picture pulses in a picture (1)"};
	std::map<long, long> hist[6];
	long dot = 0, hr = 0, vr = 0, hv = 0, hall = 0, hn = 0, vn = 0, p = 0, at = 320 * 264 * 2, n = 0; bool phs = 0, pvs = 0, pvb = 1;
	auto note = [&](int i, long x) { if (p >= 2) hist[i][x]++; };
	while (p < pics) {
		if (dot == at) {
			if (n < 32) t->h_adj = n < 16 ? n : 31 - n; else if (n < 64) t->v_adj = (n < 48 ? n : 63 - n) & 15;
			else { if (rnd() % 3) t->h_adj = rnd() & 15; if (rnd() % 3) t->v_adj = rnd() & 15; }
			n++; at = dot + 1 + rnd() % (2 * mean);
		}
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); dot++;
		if (t->hsync && !phs) { note(0, dot - hr); hr = dot; hn++; hall++; }
		if (!t->hsync && phs) note(1, dot - hr);
		if (t->vsync && !pvs) { note(2, hall - hv); hv = hall; vr = dot; vn++; }
		if (!t->vsync && pvs) note(3, dot - vr);
		if (t->vblank && !pvb) { note(4, hn); note(5, vn); hn = vn = 0; p++; }
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank;
	}
	printf("%ld pictures, position changed %ld times\n", p, n);
	for (int i = 0; i < 6; i++) {
		long c = 0; int k = 0; for (auto &x : hist[i]) c += x.second;
		printf("%s: %ld measured, shortest %ld, longest %ld; value x times:", what[i], c, hist[i].begin()->first, hist[i].rbegin()->first);
		for (auto &x : hist[i]) { if (k++ == 40) { printf(" ..."); break; } printf(" %ldx%ld", x.first, x.second); }
		printf("\n");
	}
	return 0;
}
