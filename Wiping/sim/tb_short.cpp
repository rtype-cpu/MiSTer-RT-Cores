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
	for (int on = first_on; on <= last_on; on++) for (int ha = 0; ha < 16; ha++) for (int va = 0; va < 16; va++) {
		if (ha % 5 && va % 5) continue;
		Vshort_top t; t.on = on; t.h_adj = ha; t.v_adj = va;
		long hs_t = 0, vs_t = 0, first = 0; int phs = 0, pvs = 0, n = 0, rows = 0, frames = 0, errors = 0, row = -1;
		std::set<long> line, frame, width, middle, hs_len, vs_len;
		for (long c = 0; c < 3072L * 264 * 4; c++) {
			t.clk = 0; t.eval(); t.clk = 1; t.eval();
			if (!t.ce) continue;
			bool ok = frames >= 2;
			if (t.hs && !phs) { if (ok) line.insert(c - hs_t); hs_t = c; }
			if (!t.hs && phs && ok) hs_len.insert(c - hs_t);
			if (t.vs && !pvs) { if (ok) { frame.insert(c - vs_t); if (rows != 224) errors++; } vs_t = c; frames++; rows = 0; }
			if (!t.vs && pvs && ok) vs_len.insert(c - vs_t);
			phs = t.hs; pvs = t.vs;
			if (!t.hb && !t.vb) {
				int h = t.rgb & 511, v = t.rgb >> 9 & 511;
				if (n == 0) { first = c; row = v; if (ok) { if (h != 0) errors++; } }
				if (ok && (h != n || v != row || (t.rgb >> 18) != 0x2A)) errors++;
				if (++n == 288) { if (ok) { width.insert(c - first); middle.insert((first + c) / 2 - hs_t); } }
			} else { if (n && n != 288 && ok) errors++; if (n) rows++; n = 0; }
		}
		bool good = !errors && line.size() == 1 && *line.begin() == 3072 && frame.size() == 1 && *frame.begin() == 3072 * 264 && width.size() == 1 && middle.size() == 1 && hs_len.size() == 1 && vs_len.size() == 1 && *vs_len.begin() == 4 * 3072;
		runs++; if (!good) bad++;
		if (!good || va == 0) printf("short %d H %2d V %2d: errors %d line %ld frame %ld width %ld middle %ld sync %ld %s\n", on, ha, va, errors, *line.begin(), *frame.begin(), *width.begin(), *middle.begin(), *hs_len.begin(), good ? "ok" : "BAD");
	}
	printf("%d settings, %d bad\n", runs, bad); return bad != 0;
}
