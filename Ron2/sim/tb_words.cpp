// The sound part alone: each of the four words, asked for as the program does it, its length and its likeness to the ROM
#include "Vron2_sound.h"
#include "Vron2_sound___024root.h"
#include <cmath>
#include <cstdio>
#include <vector>
int main(int c, char **v) {
	auto *t = new Vron2_sound; auto *r = t->rootp; std::vector<unsigned char> rom(0x8220); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	auto tick = [&] { bool s = t->snd_step; t->clk = t->snd_clk = 0; t->eval(); t->clk = 1; t->snd_clk = s; t->eval(); };
	t->reset = 1; t->cmd = 0; for (int i = 0; i < 0x1800; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[0x5000 + i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 100; i++) tick(); t->reset = 0;
	const int P[5] = {0, 0x6b, 0x99, 0xd0, 0x100}; const double CLK = 15468480; int bad = 0;
	for (int w = 0; w < 4; w++) {
		t->cmd = 0x80; for (int i = 0; i < CLK / 10; i++) tick(); t->cmd = 0xC0 | w;
		long wait = 0, len = 0, bits = 0, wrong = 0; int first = -1, last = -1; bool on = false; const unsigned char *b = &rom[0x5800];
		int old = -1;
		for (long i = 0; i < CLK * 2; i++) {
			tick(); bool k = r->ron2_sound__DOT__talk; if (k && !on) { on = true; first = r->ron2_sound__DOT__first; last = r->ron2_sound__DOT__last; old = r->ron2_sound__DOT__pos; }
			if (!on) wait++; else if (k) len++;
			if (on && (int)r->ron2_sound__DOT__pos != old) { if (r->ron2_sound__DOT__dbit != (b[old >> 3] >> (7 - (old & 7)) & 1)) wrong++; bits++; old = r->ron2_sound__DOT__pos; }
			if (on && !k) break;
			if (i > CLK / 10) t->cmd = 0x80 | w;
		}
		bool ok = first == P[w] && last == (P[w + 1] & 255) && !wrong && bits == (P[w + 1] - P[w]) * 128; bad += !ok;
		printf("word %d: starts after %.1f ms, pages %02x to %02x, %.3f s, %ld bits, %ld unlike the ROM %s\n", w + 1, wait * 1000 / CLK, first, last, len / CLK, bits, wrong, ok ? "ok" : "WRONG");
	}
	return bad;
}
