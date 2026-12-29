// The sound board alone, fed with the commands that a run of MAME or the core has in its log.
//   tb_sound rom.bin log frames out_prefix
#include "Vsound_top.h"
#include "Vsound_top___024root.h"
#include <cstdio>
#include <cstring>
#include <vector>
int main(int argc, char **argv) {
	std::vector<unsigned char> rom(0x168000); FILE *f = fopen(argv[1], "rb"); if (fread(rom.data(), 1, rom.size(), f) != rom.size()) return 1; fclose(f);
	const double K = 14318180.0 / 55296000.0; struct E { long t; int k, v; }; std::vector<E> ev; char l[200], n[20]; long t0; unsigned a, v; int old = 0;
	f = fopen(argv[2], "r"); while (fgets(l, 200, f)) if (sscanf(l, "%ld %19s %x %x", &t0, n, &a, &v) == 4) {
		if (!strcmp(n, "latch")) ev.push_back({(long)(t0 * K), 0, (int)v}); if (!strcmp(n, "ctrl")) { if ((v & 0x800) && !(old & 0x800)) ev.push_back({(long)(t0 * K), 1, 0}); old = v; } }
	fclose(f); auto *t = new Vsound_top; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int i = 0; i < 524288; i++) t->rootp->sound_top__DOT__rom[i] = rom[0xE8000 + i];
	t->reset = 1; for (int i = 0; i < 32768; i++) { t->prg_wr = 1; t->prg_addr = i; t->prg_data = rom[0xE0000 + i]; tick(); } t->prg_wr = 0; for (int i = 0; i < 3000; i++) tick(); t->reset = 0;
	std::string p = argv[4]; FILE *lg = fopen((p + ".log").c_str(), "w"), *au = fopen((p + ".s16").c_str(), "wb"); size_t e = 0; long an = 0, N = atol(argv[3]) * 912384 * K;
	for (long c = 0; c < N; c++) {
		t->latch_wr = t->irq_set = 0; if (e < ev.size() && ev[e].t <= c) { if (ev[e].k) t->irq_set = 1; else { t->latch_wr = 1; t->latch_d = ev[e].v; } e++; }
		tick();
		if (t->wr) { int a = t->a; const char *n = (a >> 8) == 0x98 ? "scc" : (a >> 12) == 10 ? "ym" : (a >> 12) == 11 ? "pcm" : (a >> 12) == 12 ? "bank" : 0; if (n) fprintf(lg, "%ld %s %05x %x\n", (long)(c / K), n, a, t->d); }
		if (c * 48000 / 14318180 >= an) { an++; short x = t->audio; fwrite(&x, 2, 1, au); }
	}
	fclose(lg); fclose(au); printf("%zu commands\n", ev.size());
}
