// checks <rom image> <pictures> <folder> [name=value ...]   checks before a cab run
//   change=n   that many changes of H and V Position at random moments; every sync pulse must stay whole
//   pauses=n   that many random pauses; times of the script and of the snapshots count only while the game runs, so
//              ram.gz must be the same as in a run without pauses.   inpause=n  presses of a coin button inside pauses
//   seed= dsw= script= step= (clocks of a dot: 2, or 8 for a build with the real 48 MHz)
// always: nothing of the picture changes but at a clock with ce_pix
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int argc, char **argv)
{
	std::map<std::string, ll> o{{"dsw", 0x44}, {"step", 2}}; std::multimap<long, std::pair<std::string, ll>> sc;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); std::string k = s.substr(0, e), v = s.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; if (!f) return 3; while (std::getline(f, l)) { std::istringstream q(l); long fr; std::string n, x; if (q >> fr >> n >> x) sc.insert({fr, {n, strtoll(x.c_str(), 0, 0)}}); } }
		else o[k] = strtoll(v.c_str(), 0, 0); }
	std::vector<u8> rom(0x28200); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); FILE *ram = popen(("gzip -1 > " + std::string(argv[3]) + "/ram.gz").c_str(), "w");
	const ll dot = o["step"], line = 384 * dot, pic = line * 256;
	auto *t = new Vtop; auto *r = t->rootp; std::mt19937_64 g(o["seed"] + 1); auto rnd = [&](ll a, ll b) { return a + (ll)(g() % (b - a + 1)); };
	auto tick = [&]() { bool c = t->cpu_step; t->clk = t->cpu_clk = t->snd_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	t->dsw = o["dsw"]; t->raw0 = t->raw1 = 0xFF; t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	for (int i = 0; i < 64; i++) tick(); t->reset = 0;
	ll clk = 0, run = 0, next = o["change"] ? pic * 2 : 1LL << 60, changes = 0, bad = 0, dots = 0, hs0 = -1, vs0 = -1, inpic = 0;
	std::map<ll, ll> hw, hp, vw, vp, vat; bool phs = 0, pvs = 0;
	ll pdone = 0, pt = o["pauses"] ? rnd(pic, pic * 10) : 1LL << 60, pend = -1, pclk = 0, oncoin = 0, extra = 0, base1 = 0; bool xp = false;
	auto &wram = B(ram__DOT__mem); auto &fg = B(video__DOT__fg__DOT__mem), &bg = B(video__DOT__bg__DOT__mem); long sn = 0;
	auto out = [&]() { return (unsigned)t->rgb | t->hblank << 24 | t->vblank << 25 | t->hsync << 26 | t->vsync << 27; }; unsigned old = out();
	while (sn < frames) {
		bool halt = t->halt;
		if (!halt && run % pic == 0) {
			std::vector<u8> d; for (int i = 0; i < 1024; i++) d.push_back(wram[i]); for (auto *m : {&fg, &bg}) for (int i = 0; i < 2048; i++) d.push_back((*m)[i]);
			fwrite(d.data(), 1, d.size(), ram); auto q = sc.equal_range(sn); sn++;
			for (auto i = q.first; i != q.second; ++i) { ll v = i->second.second; if (i->second.first == "joy1") { t->joy1 = base1 = v; } else if (i->second.first == "joy2") t->joy2 = v; }
		}
		if (clk >= next && changes < o["change"]) { if (g() & 1) t->h_adj = g() & 15; else t->v_adj = g() & 15; if (g() % 4 == 0) { t->h_adj = g() & 15; t->v_adj = g() & 15; } changes++; next = clk + rnd(1, pic * 2); }
		if (clk >= pt && pend < 0) { t->pause = 1; pend = clk + rnd(1, g() % 4 ? pic * 12 : pic); if ((t->joy1 | t->joy2) & 0x300) oncoin++; pdone++; xp = extra < o["inpause"] && !t->joy1 && pend > clk + pic * 4; pclk = clk; }
		if (xp && clk == pclk + pic * 2) t->joy1 = 0x100;
		if (xp && clk == pclk + pic * 3) { t->joy1 = 0; xp = false; extra++; fprintf(stderr, "%ld ", sn); }
		if (pend >= 0 && clk >= pend) {
			t->pause = 0; pend = -1; pt = pdone < o["pauses"] ? clk + rnd(1, pic * 2 * frames / o["pauses"] * 9 / 10) : 1LL << 60;
			// every second pause near the next press of a coin button
			if (pdone < o["pauses"] && g() % 2) { ll s = run / pic; for (auto &e : sc) if (e.first > s + 2 && (e.second.second & 0x300)) { pt = std::min(pt, clk + (e.first - s) * pic + rnd(-pic, pic * 4)); break; } }
		}
		bool ce = t->ce_pix; if (!halt) run++;
		tick(); clk++; unsigned n = out(); if (n != old && !ce) bad++; if (ce) dots++; old = n;
		if (t->hsync && !phs) { if (hs0 >= 0) hp[clk - hs0]++; hs0 = clk; } if (!t->hsync && phs) hw[clk - hs0]++;
		if (t->vsync && !pvs) { if (vs0 >= 0) vp[clk - vs0]++; vs0 = clk; vat[clk - hs0]++; } if (!t->vsync && pvs) vw[clk - vs0]++;
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++; phs = t->hsync; pvs = t->vsync;
	}
	pclose(ram); auto show = [&](const char *n, std::map<ll, ll> &m, double q) { printf("%s", n); int k = 0; for (auto &x : m) if (k++ < 40) printf(" %.3f:%lld", x.first / q, x.second); printf("\n"); };
	printf("%ld snapshots, %lld clocks, %lld changes of position, %lld pauses (%lld while a coin button was down), %lld coins inside a pause\n", sn, clk, changes, pdone, oncoin, extra);
	printf("dots %lld, clocks where the picture changed without ce_pix: %lld\n", dots, bad);
	show("line sync width in dots:", hw, dot); show("picture sync width in lines:", vw, line); show("from line sync to line sync in dots:", hp, dot); show("from picture sync to picture sync in lines:", vp, line); show("picture sync after line sync, dots:", vat, dot);
	printf("dots with sync inside the picture: %lld\n", inpic / dot);
}
