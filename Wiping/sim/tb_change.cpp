// Changes the picture position and the shorter picture at random clocks and checks that every sync pulse stays
// whole. Build like tb_short.cpp. Arguments: changes seed
#include "Vshort_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
int main(int argc, char **argv) {
	int changes = argc > 1 ? atoi(argv[1]) : 1000; std::mt19937 r(argc > 2 ? atoi(argv[2]) : 1);
	Vshort_top t; t.on = 0; t.h_adj = t.v_adj = 0;
	std::map<long, long> hs, vs, line, frame; long up = 0, last_h = 0, lines = 0, last_line = 0, v_up = 0; int phs = 0, pvs = 0, n = 0, in_h = 0, in_v = 0;
	long next = 2000000;
	for (long c = 0; n < changes || c < next + 2000000; c++) {
		if (c == next && n < changes) {
			if (t.hs) in_h++; if (t.vs) in_v++;
			switch (r() % 4) { case 0: t.h_adj = r() & 15; break; case 1: t.v_adj = r() & 15; break; case 2: t.on = !t.on; break; default: t.h_adj = r() & 15; t.v_adj = r() & 15; t.on = r() & 1; }
			n++; next = c + 1 + r() % 1600000;
		}
		t.clk = 0; t.eval(); t.clk = 1; t.eval();
		if (c < 1000000) { phs = t.hs; pvs = t.vs; up = v_up = c; last_h = c; continue; }
		if (t.hs && !phs) { line[(c - last_h + 4) / 8]++; last_h = c; lines++; up = c; }
		if (!t.hs && phs) hs[c - up]++;
		if (t.vs && !pvs) { frame[lines - last_line]++; last_line = lines; v_up = c; }
		if (!t.vs && pvs) vs[c - v_up]++;
		phs = t.hs; pvs = t.vs;
	}
	printf("%d changes, %d during a line sync, %d during a frame sync\n", n, in_h, in_v);
	auto show = [](const char *s, std::map<long, long> &m) { printf("%s:", s); for (auto &e : m) printf(" %ld (%ld)", e.first, e.second); puts(""); };
	show("line sync, clocks", hs); show("frame sync, clocks", vs); show("line, dots", line); show("frame, lines", frame);
	bool bad = hs.begin()->first < 238 || hs.rbegin()->first > 245 || vs.begin()->first < 4 * 3072 - 200 || vs.rbegin()->first > 4 * 3072 + 200;
	puts(bad ? "BAD" : "ok"); return bad;
}
