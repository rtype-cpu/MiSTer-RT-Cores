// snd_tb <MAME log> <seconds> <out> [ay: only the AY is right, faster] : 48 kHz, three 16 bit channels per sample: AY, MSM5232, DAC (raw values of the core)
#include "Vsnd_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
struct W { long t; int a, d; };
int main(int argc, char **argv) {
	auto *t = new Vsnd_top; std::vector<W> w; char l[256]; FILE *f = fopen(argv[1], "r");
	while (fgets(l, 256, f)) { long x; char k[32]; int a, d; if (sscanf(l, "%ld %31s %x %x", &x, k, &a, &d) == 4 && !strcmp(k, "snd")) w.push_back({x, a, d}); }
	fclose(f); FILE *o = fopen(argv[3], "wb"); double sec = atof(argv[2]);
	auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; for (int i = 0; i < 200; i++) { t->ce = i % 16 == 0; clk(); } t->reset = 0;
	size_t p = 0; int reg = 0, dac = 128; long n = 0; int ph = 0; double sa = 0, sm = 0; int c = 0;
	for (long tick = 0; tick < sec * 2e6; tick++) {
		while (p < w.size() && w[p].t <= tick * 4) {
			int a = w[p].a, d = w[p].d; p++; t->a = a & 15; t->din = d;
			if (a == 0xc802) reg = d & 15;
			else if (a == 0xc803) { t->a = reg; t->we_ay = 1; t->ce = 0; clk(); clk(); t->we_ay = 0; clk(); }
			else if ((a & 0xff00) == 0xc900) { t->we_msm = 1; t->ce = 0; clk(); t->we_msm = 0; }
			else if (a == 0xd600) dac = d;
		}
		t->ce = 1; clk(); t->ce = 0; int m = argc > 4 ? 7 : (++ph & 15) == 0 ? 72 : 10; for (int i = 0; i < m; i++) clk();
		sa += t->ay; sm += (short)t->msm; c++;
		if (tick * 48000L / 2000000L > n) { short v[3] = {(short)(sa / c * 16), (short)(sm / c), (short)((dac - 128) * 64)}; fwrite(v, 2, 3, o); n++; sa = sm = c = 0; }
	}
	fclose(o); return 0;
}
