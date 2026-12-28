// Tests rtl/pokey.sv against the formulas of the data sheet: tone periods in all clock modes, the
// high-pass, the length of the noise sequences, the paddle counters. Times in steps of 1.512 MHz.
#include "Vpokey.h"
#include <cstdio>
#include <vector>
#include <cstdlib>
static Vpokey *t; static int bad = 0, n = 0;
static void tick() { t->ce = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static void w(int a, int d) { t->addr = a; t->din = d; t->we = 1; tick(); t->we = 0; }
static int rd(int a) { t->addr = a; t->eval(); return t->dout; }
static void is(const char *what, int m, long a, long b) { n++; if (a != b) { bad++; printf("FAIL %s %d: %ld, not %ld\n", what, m, a, b); } }
static bool on(int v) { return (t->vol >> (4 * v)) & 15; }
static std::vector<long> edges(int v, int k) { std::vector<long> e; bool o = on(v); for (long i = 0; e.size() < k && i < 60000000; i++) { tick(); if (on(v) && !o) e.push_back(i); o = on(v); } return e; }
static long period(int v) { auto e = edges(v, 6); return e.size() < 6 ? -1 : (e[5] - e[2]) / 3; }
static void init() { t->reset = 1; tick(); t->reset = 0; w(15, 0); w(15, 3); for (int i = 0; i < 4; i++) w(2 * i + 1, 0); }
int main() {
	t = new Vpokey; for (int i = 0; i < 8; i++) t->pot[i] = i == 0 ? 0 : i == 7 ? 255 : 20 * i;
	for (int f : {0, 1, 2, 7, 50, 200, 255}) {
		for (int v = 0; v < 4; v++) for (int slow = 0; slow < 2; slow++) { init(); w(8, slow); w(2 * v, f); w(2 * v + 1, 0xAF); w(9, 0); is(slow ? "15 kHz tone" : "64 kHz tone", f, period(v), 2L * (slow ? 114 : 28) * (f + 1)); }
		for (int v = 0; v < 4; v += 2) { init(); w(8, v ? 0x20 : 0x40); w(2 * v, f); w(2 * v + 1, 0xAF); w(9, 0); is("fast tone", f, period(v), 2L * (f + 4)); }
		for (int v = 0; v < 4; v += 2) for (int hi : {0, 3, 20}) {
			init(); w(8, v ? 0x28 : 0x50); w(2 * v, f); w(2 * v + 2, hi); w(2 * v + 3, 0xAF); w(9, 0); is("16 bit, fast", f + 256 * hi, period(v + 1), 2L * (f + 256 * hi + 7));
			init(); w(8, v ? 0x08 : 0x10); w(2 * v, f); w(2 * v + 2, hi); w(2 * v + 3, 0xAF); w(9, 0); is("16 bit, 64 kHz", f + 256 * hi, period(v + 1), 2L * 28 * (f + 256 * hi + 1));
		}
	}
	// noise: the output repeats after (length of the sequence) samples when the sample time shares no factor with it
	struct { int ctl, audctl; long len; } z[] = {{0xCF, 0, 15}, {0x8F, 0x80, 511}, {0x8F, 0, 131071}};
	for (auto &q : z) { init(); w(8, q.audctl | 0x40); w(0, 0); w(1, q.ctl); w(9, 0);      // a sample every 4 steps
		std::vector<bool> s; for (long i = 0; i < 4 * (2 * q.len + 50); i++) { tick(); if (i % 4 == 3) s.push_back(on(0)); }
		auto rep = [&](long p) { for (size_t i = 20; i + p < s.size(); i++) if (s[i] != s[i + p]) return false; return true; };
		is("noise repeats", q.ctl, rep(q.len), 1); long less = q.len == 15 ? 5 : q.len == 511 ? 73 : 0; if (less) is("not earlier", q.ctl, rep(less), 0);
		long c = 0; for (long i = 20; i < 20 + q.len; i++) c += s[i]; is("ones and zeros differ by one", q.ctl, labs(2 * c - q.len), 1); }
	init(); w(1, 0x15); tick(); is("volume only", 0, t->vol & 15, 5);
	init(); { int seen = 0, last = -1; for (int i = 0; i < 400; i++) { tick(); int r = rd(10); seen += r != last; last = r; } is("random runs", 0, seen > 350, 1); } w(15, 0); tick(); { int a = rd(10); for (int i = 0; i < 9; i++) tick(); is("random stands in reset", 0, rd(10), a); }
	init(); w(11, 0); for (int i = 0; i < 114 * 235; i++) tick(); for (int i = 0; i < 8; i++) is("paddle", i, rd(i), i == 0 ? 0 : i == 7 ? 228 : 20 * i);
	is("ALLPOT", 0, rd(8), 0x80); w(11, 0); for (int i = 0; i < 114 * 50; i++) tick(); is("ALLPOT half way", 0, rd(8), 0xF8);
	printf("%d checks, %d failed\n", n, bad); return bad != 0;
}
