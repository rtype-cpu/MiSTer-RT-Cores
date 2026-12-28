// Checks beside the comparison with MAME. SEED=n check rom sync [n] | pause [frames] [pauses] | coins [0-7 at the start, 8 in the race, 9-16 after a race, 17 bursts]
//   sync   n random changes of H and V Position, score display and Flip Screen at random clocks: every sync pulse whole
//   pause  the same race with coins, without and with pauses at random clocks (LONG=1: one of 10 s), coins pressed or let go in them: pictures, memory, port writes, sound samples equal;
//          and each monitor picture, read just before the clock edge with ce_pix, equals the board's picture dot by dot
//   coins  the coin switch closed for 0.02 to 2 s at any moment, in the race and in the gap after it: one credit each
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <random>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef std::vector<unsigned char> bytes; typedef unsigned long long u64;
static bytes rom(0x2800); static int seed = 0; const double HZ = 315e6 / 5.5; const long LINE = 3648, FRAME = LINE * 264;
static u64 fnv(u64 h, const void *p, size_t n) { auto c = (const unsigned char *)p; while (n--) h = (h ^ *c++) * 1099511628211ull; return h; }
struct M {
	Vtop *t = new Vtop; Vtop___024root *r = t->rootp; bool f = true, s = false, cpu = true;
	void tick() { bool c = t->c_step && cpu; t->clk = t->c_clk = t->f_clk = t->s_clk = 0; t->eval(); t->clk = 1; t->c_clk = c; t->f_clk = f; t->s_clk = s; t->eval(); }
	M() { t->dsw = 0x28; t->raw = 1; t->gear_in = 1; t->panel_on = 1; t->reset = 1; s = true;
		for (int i = 0; i < 0x2800; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
		t->rom_wr = 0; while (!B(vb_start)) tick(); tick(); t->reset = 0; s = false; }
};
static int sync(int n) {
	M m; auto *t = m.t; m.cpu = false; std::mt19937 g(7 + seed); for (long i = 0; i < 2 * FRAME; i++) m.tick();
	bool ph = t->hsync, pv = t->vsync, h0 = false, v0 = false; long T = 0, hb = -1, vb = -1, next = g() % FRAME, end = -1, lh = -1, lv = -1;
	long hs = 0, vs = 0, bh = 0, bv = 0, gh = 0, gv = 0, pic = 0, inh = 0, inv = 0, lines = 0, bl = 0; int done = 0; bool de = false, pvb = t->vblank;
	for (; end < 0 || T < end; T++) {
		if (done < n && T >= next) { int k = done % 4; if ((k == 1 && !t->hsync) || (k == 2 && !t->vsync)) next++; else {
			inh += t->hsync; inv += t->vsync; int w = g() % 8; if (w < 3 || w == 7) t->h_adj = g() & 15; if (w > 2) t->v_adj = g() & 15; if (w == 6) t->panel_on = g() & 1; if (w == 5) t->flip = g() & 1; if (g() % 3 == 0) t->shorter = g() % 3;
			done++; next = T + 1 + g() % FRAME; if (done == n) end = T + 3 * FRAME; } }
		m.tick();
		if (t->hsync && !ph) { hs++; if (lh >= 0 && labs(T - lh - LINE) > 200) gh++; lh = hb = T; h0 = true; }
		if (!t->hsync && ph && h0 && (T - hb < 262 || T - hb > 274)) bh++;
		if (t->vsync && !pv) { vs++; if (lv >= 0 && labs(T - lv - FRAME) > 16 * LINE) gv++; lv = vb = T; v0 = true; }
		if (!t->vsync && pv && v0 && labs(T - vb - 3 * LINE) > 1) bv++;
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) pic++;
		if (de && (t->vblank || t->hblank)) lines++; de = !t->vblank && !t->hblank; if (t->vblank && !pvb) { if (lines != 248 && vs > 1) { bl++; printf("picture %ld: %ld lines, change %d, panel %d flip %d v %d\n", vs, lines, done, t->panel_on, t->flip, t->v_adj); } lines = 0; }
		ph = t->hsync; pv = t->vsync; pvb = t->vblank;
	}
	printf("sync: %d changes (%ld inside a line pulse, %ld inside a picture pulse), %ld pictures: %ld line pulses, %ld wrong length, %ld wrong distance; %ld picture pulses, %ld wrong length, %ld wrong distance; %ld clocks of sync in the picture, %ld pictures not 248 lines\n",
		done, inh, inv, T / FRAME, hs, bh, gh, vs, bv, gv, pic, bl);
	return bh || bv || gh || gv || pic || bl;
}
struct Rec { std::vector<u64> pic, ram, io; std::vector<short> au; int presses = 0, credits = 0, inpause = 0; long longest = 0, frozen = 0; long shown = 0, wrong = 0, dots = 0, size = 0, held = 0; int pauses = 0; };
// a coin edge that falls on the picture where a pause begins is given at a random moment inside the pause
static Rec play(int frames, int pauses) {
	std::mt19937 gc(23 + seed); std::vector<int> edge = {5, 11}; for (int f = 30; f < frames - 180;) { edge.push_back(f); f += 1 + gc() % 9; edge.push_back(f); f += 5 + gc() % 30; } size_t ei = 0; long later = -1, pstart = 0;
	M m; auto *t = m.t; auto *r = m.r; m.s = true; std::mt19937 g(11 + seed); Rec R; bytes img(375 * 248), last(375 * 248), prev(375 * 248), scr, colour; long fr = 0, clk = 0, w = 0; bool pvb = true; u64 io = 14695981039346656037ull;
	long next = pauses ? FRAME * 3 + g() % (2 * FRAME) : -1, stop = -1; bool pn = true, fl = false; long settle = 3; bool held = false;    // held: the picture now shown began in a pause, so it is the last whole one
	while (fr < frames) {
		if (B(pix_ce) && B(pix_on) && B(run)) img[B(pix_y) * 375 + B(pix_x)] = B(pix);
		if (B(vb_start) && B(run)) { fr++; prev = last; last = img; R.pic.push_back(fnv(14695981039346656037ull, img.data(), img.size())); R.ram.push_back(fnv(14695981039346656037ull, &B(main_ram__DOT__mem)[0], 0x200)); R.io.push_back(io);
			if (ei < edge.size() && fr == edge[ei]) { if (t->pause) later = clk + 200 + g() % 3000; else { t->coin = !(ei & 1); R.presses += !(ei & 1); ei++; } } t->pedal = fr > 20 ? 29 : 0; t->gear_in = fr < 330; t->steer = fr < 330 ? 0 : (fr / 9 % 8) * 63 & 63;
			bool p2 = fr / 40 % 2 == 0, f2 = fr / 80 % 2; int s2 = fr / 20 % 3; if (p2 != pn || f2 != fl || s2 != t->shorter) settle = 2; t->shorter = s2; pn = p2; fl = f2; t->panel_on = pn; t->flip = fl; }
		if (later == clk) { t->coin = !(ei & 1); R.presses += !(ei & 1); R.inpause++; ei++; later = -1; }
		if (B(iow)) { unsigned v = (B(a) & 255) << 8 | B(do_cpu); io = fnv(io, &v, 4); }
		if (B(run) && r->top__DOT__board__DOT__sound__DOT__beat == 297) R.au.push_back(t->audio);
		if (next >= 0 && clk == next) { t->pause = 1; R.pauses++; pstart = clk; long q = g() % 4; stop = clk + 1 + (R.pauses == 5 && getenv("LONG") ? (long)(10.3 * HZ) : q == 0 ? g() % 2000 : q == 1 ? g() % FRAME : g() % (3 * FRAME)); }
		if (clk == stop && later >= 0) stop = later + 100;         // the coin comes before the end
		if (clk == stop) { t->pause = 0; R.longest = std::max(R.longest, clk - pstart); R.frozen += clk - pstart; next = R.pauses < pauses ? clk + 1 + g() % (long)(1.6 * FRAME * frames / pauses) : -1; }
		// just before the edge
		bool ce = t->ce_pix, vis = !t->hblank && !t->vblank, vb = t->vblank; unsigned rgb = t->rgb;
		if (ce) { if (vis) { scr.push_back(rgb >> 16); scr.push_back(rgb >> 8); scr.push_back(rgb); }
			if (vb && !pvb) {
				if (settle) settle--; else { long wd = pn ? 423 : 375; R.shown++; R.held += held; if ((long)scr.size() != wd * 248 * 3) R.size++; else { long e = 0; const bytes &x = fl && !held ? prev : last;
					for (int y = 0; y < 248; y++) for (int k = 0; k < 375; k++) { int c = x[y * 375 + k]; int yy = fl ? 247 - y : y, xx = fl ? wd - 1 - k : k; const unsigned char *p = &scr[(yy * wd + xx) * 3]; int hi = c & 8 ? 255 : 0xB0;
						e += p[0] != (c & 1 ? hi : 0) || p[1] != (c & 2 ? hi : 0) || p[2] != (c & 4 ? hi : 0); }
					R.wrong += e > 0; R.dots += e; } }
				scr.clear(); held = !B(run); }
			pvb = vb; }
		m.tick(); clk++;
	}
	R.credits = B(main_ram__DOT__mem)[0x1E]; return R;
}
static int pause(int frames, int n) {
	Rec a = play(frames, 0), b = play(frames, n); long d[4] = {0, 0, 0, 0};
	for (size_t i = 0; i < a.pic.size() && i < b.pic.size(); i++) { if (a.pic[i] != b.pic[i]) { if (!d[0]) printf("first picture %zu\n", i + 1); d[0]++; } d[1] += a.ram[i] != b.ram[i]; d[2] += a.io[i] != b.io[i]; }
	size_t k = std::min(a.au.size(), b.au.size()); for (size_t i = 0; i < k; i++) if (a.au[i] != b.au[i]) { if (!d[3]) printf("first sample %zu of %zu\n", i, k); d[3]++; }
	printf("pause: %d pauses in %d pictures: different pictures %ld, memory %ld, port writes %ld, sound samples %ld of %zu\n", b.pauses, frames, d[0], d[1], d[2], d[3], k);
	printf("pause: longest %.2f s, together %.1f s; coins pressed %d and %d (%d coin edges inside a pause), credits after the race took one %d and %d\n", b.longest / HZ, b.frozen / HZ, a.presses, b.presses, b.inpause, a.credits, b.credits);
	for (Rec *q : {&a, &b}) printf("monitor: %ld pictures (%ld in a pause), %ld of wrong size, %ld with wrong dots (%ld)\n", q->shown, q->held, q->size, q->wrong, q->dots);
	return d[0] || d[1] || d[2] || d[3] || a.wrong || b.wrong || a.size || b.size || b.pauses != n || a.credits != a.presses - 1 || b.credits != b.presses - 1;
}
static int coins(int which) {
	M m; auto *t = m.t; auto *r = m.r; m.f = false; std::mt19937 g(5 + seed); const double S[] = {.02, .03, .05, .1, .2, .5, 1, 2}; int bad = 0;
	auto wait = [&](double s) { for (long n = s * HZ; n > 0; n--) m.tick(); };
	auto press = [&](double s) { wait(g() % 1000 / 1000. * .05); t->coin = 1; wait(s); t->coin = 0; };
	auto mem = [&](int a) { return (int)r->top__DOT__board__DOT__main_ram__DOT__mem[a]; };
	if (which < 8) {                    // from the waiting screen: the race takes the credit
		double s = S[which]; wait(.5); press(s); wait(5.2 - s); bool ok = !(B(lamps) & 1) && mem(0x3F) == 1 && mem(0x1E) == 0; bad += !ok;
		printf("coins: %.2f s at the start: race %s, races left %d, credits %d %s\n", s, B(lamps) & 1 ? "NO" : "yes", mem(0x3F), mem(0x1E), ok ? "ok" : "BAD");
	} else if (which == 17) {           // three more coins right after the one that starts the race, three in a pause
		wait(.5); press(.1); for (int k = 0; k < 3; k++) { wait(.12); press(.08); } wait(5); int c = mem(0x1E); bad += c != 3; printf("coins: 3 coins within a second of the start: credits %d, expected 3\n", c);
		t->pause = 1; for (int k = 0; k < 3; k++) { wait(.12); press(.08); } wait(.1); t->pause = 0; wait(1.5); c = mem(0x1E); bad += c != 6; printf("coins: 3 more in a pause: credits %d, expected 6\n", c);
	} else {
		wait(.5); press(.1); wait(5);
		if (which == 8) { int want = 0; for (double q : S) { press(q); wait(.15); want++; bad += mem(0x1E) != want; printf("coins: %.2f s in the race: credits %d, expected %d\n", q, mem(0x1E), want); } }
		else {                          // the race ends with one credit waiting, a coin in the gap: 1 + 1 - 1 for the next race = 1
			double q = S[which - 9]; press(.1); wait(.1); B(main_ram__DOT__mem)[0x20] = 1; long k = 0; while (!(B(lamps) & 1) && k++ < 3 * HZ) m.tick(); wait(.1 + g() % 100 / 100.); press(q); wait(6.6 - q);
			bool ok = !(B(lamps) & 1) && mem(0x1E) == 1; bad += !ok; printf("coins: %.2f s after a race: credits %d, expected 1, next race %s %s\n", q, mem(0x1E), B(lamps) & 1 ? "NOT started" : "started", ok ? "ok" : "BAD"); }
	}
	printf("coins: %d wrong\n", bad); return bad;
}
int main(int c, char **v) { FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f); std::string w = v[2]; if (getenv("SEED")) seed = atoi(getenv("SEED")); int n = c > 3 ? atoi(v[3]) : 0, k = c > 4 ? atoi(v[4]) : 100;
	return w == "sync" ? sync(n ? n : 1000) : w == "pause" ? pause(n ? n : 400, k) : coins(n); }
