// The sound alone, switched as in a log of writes to C000 ("picture value", 60 pictures a second): snd_log <log> <seconds> <out.s16>. 32 MHz
#include "Vsound.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c, char **a)
{
	auto *t = new Vsound; std::vector<std::pair<long, int>> e; FILE *f = fopen(a[1], "r"), *o = fopen(a[3], "wb"); long n; int d;
	while (fscanf(f, "%ld %x\n", &n, &d) == 2) e.push_back({n * 32000000 / 60, d});
	size_t p = 0; double acc = 0; long lim = 0; const long end = atol(a[2]) * 32000000; t->reset = 1; t->halt = 0;
	for (long i = 0; i < end; i++) {
		if (i == 100) t->reset = 0;
		while (p < e.size() && e[p].first <= i) t->gate = e[p++].second & 15;
		t->ce_pix = (i & 7) == 7; t->line_in = (i & 2047) == 2047; t->v = i >> 11;
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		acc += 0.0015; if (acc >= 1) { acc -= 1; short s = t->audio; lim += s == 32767 || s == -32768; fwrite(&s, 2, 1, o); }
	}
	printf("%s: %zu writes, %ld samples at the limit\n", a[1], e.size(), lim); fclose(o);
}
