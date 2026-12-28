// Resets at random moments, with random delays of the memory chip.
//   resets rom.bin n seed dmax
// The ROMs go through the loader. Odd trials are reset again during the start-up, even ones later (list, title, demo).
// After each the TOP 10 list has to come up, dot for dot as after the first start. All memories are compared with the ROMs.
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <random>
#define G(x) r->top__DOT__game__DOT__##x
typedef unsigned long long u64;
int main(int argc, char **argv) {
	std::vector<unsigned char> rom(0x114400); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	int n = atoi(argv[2]); std::mt19937 rnd(atoi(argv[3])); auto *t = new Vtop; auto *r = t->rootp;
	auto R = [&](long m) { return long(rnd() % (unsigned long)m); };
	t->dsw1 = t->dsw2 = t->p1 = t->p2 = t->sys = 0xff; t->coin = 0xfc; t->dmax = atoi(argv[4]); t->reset = 1;
	long clk = 0, frame = 0, reads = 0, badreads = 0; unsigned addr = 0; bool loaded = 0; u64 h = 1469598103934665603ull, pic = 0; bool end = 0;
	auto tick = [&]() {
		bool ce = t->ce_pix, le = ce && t->g_line_end; int v = t->g_v; t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++; end = 0;
		if (t->o_ack) addr = t->o_addr & ~1u;
		if (loaded && t->o_ok) { reads++; if (memcmp(&rom[addr * 2], &t->o_q, 4)) badreads++; }
		if (ce && !t->hblank && !t->vblank) h = (h ^ t->rgb) * 1099511628211ull;
		if (le && v == 239) { pic = h; h = 1469598103934665603ull; frame++; end = 1; } };
	auto frames = [&](long k) { for (long e = frame + k; frame < e;) tick(); };
	while (!t->ready) tick();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_addr = i; t->rom_data = rom[i]; t->rom_wr = 1; tick(); t->rom_wr = 0; tick(); while (t->rom_wait) tick(); for (long k = R(4); k; k--) tick(); }
	loaded = 1;
	auto check = [&]() { long b = 0; auto &m = r->top__DOT__chip__DOT__mem;
		for (int i = 0; i < 0xD0000; i++) b += rom[i] != ((m[i / 2] >> (i & 1) * 8) & 255);
		for (int i = 0; i < 0x18000; i++) b += rom[0xF0000 + i] != G(prg__DOT__mem)[i];
		for (int i = 0; i < 0x8000; i++) b += rom[0x108000 + i] != G(sound__DOT__rom1__DOT__mem)[i];
		for (int i = 0; i < 0x2000; i++) b += rom[0x110000 + i] != G(sound__DOT__rom0__DOT__mem)[i];
		for (int i = 0; i < 0x20000; i++) b += rom[0xD0000 + i] != (i & 1 ? G(video__DOT__obj1__DOT__mem)[i / 2] : G(video__DOT__obj0__DOT__mem)[i / 2]);
		for (int i = 0; i < 0x2000; i++) b += rom[0x112000 + i] != (i & 1 ? G(video__DOT__chr1__DOT__mem)[i / 2] : G(video__DOT__chr0__DOT__mem)[i / 2]);
		for (int i = 0; i < 0x100; i++) { b += (rom[0x114000 + i] & 127) != G(video__DOT__clut_tx__DOT__mem)[i]; b += (rom[0x114100 + i] & 127) != G(video__DOT__clut_bg__DOT__mem)[i];
			b += (rom[0x114200 + i] & 127) != G(video__DOT__clut_fg__DOT__mem)[i]; b += (rom[0x114300 + i] & 127) != G(video__DOT__clut_ob__DOT__mem)[i]; }
		return b; };
	auto text = [&]() { u64 x = 5; for (int i = 0; i < 2048; i++) x = x * 1000003 + G(video__DOT__txtram__DOT__mem)[i]; return x; };
	auto reset = [&]() { t->reset = 1; for (long k = 1 + (R(2) ? R(8) : R(1000000)); k; k--) tick(); t->reset = 0; };
	for (long k = R(800000); k; k--) tick();
	t->reset = 0; frames(200); u64 P = pic, X = text(); frames(4); bool steady = P == pic && X == text();
	printf("first start: list steady %d, bytes different from the ROMs %ld of %zu\n", steady, check(), rom.size()); fflush(stdout);
	int up = 0, early = 0, late = 0; long lo = 999, hi = 0, bytes = 0;
	for (int i = 0; i < n; i++) {
		long a = i & 1 ? 0 : R(250), b = i & 1 ? R(90 * 800000L) : 0;
		if (i & 1) { reset(); for (long k = b; k; k--) tick(); early++; } else { frames(a); for (long k = R(800000); k; k--) tick(); late++; }
		reset(); long f0 = frame; int since = 0; while (frame < f0 + 260 && !since) { tick(); if (end && frame > f0 + 2 && pic == P && text() == X && G(ram__DOT__mem)[0x356] == 0) since = frame - f0; }
		// the old list can still be on the screen: it has to be there after the program has built it again
		if (since && since < 60) { since = 0; while (frame < f0 + 260 && !since) { tick(); if (end && frame > f0 + 90 && pic == P && text() == X) since = frame - f0; } }
		long c = check(); bytes += c; if (since) { up++; if (since < lo) lo = since; if (since > hi) hi = since; }
		printf("%d %s: %s after %d pictures, bytes different %ld\n", i, i & 1 ? "during start-up" : "later", since ? "up" : "NOT UP", since, c); fflush(stdout);
	}
	printf("SUM resets %d (%d during start-up, %d later), came up %d, after %ld to %ld pictures, bytes different from the ROMs %ld; reads of the memory chip %ld, wrong %ld; memory chip errors %d\n",
		n, early, late, up, lo, hi, bytes, reads, badreads, (int)r->top__DOT__chip__DOT__bad);
}
