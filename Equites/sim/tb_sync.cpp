// Measures the sync outputs of the whole board while ROMs load, in play and through a reset.
// usage: tb_sync <image>
#include "Vequites_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <map>
static Vequites_board *t; static long n = 0, lh = -1, lv = -1, wh = 0; static int lines = 0; static bool hs, vs;
static std::map<long, int> hp, hw, vp, vl; static long lit = 0;
static void clk() {
	t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++;
	if (t->hsync && !hs) { if (lh >= 0) hp[n - lh]++; lh = n; lines++; }
	if (!t->hsync && hs) hw[n - lh]++;
	if (t->vsync && !vs) { if (lv >= 0) { vp[n - lv]++; vl[lines]++; } lv = n; lines = 0; }
	if (t->reset && t->rgb && n > 100) lit++;
	hs = t->hsync; vs = t->vsync;
}
static void show(const char *w) {
	printf("%s:\n", w);
	for (auto &x : hp) printf("  line  %ld clk = %.4f kHz  x%d\n", x.first, 48e3 / x.first, x.second);
	for (auto &x : hw) printf("  hsync %.2f us  x%d\n", x.first / 48.0, x.second);
	for (auto &x : vp) printf("  frame %ld clk = %.3f Hz  x%d\n", x.first, 48e6 / x.first, x.second);
	for (auto &x : vl) printf("  %ld lines a frame  x%d\n", x.first, x.second);
	hp.clear(); hw.clear(); vp.clear(); vl.clear();
}
int main(int argc, char **argv) {
	t = new Vequites_board; std::vector<unsigned char> rom(0x40000, 255);
	FILE *f = fopen(argv[1], "rb"); if (!f || !fread(rom.data(), 1, rom.size(), f)) return 1; fclose(f);
	t->reset = 1; t->in1 = 0x0c;
	for (int k = 0; k < 8; k++) for (int i = 0; i < 0x40000; i++) { t->rom_wr = k == 0; t->rom_a = i; t->rom_d = rom[i]; clk(); }
	show("ROM loading, in reset"); t->reset = 0; for (long i = 0; i < 4000000; i++) clk();
	show("running"); t->reset = 1; for (long i = 0; i < 2000000; i++) clk();
	t->reset = 0; for (long i = 0; i < 2000000; i++) clk();
	show("through a reset");
	for (long i = 0, w = 0; i < 160000000; i++) { if (i == w) { t->h_adj = rand() >> 8 & 15; t->v_adj = rand() >> 8 & 15; w += 1000 + rand() % 900000; } clk(); }     // a new position at random moments
	show("with changes of the H and V Position"); printf("lit pixels in reset: %ld\n", lit);
}
