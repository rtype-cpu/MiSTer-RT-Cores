// Only the sound part. tb_snd list|- out.pcm seconds; list: MAME log lines "cycle W 00f8 xx" (1.0065 MHz); "-": every sound by itself, 1.5 s each
#include "Vfgoal_sound.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <vector>
struct E { long t; int a, d; };
int main(int c, char **v) {
	std::vector<E> e; double secs = atof(v[3]);
	if (strcmp(v[1], "-")) { FILE *f = fopen(v[1], "r"); char l[200], k; long t; int a, d; while (fgets(l, 200, f)) if (sscanf(l, "%ld %c %x %x", &t, &k, &a, &d) == 4 && k == 'W' && a >= 0xf8 && a < 0x100) e.push_back({t * 10, a, d}); }
	else { long t = 10065000; auto put = [&](int a, int on, int off) { e.push_back({t, a, on}); e.push_back({t + 10065000, a, off}); t += 15097500; };
		e.push_back({100, 0xfc, 8}); for (int b = 1; b < 8; b++) put(0xf8, 1 << b, 0); put(0xfc, 0x28, 8); put(0xfc, 0x18, 8); put(0xfc, 0x0a, 8); secs = t / 10065000. + 1.5; }
	auto *t = new Vfgoal_sound; t->ce10 = 1; t->reset = 1; auto ck = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }; for (int i = 0; i < 300; i++) ck(); t->reset = 0;
	FILE *o = fopen(v[2], "wb"); size_t p = 0; double acc = 0; long tot = secs * 10.065e6;
	for (long n = 0; n < tot; n++) { while (p < e.size() && e[p].t <= n) { if (e[p].a < 0xfc) t->snd1 = e[p].d; else t->snd2 = e[p].d & 63; p++; }
		if (n % 640 == 0) t->v = (n / 640) % 262; ck(); if ((acc += 48000 / 10.065e6) >= 1) { acc -= 1; int16_t s = t->audio; fwrite(&s, 2, 1, o); } }
	fclose(o); return 0;
}
