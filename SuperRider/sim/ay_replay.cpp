// ay_replay <writes.log> <out.s16> <seconds>: plays the writes of a run into the sound chips alone, 4 clocks
// for each of their 1.536 MHz (jt49 needs clocks in between)
#include "Vay_replay.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
int main(int argc, char **argv) {
	struct W { long t; int c, r, v; }; std::vector<W> w; char l[200], k[40]; double t; unsigned v, r; int c;
	FILE *f = fopen(argv[1], "r"); while (fgets(l, sizeof l, f)) if (sscanf(l, "%lf %39s %x", &t, k, &v) == 3 && sscanf(k, "ay%d_%X", &c, &r) == 2) w.push_back({long(t * 6.144e6), c, int(r), int(v)});
	FILE *o = fopen(argv[2], "wb"); Vay_replay d; size_t i = 0; int st = 0; long end = long(atof(argv[3]) * 6.144e6);
	d.rst_n = 0; d.bdir = d.bc1 = 0;
	for (long n = -400; n < end; n++) {
		if (n == 0) d.rst_n = 1;
		d.bdir = d.bc1 = 0;
		if (st) { st = 0; d.bdir = 1 << w[i].c; d.din = w[i].v; i++; }
		else if (i < w.size() && n >= w[i].t && n > 0) { st = 1; d.bdir = d.bc1 = 1 << w[i].c; d.din = w[i].r; }
		d.cen = (n & 3) == 0; d.clk = 0; d.eval(); d.clk = 1; d.eval();
		if (n >= 0 && n % 128 == 0) { short s = short(d.audio); fwrite(&s, 2, 1, o); }
	}
	fclose(o); printf("%zu writes played\n", i); d.final();
}
