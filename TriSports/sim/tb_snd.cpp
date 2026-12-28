// the sound board alone, driven by the commands of a log: tb <rom image> <log> <out raw> <seconds> [<writes> [<microseconds the commands come later>]]. Writes 5 channels at 40 kHz: mix, YM left, YM right, speech, converter
#include "Vsnd_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
using namespace std;
int main(int c, char **v) {
	double s0 = c > 7 ? atof(v[7]) * 40e6 : 0, s1 = c > 8 ? atof(v[8]) * 40e6 : 0;    // the RAM only between these times
	vector<unsigned char> r(0x108000); FILE *f = fopen(v[1], "rb"); fread(r.data(), 1, r.size(), f); fclose(f);
	vector<pair<double,int>> ev; f = fopen(v[2], "r"); char l[200]; double t0, sh = c > 6 ? atof(v[6]) * 1e-6 : 0; int d; while (fgets(l, 200, f)) if (sscanf(l, "%lf S %x", &t0, &d) == 2) ev.push_back({t0 + sh, d}); fclose(f);
	auto *t = new Vsnd_top; auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }; f = fopen(v[3], "wb"); double T = atof(v[4]); FILE *g = c > 5 ? fopen(v[5], "w") : 0;
	t->rst = 1; for (int i = 0; i < 0x28000; i++) { t->ld_we = 1; t->ld_a = i; t->ld_d = r[0xC0000 + i]; clk(); } t->ld_we = 0; for (int i = 0; i < 100; i++) clk(); t->rst = 0;
	size_t e = 0; for (long n = 0; n < (long)(T * 40e6); n++) { while (e < ev.size() && n >= ev[e].first * 40e6) t->ctl = ev[e++].second; t->dummy = n > s0 && n < s1; clk(); if (g && t->w_pia) fprintf(g, "%.6f %04x %02x\n", n / 40e6, t->wa, t->wd); if (n % 1000 == 0) { short s[5] = {(short)t->audio, (short)t->yl, (short)t->yr, (short)t->cvsd, (short)((t->dac - 128) * 256)}; fwrite(s, 2, 5, f); } }
	if (g) fclose(g); fclose(f); printf("%zu commands\n", ev.size()); return 0;
}
