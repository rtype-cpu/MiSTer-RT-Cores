// Draws pictures of a MAME run on the core's picture circuit: tb_show rom.bin mame.log pictures out.vid every [first [mix]]
// The writes of the program come from mame_log.lua's log. For each "every"-th picture all writes up to it go
// to the board, then nothing moves while the board draws one whole picture, which is saved (512 x 239, colour RAM
// bytes). So both show the same state, however fast the program runs. MAME shows new values one picture later: with
// "every" above 1 take -1 as the first one. mix: the colours come from the next picture already, as MAME draws it (its palette changes at once). The noise of shell 1 is off.
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv) {
	if (argc < 6) return 2;
	auto *t = new Vtop; auto *r = t->rootp; std::vector<unsigned char> rom(0x3d40), img;
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	FILE *log = fopen(argv[2], "r"), *o = fopen(argv[4], "wb"); if (!log || !o) return 2;
	long pics = atol(argv[3]), every = atol(argv[5]), first = argc > 6 ? atol(argv[6]) : 0; bool mix = argc > 7;
	struct W { long fr; unsigned a, v; }; std::vector<W> w; { W x; long tm; while (fscanf(log, "%ld %ld %x %x", &x.fr, &tm, &x.a, &x.v) == 4) w.push_back(x); }
	bool save = false, lat = true, hb = true; auto tick = [&]() { t->clk = 0; t->eval(); B(spark) = 0;
		if (t->ce_half) { if (t->hblank && !hb) lat = t->vblank; hb = t->hblank; if (save && !hb && !lat) img.push_back(B(color_q)); } bool ce = B(cpu_ce); t->clk = 1; t->eval(); return ce; };
	t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; t->reset = 0;
	auto idle = [&]() { B(cpu__DOT__p_we) = 0; B(cpu__DOT__p_addr) = 0x5000; };
	auto colour = [](const W &x) { return (x.a & 0x7e00) == 0x1600; };
	auto put = [&](const W &x) { while (!tick()) ; if (colour(x) && !t->vblank) { idle(); while (!t->vblank) tick(); while (!tick()) ; }      // a colour goes to the address only in the blanking
		B(cpu__DOT__p_addr) = x.a; B(cpu__DOT__p_data) = x.v; B(cpu__DOT__p_we) = 1; };
	size_t n = 0;
	for (long p = first; p < pics; p += every) {
		while (n < w.size() && w[n].fr <= p) put(w[n++]);
		if (mix) for (size_t k = n; k < w.size() && w[k].fr <= p + 1; k++) if (colour(w[k])) put(w[k]);
		while (!tick()) ; idle();
		for (int k = 0; k < 2; k++) { while (!t->vblank) tick(); while (t->vblank) tick(); }      // the start columns are copied in the blanking
		img.clear(); save = true; while (!t->vblank) tick(); while (!lat) tick(); save = false; img.resize(512 * 239); fwrite(img.data(), 1, img.size(), o);
	}
	printf("writes %zu\n", n); fclose(o); return 0;
}
