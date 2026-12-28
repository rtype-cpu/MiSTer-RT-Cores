// Pause and picture position, the core as built.
//   tbp run <rom> <screens> <play file or -> <log> <seed, 0 = no pause> [fast] [short picture]
//       Writes a checksum of every 4096 bus accesses (kind, address, data, place in the picture) and of the values
//       of the sound converter. The logs of a game with and without pauses have to be equal.
//   tbp pos <part> <parts>
//       Every H and V Position with both screen rates, with and without the shorter picture and turned: one full sync
//       per line and screen, and the whole picture outside of the syncs.
#include "Vquasar_board.h"
#include "Vquasar_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <random>
#include <vector>
#define S(n) r->quasar_board__DOT__##n
struct ev { int a, b, port, mask; };
static Vquasar_board *t; static Vquasar_board___024root *r;
static void clk() { t->clk = !t->clk; t->eval(); }   // rtl1 works on both edges

static int pos(int part, int parts) {
	int bad = 0, done = 0; t->reset = 1; for (int i = 0; i < 100; i++) clk();
	for (int k = 0; k < 2048; k++) {
		if (k % parts != part) continue;
		int fast = k >> 8 & 1, sh = k >> 9 & 1, lines = fast ? 284 : 312;
		t->h_adj = k & 15; t->v_adj = k >> 4 & 15; t->fast = fast; t->short_line = sh; t->osd_flip = k >> 10 & 1;
		auto top = [&] { while (S(v) == 100) clk(); while (S(v) != 100) clk(); };
		top();                                    // the change happens in the picture, the rest of it doesn't count
		while (S(v) == 100) clk(); while (S(v) != 100) clk();
		bool ohs = t->hsync, ovs = t->vsync, ohb = t->hblank; long n = 0, hs_n = 0, vs_n = 0, hs_len = 0, vs_len = 0, hs_bad = 0, dots = 0, overlap = 0, x = 0, rows = 0, x_bad = 0; long last = -1;
		while (n < (long)lines * 3632) {
			if (t->ce_pix) { if (!t->hblank) { x++; if (!t->vblank) { dots++; if (t->hsync) overlap++; if (t->vsync) overlap++; } } }
			clk(); n++;
			if (t->hblank && !ohb) { if (x != 236) x_bad++; x = 0; rows++; } ohb = t->hblank;
			if (t->hsync) hs_len++; if (t->vsync) vs_len++;
			if (t->hsync && !ohs) { if (last >= 0 && n - last != 3632) hs_bad++; last = n; hs_n++; } ohs = t->hsync;
			if (t->vsync && !ovs) vs_n++; ovs = t->vsync;
		}
		bool ok = hs_n == lines && vs_n == 1 && hs_bad == 0 && hs_len / lines >= 260 && vs_len >= 3 * 3632 && dots == 236 * 247 && x_bad <= 1 && overlap <= 247;
		if (!ok) { bad++; if (bad < 20) printf("H %d V %d fast %d short %d flip %d: %ld line syncs (%ld uneven, %ld clk), %ld screen syncs (%ld clk), %ld dots, %ld rows wrong, %ld dots in a sync\n", (int)(k & 15) - (k & 8 ? 16 : 0), (int)(k >> 4 & 15) - (k & 128 ? 16 : 0), fast, sh, k >> 10 & 1, hs_n, hs_bad, hs_len / lines, vs_n, vs_len, dots, x_bad, overlap); }
		if (overlap) printf("note: H %d fast %d short %d: %ld dots inside a sync\n", (int)(k & 15) - (k & 8 ? 16 : 0), fast, sh, overlap);
		done++;
	}
	printf("part %d: %d settings, %d bad\n", part, done, bad); return bad != 0;
}

int main(int c, char **v) {
	t = new Vquasar_board; r = t->rootp; t->dsw0 = 0x94; t->dsw1 = 0xC4; t->snd_sw = 0xb; t->in0 = t->in1 = 0xff; t->reset = 1;
	if (!strcmp(v[1], "pos")) return pos(atoi(v[2]), atoi(v[3]));
	int frames = atoi(v[3]), seed = atoi(v[6]); t->fast = c > 7 ? atoi(v[7]) : 0; t->short_line = c > 8 ? atoi(v[8]) : 0;
	static uint8_t rom[0x8800]; FILE *f = fopen(v[2], "rb"); if (!f || fread(rom, 1, sizeof rom, f) != sizeof rom) return 1; fclose(f);
	std::vector<ev> e; if (v[4][0] != '-') { f = fopen(v[4], "r"); char l[99]; int a, b, p; unsigned m; while (fgets(l, 99, f)) if (sscanf(l, "%d %d IN%d %x", &a, &b, &p, &m) == 4) e.push_back({a, b, p, (int)m}); fclose(f); }
	for (int i = 0; i < 8; i++) clk();
	for (int i = 0; i < (int)sizeof rom; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; clk(); } t->rom_wr = 0; clk();
	t->reset = 0;
	FILE *log = fopen(v[5], "w"); std::mt19937 g(seed); long next = 1000000 + g() % 6000000; int pauses = 0, held = 0, game = 0, all = 0; long n = 0, acc = 0; uint32_t h = 0, hd = 0; int dac = -1; long dacs = 0;
	auto mix = [](uint32_t &h, uint32_t x) { h = (h ^ x) * 16777619u; h ^= h >> 13; };
	while (game < frames) {
		if (seed && --next <= 0) {
			t->pause = !t->pause; if (t->pause) pauses++;
			next = t->pause ? 1 + g() % (g() % 4 == 0 ? 100000 : 8000000) : 1 + g() % 20000000;
		}
		clk(); n++;
		if (S(cpu_rd) || S(cpu_wr)) {
			int d = S(cpu_wr) ? S(cpu_do) : 0;
			mix(h, S(cpu_wr) << 24 | S(cpu_mem) << 25 | S(cpu_ext) << 26 | S(cpu_dc) << 27 | (S(cpu__DOT__addr) & 0x7fff) << 8 | d); mix(h, S(v) << 12 | S(hc));
			if (++acc % 4096 == 0) fprintf(log, "%d %08x %x\n", game, h, S(coll));
		}
#ifdef WITH_SOUND
		if (S(with_sound__DOT__sound__DOT__dac) != dac) { dac = S(with_sound__DOT__sound__DOT__dac); mix(hd, dac << 24 | S(v) << 12 | S(hc)); if (++dacs % 64 == 0) fprintf(log, "converter %08x\n", hd); }
#endif
		if (S(v) == 255 && S(hc) == 5) {
			all++; if (S(paused)) held++;
			else { game++; int k0 = 0, k1 = 0; for (auto &q : e) if (game >= q.a && game < q.b) (q.port ? k1 : k0) |= q.mask; t->in0 = k0 ^ 0xff; t->in1 = 0xff & ~k1; }
		}
	}
	fclose(log); printf("seed %d fast %d: %d screens of the game, %d pauses, %d screens held; %ld accesses, %ld converter values\n", seed, t->fast, game, pauses, held, acc, dacs);
}
