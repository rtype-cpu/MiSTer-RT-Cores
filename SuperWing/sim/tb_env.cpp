// The 16 envelope shapes of the sound chip: 16 levels of 16 x period clocks each, whenever register 13 is written
#include "Vchips_top.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main() {
	auto *t = new Vchips_top; long bad = 0, n = 0; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto wr = [&](int a, int d) { t->din = a; t->bdir = 1; t->bc1 = 1; tick(); t->bc1 = 0; t->bdir = 0; tick(); t->din = d; t->bdir = 1; tick(); t->bdir = 0; };
	t->rst_n = 0; t->bdir = t->bc1 = 0; for (int i = 0; i < 50; i++) tick(); t->rst_n = 1; tick();
	wr(7, 0x3f); wr(9, 0); wr(10, 0); int lev[16]; for (int i = 0; i < 16; i++) { wr(8, i); for (int k = 0; k < 200; k++) tick(); lev[i] = t->sound; }
	for (int i = 1; i < 16; i++) { n++; if (lev[i] <= lev[i - 1]) { bad++; printf("level %d not louder\n", i); } }
	srand(1); wr(8, 0x10); long first = 0, late = 0;
	for (int sh = 0; sh < 16; sh++) for (int go = 0; go < 24; go++) {
		int ep = go % 3 == 0 ? 3 : go % 3 == 1 ? 7 : 20; long T = 16 * ep; wr(11, ep); wr(12, 0); for (int k = rand() % 3000; k > 0; k--) tick(); wr(13, sh);
		std::vector<int> s; for (long k = 0; k < 80 * T + 100; k++) { s.push_back(t->sound); tick(); }
		auto want = [&](int st) { int cyc = st / 16, x = st % 16; bool C = sh & 8, A = sh & 4, L = sh & 2, H = sh & 1; if (!C) return cyc ? 0 : A ? x : 15 - x; if (H && cyc) return (A != L) ? 15 : 0; bool up = A; if (L && (cyc & 1)) up = !up; return up ? x : 15 - x; };
		// a delay of a few clocks up to the output is allowed, but the same for all steps
		int ok = -1; for (int d = 0; d < 40 && ok < 0; d++) { bool g = true; for (long k = 0; k < 80 * T && g; k++) g = s[k + d] == lev[want(k / T)]; if (g) ok = d; }
		n++; if (ok < 0) { bad++; if (bad < 10) printf("shape %d period %d wrong\n", sh, ep); } else { if (!first) first = ok + 1; if (ok + 1 != first) late++; }
	}
	printf("envelope: %ld checks, %ld wrong; delay to the output %ld clocks, another delay %ld times\n", n, bad, first - 1, late); return bad != 0;
}
