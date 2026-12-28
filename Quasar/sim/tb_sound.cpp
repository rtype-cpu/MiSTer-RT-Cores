// The sound board alone, fed with MAME's list of commands (GXSOUND): compares the DAC and writes the sound.
//   tbs <rom> <list> <seconds> [out.wav] [no 555: 1]
#include "Vsound.h"
#include "Vsound___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <cstdint>
struct ev { long long t; int k, d; };
int main(int c, char **v) {
	static unsigned char rom[0x8800]; FILE *f = fopen(v[1], "rb"); if (!f || fread(rom, 1, sizeof rom, f) != sizeof rom) return 1; fclose(f);
	std::vector<ev> cmd, dac; f = fopen(v[2], "r"); long long t; int k, d; while (fscanf(f, "%lld %d %x", &t, &k, &d) == 3) (k ? dac : cmd).push_back({t, k, d}); fclose(f);
	double secs = atof(v[3]); auto s = new Vsound; auto r = s->rootp; int mask = c > 5 && atoi(v[5]) ? 0xf : 0x1f;
	auto clk = [&] { s->clk = !s->clk; s->eval(); };
	s->sw = getenv("SW") ? strtol(getenv("SW"), 0, 16) : 0xb; s->reset = 1; for (int i = 0; i < 2048; i++) { s->rom_wr = 1; s->rom_addr = i; s->rom_data = rom[0x8000 + i]; clk(); } s->rom_wr = 0; clk(); s->reset = 0;
	size_t ic = 0, id = 0; int last = 0xff, mlast = 0xff; long n = 0, bad = 0, seen = 0; double maxd = 0, mind = 1e9; std::vector<int16_t> w; double ws = 0;
	std::vector<ev> md; for (auto &e : dac) if (e.d != mlast) { md.push_back(e); mlast = e.d; }     // changes only
	for (; n < secs * 57272727; n++) {
		double ns = n / 0.05727272727;
		while (ic < cmd.size() && cmd[ic].t <= ns) s->cmd = cmd[ic++].d & mask;
		clk();
		int p = r->sound__DOT__cpu__DOT__p1;
		if (p != last) { last = p; if (id < md.size()) { double dt = ns - md[id].t; if (p != md[id].d) { if (bad++ < 5) printf("change %zu at %.6f s: %02x, MAME %02x at %.6f s\n", id, ns / 1e9, p, md[id].d, md[id].t / 1e9); } else { if (dt > maxd) maxd = dt; if (dt < mind) mind = dt; } } id++; seen++; }
		if (n / 57272727. * 48000 >= ws) { w.push_back((int16_t)s->audio); ws++; }
	}
	size_t due = 0; while (due < md.size() && md[due].t < secs * 1e9) due++;
	printf("%.0f s: %zu commands; DAC changes %ld, MAME %zu; %ld different; time difference %.1f to %.1f us\n", secs, ic, seen, due, bad, mind / 1e3, maxd / 1e3);
	if (c > 4) { FILE *o = fopen(v[4], "wb"); uint32_t b = w.size() * 2, x; auto u = [&](uint32_t q, int l) { fwrite(&q, 1, l, o); }; fwrite("RIFF", 1, 4, o); u(b + 36, 4); fwrite("WAVEfmt ", 1, 8, o); u(16, 4); u(1, 2); u(1, 2); u(48000, 4); u(96000, 4); u(2, 2); u(16, 2); fwrite("data", 1, 4, o); u(b, 4); fwrite(w.data(), 1, b, o); fclose(o); }
}
