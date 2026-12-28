// emu_tb rom.bin seed lf resets : loads the ROMs as MiSTer does, runs, then resets of random length at random moments (menu, button, RESET), some while the game is stopped.
// Every word that the picture part takes from the SDRAM is compared with the ROM image.
#include "Vemu_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
int main(int c, char **v) {
	auto *t = new Vemu_top; std::mt19937 g(atoi(v[2])); auto rnd = [&](long a, long b) { return a + (long)(g() % (unsigned long)(b - a)); }; int lf = atoi(v[3]), n = atoi(v[4]); const long F = 801720;
	std::vector<unsigned char> rom(0x78000); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long clk = 0, words = 0, wrong = 0, unwanted = 0, inreset = 0, still = 0, moved = 0, hs_bad = 0, vs_bad = 0, hr = 0, vr = 0, hf = 0; unsigned long long h[8] = {0}; int since = 99; bool ph = 0, pv = 0, chk = false; bool dark = true; long lit = 0;
	auto tick = [&]() { bool ce = t->ce; t->clk = 1; t->eval(); t->clk = 0; t->eval(); clk++;
		if (chk && t->d_gok) { bool used = t->d_tile || (t->d_spr && t->d_st9); if (used) { const unsigned char *p = &rom[0x18000 + 4 * t->d_want]; unsigned w = p[0] | p[1] << 8 | p[2] << 16 | (unsigned)p[3] << 24; words++; if (w != t->d_gq) { if (wrong++ < 5) printf("wrong word at %ld: %05x %08x not %08x\n", clk, t->d_want, t->d_gq, w); } if (t->d_reset) inreset++; } else unwanted++; }
		unsigned long long o = (unsigned long long)t->rgb << 3 | t->hs << 2 | t->vs << 1 | t->de; for (int i = 7; i; i--) h[i] = h[i - 1]; h[0] = o; if (ce) since = 0; else since++; if (t->rgb) lit++;
		if (since == 3 && chk) { bool ok = true; for (int k = 0; k < 7; k++) ok &= h[k] == h[0]; (ok ? still : moved)++; }
		if (t->hs && !ph) { if (chk && hr && clk - hr != 3060) hs_bad++; hr = clk; } if (!t->hs && ph && chk && clk - hr != 224) hs_bad++;
		if (t->vs && !pv) { if (chk && vr && clk - vr != F) vs_bad++; vr = clk; } if (!t->vs && pv && chk && clk - vr != 9180) vs_bad++; ph = t->hs; pv = t->vs; };
	t->locked = 0; t->joy0 = 0; for (int i = 0; i < 50; i++) tick(); t->locked = 1;
	auto wr = [&](int idx, long a, int d) { t->dl = 1; t->idx = idx; while (t->waitq) tick(); t->adr = a; t->dat = d; t->wr = 1; tick(); t->wr = 0; tick(); tick(); };
	wr(1, 0, lf); t->dl = 0; for (int i = 0; i < 20; i++) tick();
	for (size_t i = 0; i < rom.size(); i++) wr(0, i, rom[i]); while (t->waitq) tick(); t->dl = 0; for (int i = 0; i < 100; i++) tick();
	wr(254, 0, lf ? 0xDA : 0xFA); wr(254, 1, lf ? 0xF5 : 0xFF); t->dl = 0; chk = true;
	auto run = [&](long k) { for (long i = 0; i < k; i++) tick(); };
	run(F * 200); printf("before the resets: %ld words, %ld wrong, lit dots clocks %ld\n", words, wrong, lit); fflush(stdout);
	for (int i = 0; i < n; i++) {
		if (i % 5 == 4) t->osd = 1;
		int k = rnd(0, 3); long len = i % 4 == 0 ? rnd(1, 40) : i % 4 == 1 ? rnd(40, 4000) : rnd(4000, F * 2);
		if (k == 0) t->RESET = 1; else if (k == 1) t->buttons = 2; else t->status[0] |= 1;
		run(len); t->RESET = 0; t->buttons = 0; t->status[0] &= ~1u; if (i % 5 == 4) { run(rnd(1, F)); t->osd = 0; }
		run(i % 25 == 24 ? F * 130 : rnd(1, F * 2));
	}
	printf("%d resets: %ld words used, %ld of them while in reset, %ld WRONG; %ld words that came for nobody and were left out; SDRAM rule faults %d\n", n, words, inreset, wrong, unwanted, t->d_bad);
	printf("picture steady around the pixel clock: %ld of %ld; sync faults: line %ld, picture %ld; %.0f pictures\n", still, still + moved, hs_bad, vs_bad, (double)clk / F); return 0;
}
