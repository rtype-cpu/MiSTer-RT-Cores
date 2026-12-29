// Checks the shorter picture: every dot once and in order, line and frame
// length, a full vertical sync, and the place of the picture's middle after the line sync.
#include "Vshort_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <set>
#include <vector>
int main(int argc, char **argv) {
	int bad = 0, runs = 0;
	int first_on = argc > 1 ? atoi(argv[1]) : 0, last_on = argc > 1 ? first_on : 1;
	if (first_on > 1) last_on = -1;   // 2: only the random changes
	for (int on = first_on; on <= last_on; on++) for (int ha = 0; ha < 16; ha++) for (int va = 0; va < 16; va++) {
		Vshort_top t; t.on = on; t.h_adj = ha; t.v_adj = va;
		long hs_t = 0, vs_t = 0, first = 0; int phs = 0, pvs = 0, n = 0, rows = 0, frames = 0, errors = 0, row = -1, inside = 0;
		std::set<long> line, frame, width, middle, hs_len, vs_len;
		for (long c = 0; c < 2560L * 262 * 4; c++) {
			t.clk = 0; t.eval();
			struct { bool ce, hs, vs, hb, vb; unsigned rgb; } o = {(bool)t.ce, (bool)t.hs, (bool)t.vs, (bool)t.hb, (bool)t.vb, t.rgb};   // before the edge, as the MiSTer does
			t.clk = 1; t.eval();
			if (!o.ce) continue;
			bool ok = frames >= 2;
			if (o.hs && !phs) { if (ok) line.insert(c - hs_t); hs_t = c; }
			if (!o.hs && phs && ok) hs_len.insert(c - hs_t);
			if (o.vs && !pvs) { if (ok) { frame.insert(c - vs_t); if (rows != 240) errors++; } vs_t = c; frames++; rows = 0; }
			if (!o.vs && pvs && ok) vs_len.insert(c - vs_t);
			if (ok && (o.vs || o.hs) && !o.hb && !o.vb) inside++;
			phs = o.hs; pvs = o.vs;
			if (!o.hb && !o.vb) {
				int h = o.rgb & 511, v = o.rgb >> 9 & 511;
				if (n == 0) { first = c; row = v; if (ok) { if (h != 0) errors++; } }
				if (ok && (h != n || v != row || (o.rgb >> 18) != 0x2A)) errors++;
				if (++n == 256) { if (ok) { width.insert(c - first); middle.insert((first + c) / 2 - hs_t); } }
			} else { if (n && n != 256 && ok) errors++; if (n) rows++; n = 0; }
		}
		bool good = !errors && !inside && line.size() == 1 && *line.begin() == 2560 && frame.size() == 1 && *frame.begin() == 2560 * 262 && width.size() == 1 && middle.size() == 1 && hs_len.size() == 1 && vs_len.size() == 1 && *vs_len.begin() == 3 * 2560;
		runs++; if (!good) bad++;
		if (!good || va == 0) printf("short %d H %2d V %2d: errors %d, dots during a sync %d, line %ld frame %ld width %ld middle %ld sync %ld %s\n", on, ha, va, errors, inside, *line.begin(), *frame.begin(), *width.begin(), *middle.begin(), *hs_len.begin(), good ? "ok" : "BAD");
	}
	// new values at random moments: every pulse stays whole, one picture sync per picture
	Vshort_top t; srand(1); long hs_t = 0, vs_t = 0, changes = 0, lines = 0, frames = 0, odd = 0; bool phs = 0, pvs = 0; std::set<long> hs_len, vs_len, gap, frame;
	t.on = 0; t.h_adj = 0; t.v_adj = 0;
	for (long c = 0; c < 2560L * 262 * 1000; c++) {
		if (rand() % 100000 == 0) { t.h_adj = rand() & 15; t.v_adj = rand() & 15; t.on = rand() >> 5 & 1; changes++; }
		t.clk = 0; t.eval(); bool ce = t.ce, hs = t.hs, vs = t.vs; t.clk = 1; t.eval();
		if (!ce) continue;
		bool ok = c > 2560L * 262 * 2;
		if (hs && !phs) { if (ok) { gap.insert(c - hs_t); lines++; if (c - hs_t != 2560) odd++; } hs_t = c; }
		if (!hs && phs && ok) hs_len.insert(c - hs_t);
		if (vs && !pvs) { if (ok) { frame.insert((c - vs_t + 1280) / 2560); frames++; } vs_t = c; }
		if (!vs && pvs && ok) vs_len.insert((c - vs_t + 1280) / 2560);
		phs = hs; pvs = vs;
	}
	bool whole = *hs_len.begin() >= 24 * 8 - 7 && *hs_len.rbegin() <= 24 * 8 + 7 && vs_len.size() == 1 && *vs_len.begin() == 3 && *gap.begin() > 2000 && *gap.rbegin() < 3200 && *frame.begin() >= 262 - 15 && *frame.rbegin() <= 262 + 15;
	printf("random changes %ld: %ld lines (%ld of another length, %ld to %ld clocks), line sync %ld to %ld clocks, %ld pictures of %ld to %ld lines, picture sync %ld to %ld lines: %s\n", changes, lines, odd, *gap.begin(), *gap.rbegin(), *hs_len.begin(), *hs_len.rbegin(), frames, *frame.begin(), *frame.rbegin(), *vs_len.begin(), *vs_len.rbegin(), whole ? "ok" : "BAD");
	bad += !whole;
	printf("%d settings, %d bad\n", runs, bad); return bad != 0;
}
