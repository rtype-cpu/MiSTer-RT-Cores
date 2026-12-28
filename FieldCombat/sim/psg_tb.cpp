// Only the three sound chips, fed with the writes of a log: psg <x.log> <out.s16> [point]
// Every sample is the mean of all chip clocks in it (as after a low pass), or with "point" the last one.
#include "Vpsg.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
int main(int argc, char **argv)
{
	auto *t = new Vpsg; FILE *f = fopen(argv[1], "r"), *o = fopen(argv[2], "wb"); bool point = argc > 3; char l[200], k[16]; long T, clk = 0; unsigned a, d;
	double at = 0, step = 1664.0 / 48; double sum = 0; long n = 0;
	auto tick = [&](bool ce) { t->ce = ce; t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->cs = 0; for (int i = 0; i < 40; i++) tick(1); t->reset = 0;
	auto chip = [&]() { tick(1); for (int i = 0; i < 7; i++) tick(0); clk++; sum += t->audio; n++; if (clk >= at) { at += step; short x = point ? (int)t->audio : (int)(sum / n); fwrite(&x, 2, 1, o); sum = n = 0; } };
	while (fgets(l, 200, f)) { if (sscanf(l, "%ld %15s %x %x", &T, k, &a, &d) != 4 || strcmp(k, "ay")) continue;
		while (clk < T / 12) chip();
		t->cs = 1 << ((a >> 13) - 4); t->a = a & 3; t->din = d; tick(0); t->cs = 0; tick(0); }
	fclose(o);
}
