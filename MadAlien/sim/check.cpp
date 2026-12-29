// Checks around the game, with the real clock (build: SLOW=1 OBJ=objchk TB=check.cpp sh build.sh)
//   tb rom.bin sync     1000 random changes of the CRT position and the Shorter Picture: every sync pulse stays whole, the dots only
//                       change with ce_pix
//   tb rom.bin short    the Shorter Picture has the same dots; where they are in the line, with every H Position
//   tb rom.bin rate     the program at both picture rates: does it do its work in every picture, and are the scroll and road
//                       registers only written while the picture is dark
//   A third argument runs the others with the fast picture
//   tb rom.bin pause    100 random pauses, some during coin and start presses: same bus cycles and sound writes as without
//   tb rom.bin coin     coins of 0.02, 0.1, 0.5 and 2 s and one that comes and goes during a pause: one credit each
#include "Vmadalien_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <vector>
#ifdef SIM_FAST
const long FRAME = 336 * 288 * 4; const double MHZ = 21.19;
#else
const long FRAME = 336 * 288 * 8; const double MHZ = 42.38;
#endif
std::vector<unsigned char> rom(0x8820);
struct Board {
	Vmadalien_board *t = new Vmadalien_board; long cyc = 0; std::vector<unsigned> log; int credit = 0; static bool rate;
	Board() {
		t->p1 = 0xff; t->p2 = 0x1f; t->reset = 1; t->fast = rate;
		for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
		t->rom_wr = 0; while (!t->vblank) tick(); while (t->vblank) tick(); t->reset = 0;
	}
	void tick() {
		if (!t->reset) {
			if (t->dbg_ce) { cyc++; log.push_back(t->dbg_ab | t->dbg_we << 16 | (t->dbg_we ? t->dbg_do << 17 : 0)); if (t->dbg_we && t->dbg_ab == 0x0a) credit = t->dbg_do; }
			if (t->snd_ce && t->snd_we) log.push_back(0x80000000u | t->snd_ab << 8 | t->snd_do);
		}
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
	}
};
bool Board::rate = false;
int main(int argc, char **argv)
{
	FILE *f = fopen(argv[1], "rb"); if (argc < 3 || !f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	bool fast = argc > 3; Board::rate = fast; std::mt19937 r(7); std::string mode = argv[2]; Board b; auto *t = b.t;
	auto rnd = [&](long lo, long hi) { return lo + (long)(r() % (unsigned long)(hi - lo + 1)); };
	if (mode == "sync") {
		long clk = 0, next = FRAME, n = 0, hon = -1, von = -1, nh = 0, nv = 0, late = 0, odd = 0, bad = 0; bool ph = false, pv = false; unsigned long last = 0; bool ce = false;
		std::map<long, long> hw, vw, period;
		while (n < 1000 || clk < next + 3 * FRAME) {
			if (n < 1000 && clk == next) { t->h_adj = r() % 11; t->v_adj = r() & 15; t->short_mode = r() % 3; if (r() % 8 == 0) t->fast = r() & 1; n++; next += rnd(1, FRAME / 2); }
			unsigned long now = (unsigned long)t->rgb << 4 | t->hsync << 3 | t->vsync << 2 | t->hblank << 1 | t->vblank;
			if (clk && !ce && now != last) late++;               // changed without ce_pix
			last = now; ce = t->ce_pix; b.tick(); clk++; b.log.clear();
			if (t->hsync != ph) { if (t->hsync) { if (hon >= 0) period[clk - hon]++; hon = clk; } else if (hon >= 0) { hw[clk - hon]++; nh++; } ph = t->hsync; }
			if (t->vsync != pv) { if (t->vsync) { if (von >= 0 && clk - von > FRAME + 17 * 2688) bad++; von = clk; } else if (von >= 0) { vw[clk - von]++; nv++; } pv = t->vsync; }
			if ((t->hsync || t->vsync) && t->rgb) bad++;
		}
		printf("%ld changes in %ld pictures, %ld line syncs, %ld picture syncs; dots or syncs changed away from ce_pix: %ld; dots in a sync or picture syncs left out: %ld\n", n, clk / FRAME, nh, nv, late, bad);
		for (auto &i : hw) { printf("  line sync %.2f us: %ld\n", i.first / MHZ, i.second); bad += labs(i.first - 128) > 8; }
		for (auto &i : vw) { printf("  picture sync %.1f us: %ld\n", i.first / MHZ, i.second); bad += labs(i.first - 8 * 2688) > 400 && labs(i.first - 3 * 2656) > 400; }
		for (auto &i : period) if (i.first != 2688 && i.first != 2656) { odd += i.second; bad += labs(i.first - 2688) > 400; }
		printf("  %ld lines of 63.43 us, %ld of 62.67 us, %ld others (one for each new position) of %.1f to %.1f us\n", period[2688], period[2656], odd, period.begin()->first / MHZ, period.rbegin()->first / MHZ);
		bad += late + (odd > 3 * n); puts(bad ? "FAILED" : "OK"); return bad != 0;
	}
	if (mode == "short") {
		std::vector<std::vector<unsigned>> pic[3]; int bad = 0;
		for (int m = 0; m < 3; m++) {
			Board q; q.t->short_mode = m; q.t->fast = fast; auto *u = q.t; std::vector<unsigned> now; bool vb = true;
			for (long i = 0; i < 300 * FRAME; i++) {
				if (u->ce_pix && i > 280 * FRAME && !u->hblank && !u->vblank) now.push_back(u->rgb);
				if (u->vblank && !vb) { if (now.size() == 65536) pic[m].push_back(now); now.clear(); }
				vb = u->vblank; q.tick(); q.log.clear();
			}
			size_t same = 0; for (size_t i = 0; i < pic[m].size() && i < pic[0].size(); i++) same += pic[m][i] == pic[0][i];
			printf("mode %d: %zu of %zu pictures of 65536 dots the same as without\n", m, same, pic[0].size()); bad += same < 18;
			for (int h : {8, 10, 0, 4, 5, 6, 7}) {
				u->h_adj = h; long hs = 0, clk = 0, s = 0, e = 0; bool ph = true, pb = true;
				for (long i = 0; i < 2 * FRAME + FRAME / 2; i++) { q.tick(); clk++; q.log.clear(); if (u->hsync && !ph) hs = clk; if (i > 2 * FRAME) { if (!u->hblank && pb && hs) s = clk - hs; if (u->hblank && !pb) e = clk - hs; } ph = u->hsync; pb = u->hblank; }
				printf("  H Position %2d: picture from %.1f to %.1f dots (%.2f to %.2f us) after the start of the line sync\n", h < 8 ? h : h - 11, s / 8., e / 8., s / MHZ, e / MHZ);
			}
		}
		puts(bad ? "FAILED" : "OK"); return bad;
	}
	if (mode == "rate") {
		int bad = 0;
		std::vector<size_t> all[2];           // the demo: the same pictures, only faster
		for (int f = 0; f < 2; f++) {
			Board q; auto *u = q.t; u->fast = f; size_t now = 0; bool vb = true;
			while (all[f].size() < 1400) {
				if (u->ce_pix && !u->hblank && !u->vblank) now = now * 1099511628211u + u->rgb + 1;
				if (u->vblank && !vb) { all[f].push_back(now); now = 0; }
				vb = u->vblank; q.tick(); q.log.clear();
			}
		}
		std::map<size_t, int> known; for (auto &i : all[0]) known[i] = 1;
		size_t found = 0, kinds = 0; std::map<size_t, int> kind;
		for (auto &i : all[1]) { found += known.count(i); kind[i] = 1; }
		for (auto &i : kind) kinds += known.count(i.first);
		printf("%zu of %zu pictures of the fast title and demo, %zu of its %zu different ones, are also in the original\n", found, all[1].size(), kinds, kind.size());
		for (int f = 0; f < 2; f++) {
			Board q; auto *u = q.t; u->fast = f; long clk = 0, start = 0, pics = 0, seen = 0, line0 = 0; bool vb = false, hb = true; long line = 0; std::map<long, long> at; long steps = 0, idle = 0; bool wrote = false;
			for (; clk < 32 * (long)(MHZ * 1e6); clk++) {
				double sec = clk / MHZ / 1e6; int p = 0;
				u->coin = (sec > 5 && sec < 5.1) || (sec > 6 && sec < 6.1); if (sec > 8 && sec < 8.2) p |= 0x20;
				if (sec > 9) p |= ((long)(sec * 6) & 1 ? 0x10 : 0) | (1 << ((long)(sec * 2) & 3));
				u->p1 = ~p;
				if (u->hblank && !hb) line++;
				if (u->vblank && !vb) { line = 0; if (!start) start = clk; pics++; line0 = clk; if (sec > 12) { seen++; if (wrote) steps++; else idle++; } wrote = false; }
				hb = u->hblank; vb = u->vblank;
				q.tick();
				if (u->dbg_ce && u->dbg_we && sec > 12 && u->dbg_ab >= 0x800d && u->dbg_ab <= 0x800f) { wrote = true; at[(clk - line0) / ((f ? 332 : 336) * (FRAME / 336 / 288))]++; }
				q.log.clear();
			}
			double hz = (pics - 1) / ((line0 - start) / MHZ / 1e6);
			printf("%s: %.3f pictures a second; %ld of %ld pictures in play with new road registers; written in line after the picture:", f ? "fast" : "original", hz, steps, seen);
			for (auto &i : at) printf(" %ld:%ld", i.first, i.second);
			puts("");
		}
		return bad;
	}
	if (mode == "pause") {
		Board q; const long END = 24192L * 420; long pauses = 0, in_press = 0, left = 0, wait = rnd(1, FRAME), real = 0;
		auto inputs = [&](Board &x) {                       // by the time of the game
			long fr = x.cyc / 24192, k = x.cyc % 24192; bool coin = false; int p = 0;
			for (int i = 0; i < 6; i++) { long a = 100 + 15 * i; if ((fr > a || (fr == a && k > 3000 * i)) && fr < a + 2 + i) coin = true; }
			if (fr >= 210 && fr < 216) p |= 0x20;
			if (fr > 240) p |= (fr / 9 & 1 ? 0x10 : 0) | (1 << (fr / 23 & 3));
			x.t->coin = coin; x.t->p1 = ~p; return coin || (p & 0x20);
		};
		while (b.cyc < END) { inputs(b); b.tick(); }
		while (q.cyc < END) {
			bool press = inputs(q);
			if (left) { if (!--left) { q.t->pause = 0; wait = rnd(FRAME, 5 * FRAME); if (pauses % 3 == 0) wait = 2 * FRAME; } }
			else if (pauses < 100 && !--wait) { q.t->pause = 1; left = rnd(1000, 3 * FRAME); pauses++; in_press += press; }
			q.tick(); real++;
		}
		size_t n = std::min(b.log.size(), q.log.size()), i = 0;
		// Main and sound CPU can log in the same clock, their order is fixed
		while (i < n && b.log[i] == q.log[i]) i++;
		bool bad = i != n || b.credit != q.credit || pauses != 100;
		printf("%ld pauses, %ld began during a coin or start press; %zu of %zu / %zu bus cycles and sound CPU writes the same; %ld pictures instead of %ld\n%s\n",
			pauses, in_press, i, b.log.size(), q.log.size(), real / FRAME, END / 24192, bad ? "FAILED" : "OK"); return bad;
	}
	auto run = [&](double s) { for (long i = s * MHZ * 1e6; i > 0; i--) b.tick(); b.log.clear(); };
	run(1.6); int bad = 0;
	for (double s : {.02, .1, .5, 2., .02, .1}) { int c = b.credit; t->coin = 1; run(s); t->coin = 0; run(.5); printf("coin %.2f s: credit %02x to %02x\n", s, c, b.credit); bad += b.credit != c + 1; }
	int c = b.credit; t->pause = 1; run(.1); t->coin = 1; run(.1); t->coin = 0; run(.2); t->pause = 0; run(.5);
	printf("coin during a pause: credit %02x to %02x\n", c, b.credit); bad += b.credit != c + 1;
	c = b.credit; t->coin = 1; run(.05); t->pause = 1; run(.3); t->coin = 0; run(.1); t->pause = 0; run(.5);
	printf("pause during a coin: credit %02x to %02x\n", c, b.credit); bad += b.credit != c + 1;
	puts(bad ? "FAILED" : "OK"); return bad;
}
