// The board with its own timing. tb rom.bin seconds out.pcm [in0=] [in1=] [script=file (picture key value)] [flip=1] [pics=prefix,first,step,count] [rewrite=n]
#include "Vfgoal_board.h"
#include "Vfgoal_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <algorithm>
typedef uint32_t u32;
#ifndef DIV
#define DIV 4
#endif
static const double CLK = 10.065e6 * DIV; static const int LINE = 640 * DIV;
int main(int c, char **v) {
	FILE *blog = nullptr;
	std::vector<u32> keep;
	double secs = atof(v[2]); std::string sc, pp; int in0 = 0x5d, in1 = 0x3f, flip = 0, pf = 0, ps = 1, pc = 0, autop = 0, slow = 0, poke = 0, half = 0, hn = 0, hb2 = 0, sx = 0;
	for (int i = 4; i < c; i++) { std::string s = v[i]; auto e = s.find('='); std::string k = s.substr(0, e), x = s.substr(e + 1);
		if (k == "in0") in0 = stoi(x, 0, 16); if (k == "in1") in1 = stoi(x, 0, 16); if (k == "script") sc = x; if (k == "flip") flip = stoi(x); if (k == "auto") autop = stoi(x); if (k == "half") half = stoi(x); if (k == "poke") poke = 1; if (k == "slow") slow = stoi(x); if (k == "ball") blog = fopen(x.c_str(), "w");
		if (k == "pics") { char b[200]; sscanf(x.c_str(), "%199[^,],%d,%d,%d", b, &pf, &ps, &pc); pp = b; } }
	in0 |= 0x80; in1 |= 0x0e; struct S { std::string k; int x; }; std::multimap<int, S> script;
	if (sc.size()) { FILE *f = fopen(sc.c_str(), "r"); int a, x; char k[32], l[200]; while (fgets(l, 200, f)) if (sscanf(l, "%d %31s %d", &a, k, &x) == 3) script.insert({a, {k, x}}); fclose(f); }
	auto *t = new Vfgoal_board; auto *r = t->rootp; auto ck = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->flip = flip; t->slow = slow; t->in0 = in0; t->in1 = in1 & 0x7f; t->pad1 = t->pad2 = 128;
	FILE *f = fopen(v[1], "rb"); int ch, a = 0; while ((ch = fgetc(f)) != EOF) { t->rom_wr = 1; t->rom_addr = a++; t->rom_data = ch; ck(); } fclose(f); t->rom_wr = 0;
	for (int i = 0; i < 2000; i++) ck(); t->reset = 0;
	FILE *o = fopen(v[3], "wb"); long n = 0, tot = secs * CLK; int fr = 0, x = 0, y = -1; bool hb = 1, ofr = 0, ohs = 0, ovs = 0; std::vector<u32> pic(256 * 240); double acc = 0;
	long lh = 0, lv = 0, hbad = 0, vbad = 0, nmis = 0, irqs = 0, lastirq = 0, maxirq = 0; bool oi = 0, on = 0; int peak = 0; unsigned hash = 0, ohash = 0; int still = 0, moststill = 0; long cpu = 0;
	int lpc = 0; const int adr[6] = {0xb57a, 0xb57f, 0xb764, 0xb5fc, 0xb59c, 0xb59f}; long cnt[6] = {};
	bool opl = 0; int turns = 0; long pb[2] = {}; int bx = 0; long balls = 0, narrow = 0;
	for (; n < tot; n++) {
		ck(); { bool e = r->fgoal_board__DOT__cpu_ce; cpu += e; int p = r->fgoal_board__DOT__cpu__DOT__pc; if (p != lpc) { for (int k = 0; k < 6; k++) if (p == adr[k]) cnt[k]++; lpc = p;
			// poke: at the first hit all helmets of that row are taken away, to see what the program does with an empty row
			if (poke && p == 0xb707) { poke = 0; auto &w = r->fgoal_board__DOT__work__DOT__mem; int b = w[0x3d] << 8 | w[0x3e]; auto &tv = r->fgoal_board__DOT__tvram__DOT__mem; for (int k = 0; k <= w[0x3f]; k++) if (b >> 14 == 1) tv[(b + 5 * k + 2) & 0x3fff] = 0; printf("picture %d: row at %04x, %d helmets\n", fr, b, w[0x3f] + 1); } } }
		bool q = r->fgoal_board__DOT__irq; if (q && !oi) { irqs++; } if (!q && oi) { if (lastirq) maxirq = std::max(maxirq, n - lastirq); lastirq = n; } oi = q;
		if ((acc += 48000 / CLK) >= 1) { acc -= 1; int16_t s = t->audio; fwrite(&s, 2, 1, o); peak = std::max(peak, abs(s)); }
		if (t->ce_pix) {
			if (t->hsync && !ohs) { if (lh && n - lh != LINE) hbad++; lh = n; } ohs = t->hsync;
			if (t->vsync && !ovs) { if (lv && n - lv != LINE * 262) vbad++; lv = n; } ovs = t->vsync;
			if (t->hblank || t->vblank) hb = 1; else { if (hb) { hb = 0; y++; x = 0; } if (y < 240 && x < 256) pic[y * 256 + x] = t->rgb; x++; hash = hash * 31 + t->rgb; }
		}
		if (t->vblank && !ofr) {
			fr++; if (y >= 0 && (y != 239 || x != 256) && fr > 2) printf("picture %d: %d lines, %d dots\n", fr, y + 1, x);
			if (hash == ohash) { still++; moststill = std::max(moststill, still); } else still = 0; ohash = hash; hash = 0;
			if (pp.size() && fr >= pf && (fr - pf) % ps == 0 && (fr - pf) / ps < pc) { char b[300]; snprintf(b, 300, "%s%05d.ppm", pp.c_str(), fr); FILE *g = fopen(b, "wb"); fprintf(g, "P6\n256 240\n255\n"); for (u32 p : pic) { fputc(p >> 16 & 255, g); fputc(p >> 8 & 255, g); fputc(p & 255, g); } fclose(g); }
			// every "half" pictures: the game stands still for 7 pictures, once with and once without Flip Screen
			if (half && fr > 100) { int q = fr % half; if (q == 0) t->pause = 1; if (q == 3) { keep = pic; t->flip = 1; } if (q == 6) { bool e = true; for (int i = 0; i < 256 * 240; i++) e &= pic[i] == keep[256 * 240 - 1 - i]; hn++; if (!e) hb2++; t->flip = 0; } if (q == 7) t->pause = 0; }
			y = -1; hb = 1; auto g = script.equal_range(fr);
			for (auto i = g.first; i != g.second; ++i) { auto &s = i->second; auto b = [&](int &p, int m) { p = s.x ? p & ~m : p | m; };
				if (s.k == "coin") b(in1, 2); if (s.k == "start1") b(in1, 4); if (s.k == "start2") b(in1, 8); if (s.k == "tilt") b(in0, 0x80); if (s.k == "pad1") t->pad1 = s.x; if (s.k == "pad2") t->pad2 = s.x; }
			// auto=2: two players in turns; auto=3 the same, player 2's control the other way round (table). The control of the player whose
			// turn it isn't stands at the opposite place. For 5 s of every 20 s the ball is missed on purpose.
			if (autop >= 2 && fr > 420) { int p = fr % 2400; if (p == 480 || p == 492 || p == 540 || p == 552) in1 ^= 2; if (p == 700 || p == 712) in1 ^= 8;
				bool pl = r->fgoal_board__DOT__snd2 & 1; if (pl != opl) { printf("TURN picture %d: player %d\n", fr, pl + 1); turns++; opl = pl; } if (r->fgoal_board__DOT__ball_y) pb[pl]++; }
			if (autop == 1 && fr > 420) { int p = fr % 1200; if (p == 0 || p == 20) in1 ^= 2; if (p == 200 || p == 212) in1 ^= 4; }
			int by0 = r->fgoal_board__DOT__ball_y; if (blog) fprintf(blog, "%d %d %d\n", fr, by0, r->fgoal_board__DOT__ball_x); int by = r->fgoal_board__DOT__ball_y; bx = r->fgoal_board__DOT__ball_x; if (by) { balls++; if (bx < 8) narrow++; if (autop == 1) t->pad1 = t->pad2 = std::clamp(by + (fr / 97) % 9, 16, 252);
				if (autop >= 2) { int a = std::clamp(by + (fr / 97) % 9, 16, 252), o = 268 - a; if (fr % 1200 >= 900) a = o = by > 128 ? 16 : 252; bool pl = opl; if (pl && autop == 3) std::swap(a, o); t->pad1 = pl ? o : a; t->pad2 = pl ? a : o; } }
			t->in0 = in0; t->in1 = in1 & 0x7f;
		}
		ofr = t->vblank;
	}
	printf("RESULT %.0f s: %d pictures, %.4f Hz, line rate %.2f Hz; uneven lines %ld, uneven pictures %ld; processor %.4f MHz; interrupts %ld, longest gap %.2f ms; pictures with ball %ld, ball x < 8: %ld; longest standstill %d pictures; sound peak %d\n",
		secs, fr, CLK / LINE / 262, CLK / LINE, hbad, vbad, cpu / secs / 1e6, irqs, maxirq * 1000. / CLK, balls, narrow, moststill, peak);
	if (autop >= 2) printf("two players: %d changes of turn, pictures with ball: player 1 %ld, player 2 %ld\n", turns, pb[0], pb[1]);
	if (half) printf("half turns: %d compared, %d not exact\n", hn, hb2);
	printf("a row of helmets empty: new row at once %ld, with 'Clear All Helmets' %ld (waits %ld, all empty %ld); question for an extra ball %ld\n", cnt[0], cnt[1], cnt[4], cnt[5], cnt[2]);
	fclose(o); return 0;
}
