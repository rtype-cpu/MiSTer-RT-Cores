// The whole of board and controls, played with sticks, with MAME's frame
//   tb_top rom.bin frames folder sticks.txt      lines "picture player joyhex"
// Writes what mame_log.lua writes (log.txt, ram.gz), and keys.txt: the presses that reached the program, as a script for MAME
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <map>
#include <string>
#define B(x) t->rootp->top__DOT__board__DOT__##x
int main(int c, char **v) {
	auto *t = new Vtop; std::vector<unsigned char> rom(0x14020); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(v[2]); std::string d = v[3]; std::multimap<long, std::pair<int, unsigned>> s; { FILE *g = fopen(v[4], "r"); long a; int p; unsigned b; while (g && fscanf(g, "%ld %d %x", &a, &p, &b) == 3) s.insert({a, {p, b}}); }
	auto tick = [&] { bool k = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = k; t->eval(); };
	t->as_mame = 1; t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 9000; i++) tick();
	B(timing__DOT__h) = 2; B(timing__DOT__v) = 240; B(timing__DOT__extra) = 0; B(pdiv) = 0; B(cacc) = 0; B(half) = 0; t->reset = 0;
	FILE *l = fopen((d + "/log.txt").c_str(), "w"), *k = fopen((d + "/keys.txt").c_str(), "w"), *r = popen(("gzip -1 > " + d + "/ram.gz").c_str(), "w");
	const unsigned char *vr[4] = {&B(planes__BRA__0__KET____DOT__vram__DOT__mem)[0], &B(planes__BRA__1__KET____DOT__vram__DOT__mem)[0], &B(planes__BRA__2__KET____DOT__vram__DOT__mem)[0], &B(planes__BRA__3__KET____DOT__vram__DOT__mem)[0]};
	long n = 0, cyc = 0; unsigned old[3] = {0, 0, 0}; int marks = 0; unsigned m1 = 15;
	auto snap = [&](long i) { fwrite(&B(ram__DOT__mem)[0], 1, 2048, r); if (i % 16 == 0) for (auto p : vr) fwrite(p, 1, 8192, r); };
	auto diff = [&](int w, unsigned now, long at) { for (int b = 0; b < 24; b++) if ((now ^ old[w]) >> b & 1) { if (w == 2) fprintf(k, "%ld COINS %x %d\n", at, 0x40 << b, now >> b & 1); else fprintf(k, "%ld PL%d_%d %x %d\n", at, w + 1, b / 6 + 1, 1 << b % 6, now >> b & 1); } old[w] = now; };
	bool half = false;
	while (n < frames) {
		if (B(cen_p)) cyc++;
		if (B(iow)) fprintf(l, "m %ld %x %02x\n", cyc, B(ma) & 7, B(mdo));
		bool pe = B(picture_end); if (pe) { fprintf(l, "F %ld %ld 0\n", cyc, n); snap(n); n++; half = false; }
		// sticks change in the middle of a picture, and reach the program with its next interrupt
		if (!half && B(timing__DOT__v) == 100) { half = true; auto q = s.equal_range(n); for (auto i = q.first; i != q.second; ++i) (i->second.first == 2 ? t->joy2 : t->joy1) = i->second.second; }
		tick();
		if (B(timing__DOT__v) == 230 && B(timing__DOT__h) == 0) { diff(0, t->panel1, n - 1); diff(1, t->panel2, n - 1); diff(2, 3 & ~t->coins, n - 1); }
		if (t->mark1 != m1) { m1 = t->mark1; marks++; }
	}
	fclose(l); fclose(k); pclose(r); printf("%ld pictures, marker of player 1 moved %d times\n", n, marks);
}
