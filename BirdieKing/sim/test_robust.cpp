// Picture position, pause and coins, with the real top level (see test_robust.sh).
//
//   tr pos <set> rom.bin changes seed        random changes of H and V Position (seed < 0: of the other options),
//                                            most of them near a sync; counts every pulse, line and picture
//   tr run <set> rom.bin frames script out   plays a script. out.sum: a line of checksums per picture of game time
//   tr coin <set> rom.bin way jobs [quick]   presses of 0.02, 0.1, 0.5 and 2 s at 10 moments in the picture, each from
//                                            the same state; prints the credits each one gave
//   script lines: <clock> joy <bits> | mouse <x> <y> | pause <button or osd> <clocks>
//   The clock is game time, 48 MHz: it stands still while the board is stopped.
//
// SPDX-License-Identifier: GPL-3.0-or-later
#include "Vtest_robust.h"
#include "verilated.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <functional>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#include <sys/wait.h>
#include <unistd.h>
using namespace std;
typedef uint64_t u64;
static Vtest_robust *t;
static u64 now = 0, game = 0;                     // clocks; clocks in which the board isn't stopped
#ifdef FASTSIM
static const int DIV = 4;
#else
static const int DIV = 1;
#endif
static const u64 FRAME = 384 * 264 * 8 / DIV, S = 48000000 / DIV;
static function<void()> watch;
static void clk(long k = 1) { while (k-- > 0) { bool s = t->stop; t->clk = 0; t->eval(); t->clk = 1; t->eval(); now++; game += !s; if (watch) watch(); } }
static int word(int v) { t->din = v; clk(1); t->strobe = 1; clk(); t->strobe = 0; clk(2); return t->dout; }
static void uio(int cmd, vector<int> a) { t->uio = 1; clk(2); word(cmd); for (int v : a) word(v); t->uio = 0; clk(3); }
static void fio(int cmd, const vector<int> &a) { t->fio = 1; clk(2); word(cmd); for (int v : a) word(v); t->fio = 0; clk(3); }
static void file(int index, const vector<int> &d) { fio(0x55, {index}); fio(0x53, {1}); fio(0x54, d); fio(0x53, {0}); clk(4); }
static void joy(uint32_t v) { uio(2, {int(v & 0xffff), int(v >> 16)}); }
static void mouse(int x, int y) { uio(4, {8 | (x < 0) << 4 | (y < 0) << 5, x & 255, y & 255}); }
static void status(uint32_t v) { uio(0x1e, {int(v & 0xffff), int(v >> 16), 0, 0, 0, 0, 0, 0}); }
static void mix(u64 &h, u64 v) { h = (h ^ v) * 0x100000001b3ull; h ^= h >> 29; }
static const u64 H0 = 0xcbf29ce484222325ull;

static void start(const string &set, const char *romfile, int swc) {
	vector<int> d(0x14220, 0); ifstream f(romfile, ios::binary); char c; for (auto &x : d) if (f.get(c)) x = c & 255;
	t = new Vtest_robust; t->hard_reset = 1; clk(20); t->hard_reset = 0; clk(20);
	file(1, {set == "bking2" ? 1 : set == "bking3" ? 2 : 0}); file(254, {0x7e, 0, swc, 0}); file(0, d);
	while (!(t->v == 495 && t->h == 366)) clk();
	t->hard_reset = 1; clk(200); t->hard_reset = 0;
}

// -------------------------------------------------- sync pulses
struct Sync {
	const char *name; bool ho = false, vo = false; u64 hr = 0, vr = 0; long lines = 0; int skip = 2;
	map<long, long> hw, hp, vw, vp, vh;
	void step(bool h, bool v) {
		if (h != ho) { if (h) { if (skip <= 0) hp[now - hr]++; hr = now; lines++; } else if (skip <= 0) hw[now - hr]++; ho = h; }
		if (v != vo) { if (v) { if (skip <= 0) { vp[now - vr]++; vh[lines]++; } vr = now; lines = 0; skip--; } else if (skip <= 0) vw[now - vr]++; vo = v; }
	}
	void print() {
		auto p = [](const char *n, map<long, long> &m) {
			printf("   %-22s", n); size_t k = 0;
			for (auto &i : m) { if (k < 14 || k + 4 > m.size()) printf(" %ld:%ld", i.first, i.second); else if (k == 14) printf(" ..."); k++; }
			long all = 0, most = 0; for (auto &i : m) all += i.second, most = max(most, i.second);
			printf("  (%zu values, %ld in all, %ld not the usual one)\n", m.size(), all, all - most); };
		printf("  %s, clocks:count\n", name); p("HSync width", hw); p("line", hp); p("VSync width", vw); p("picture", vp); p("HSyncs per picture", vh);
	}
};

static int pos(const string &set, const char *rom, int changes, int seed) {
	mt19937 rnd(abs(seed)); auto R = [&](long n) { return long(rnd() % n); };
	start(set, rom, 0x7b);
	Sync b{"board"}, p{"VGA pins"}; map<pair<int, int>, long> taken; int ho = t->h_now, vo = t->v_now;
	watch = [&] {
		b.step(t->hs, t->vs); p.step(t->vga_hs, t->vga_vs);
		if (t->h_now != ho || t->v_now != vo) { taken[{t->v, t->h}]++; ho = t->h_now; vo = t->v_now; }
	};
	clk(FRAME * 4);
	int inh = 0, inv = 0, near = 0; uint32_t st = 0; bool osd = false;
	for (int i = 0; i < changes; i++) {
		int kind = R(4);
		clk(R(FRAME * 3 / 2));
		if (kind == 1) { bool o = t->hs; while (t->hs == o) clk(); clk(R(16)); near++; }            // beside an edge of HSync
		if (kind == 2) { bool o = t->vs; while (t->vs == o) clk(); clk(R(3000)); near++; }          // beside an edge of VSync
		if (kind == 3) { while (!t->vs) clk(); clk(R(8 * 3072)); while (!t->hs) clk(); clk(R(256)); near++; }   // both on
		if (seed >= 0) { uint32_t n; do n = R(256) << 16; while (n == st); status(st = n); }
		else switch (R(5)) {                                                                      // the other options, without the scandoubler
			case 3: file(254, {int(R(256)), int(R(256)), int(R(256)), 0}); break;
			case 4: t->osd = osd = !osd; clk(1); break;
			default: { static const uint32_t o[] = {2, 4, 8, 0x200, 0x400, 0x800, 0x2000}; status(st ^= o[R(7)]); }
		}
		inh += t->hs; inv += t->vs;
	}
	clk(FRAME * 20);
	printf("%s: %d changes (%d placed near a sync; HSync on at the end of %d, VSync of %d), %.1f s\n", set.c_str(), changes, near, inh, inv, now / double(S));
	b.print(); p.print();
	printf("  taken over at (V, H):"); int k = 0; for (auto &i : taken) if (k++ < 6) printf(" (%d, %d) x %ld", i.first.first, i.first.second, i.second);
	printf("  %zu places\n", taken.size());
	return 0;
}

// -------------------------------------------------- a run with a script
static int run(const string &set, const char *rom, long frames, const char *script, const string &out) {
	struct Ev { u64 at; string op; long a = 0, b = 0; }; vector<Ev> ev;
	{ ifstream f(script); string l; while (getline(f, l)) { stringstream s(l); Ev e; string x; if (!(s >> e.at >> e.op >> x)) continue; e.a = x == "osd" ? 1 : x == "button" ? 0 : strtol(x.c_str(), 0, 0); s >> e.b; e.at /= DIV; if (e.op == "pause") e.b /= DIV; ev.push_back(e); } }
	stable_sort(ev.begin(), ev.end(), [](const Ev &a, const Ev &b) { return a.at < b.at; });
	start(set, rom, 0x7b);
	auto open = [&](const char *e) { return fopen((out + e).c_str(), "w"); };
	FILE *o = open(".sum"), *w = open(".wr"), *pf = open(".pic"), *st = open(".stop");
	enum { CPU, RAM, PORT, SND, AY, MCU, AUDIO, N }; u64 h[N]; fill(h, h + N, H0);
	game = 0; u64 g0 = 0, pich = H0, still = 0; bool pvb = false, pram = false, pay = false, pstop = false, pwd = false;
	long cens = 0, dogs = 0, pics = 0, unsteady = 0, stills = 0;
	Sync b{"board"}, p{"VGA pins"};
	watch = [&] {
		b.step(t->hs, t->vs); p.step(t->vga_hs, t->vga_vs);
		bool stop = t->stop;
		if (stop != pstop) { fprintf(st, "%s %d %d\n", stop ? "stop" : "go", t->v, t->h); still = 0; }
		pstop = stop;
		bool vb = t->v >= 496 || t->v < 272;
		if (t->ce_pix && !vb) mix(pich, t->rgb | (u64)t->h << 32);
		if (vb && !pvb) {
			if (!stop) { fprintf(pf, "%016llx\n", (unsigned long long)pich); pics++; }
			else { stills++; if (still && still != pich) unsteady++; still = pich; }
			pich = H0;
		}
		pvb = vb;
		if (t->wd && !pwd) dogs++;
		pwd = t->wd;
		if (stop) return;
		if (t->cen) { cens++; mix(h[CPU], t->cpu_bus); mix(h[SND], t->snd_bus); }
		if (t->cen_mcu) mix(h[MCU], t->mcu_bus);
		if (t->ram_wr && !pram) mix(h[RAM], t->a << 8 | t->d);
		pram = t->ram_wr;
		if (t->out) { mix(h[PORT], (t->a & 255) << 8 | t->d); if ((t->a & 255) != 7) fprintf(w, "%ld W %02x %02x\n", cens, t->a & 255, t->d); }
		if (t->in_end) mix(h[PORT], (u64)t->a_out << 16);
		if (t->ay_wr && !pay) { mix(h[AY], (t->sa & 3) << 8 | t->sd); fprintf(w, "%ld S %x %02x\n", cens, t->sa & 3, t->sd); }
		pay = t->ay_wr;
		if (game % 1000 == 0) mix(h[AUDIO], t->audio);
		if (game - g0 >= FRAME) { g0 += FRAME; for (auto &i : h) { fprintf(o, "%016llx ", (unsigned long long)i); i = H0; } fprintf(o, "%02x\n", t->credits); }
	};
	size_t i = 0; uint32_t js = 0; u64 off = 0, up = 0; int how = -1; long pauses = 0;
	while (game < u64(frames) * FRAME + FRAME / 2) {
		if (how >= 0 && now >= off) { if (how) t->osd = 0; else { joy(js | 1 << 9); up = now + S / 100; } how = -1; }
		if (up && now >= up) { up = 0; joy(js); }
		if (i < ev.size() && game >= ev[i].at && !t->stop && !(ev[i].op == "pause" && (how >= 0 || up))) {
			Ev &e = ev[i++];
			if (e.op == "joy") joy(js = e.a);
			if (e.op == "mouse") mouse(e.a, e.b);
			if (e.op == "pause") { pauses++; how = e.a; off = now + max(e.b, how ? 1L : long(S / 80)); if (how) t->osd = 1; else { joy(js | 1 << 9); up = now + S / 100; } }
			continue;
		}
		clk();
	}
	printf("%s %s: %ld pictures, %.1f s of game time, %.1f s in all, %ld pauses, %ld still pictures, %ld of them unlike the one before, watchdog %ld, credits %d\n",
		set.c_str(), out.c_str(), pics, game / double(S), now / double(S), pauses, stills, unsteady, dogs, t->credits);
	b.print(); p.print();
	fclose(o); fclose(w); fclose(pf); fclose(st);
	return 0;
}

// -------------------------------------------------- coins
static int coin(const string &set, const char *rom, int way, int jobs, bool quick) {
	start(set, rom, way == 2 ? 0xfb : 0x7b);
	while (now < FRAME * 430) clk();
	while (!(t->v == 495 && t->h == 367)) clk();
	int c0 = t->credits; printf("%s, %d way: credits at the start %d, port 08 %02x\n", set.c_str(), way, c0, t->cont1); fflush(stdout);
	int running = 0; vector<pair<const char *, int>> B = {{"Coin", 6}};
	if (way == 2) B.push_back({"Coin 2", 10}); else if (!quick) B.push_back({"Service", 7});
	auto child = [&](function<void()> f) { if (running == jobs) { wait(0); running--; } running++; if (!fork()) { f(); fflush(stdout); _exit(0); } };
	for (auto b : B) {
		const uint32_t c = 1u << b.second, pb = 1 << 9, sb = 1 << 4;
		if (!quick) for (double len : {0.02, 0.1, 0.5, 2.0}) for (int k = 0; k < 10; k++) child([&, k, len] {
			clk(FRAME / 10 * k + 1000 + k * 37); int first = -1, m0 = t->cont3, meter = 0, mo = m0; u64 t0 = now; joy(c);
			watch = [&] { if (first < 0 && t->credits != c0) first = (now - t0) * 1000 / S; if (t->cont3 != mo) { meter++; mo = t->cont3; } };
			while (now < t0 + u64(len * S)) clk();
			joy(0); clk(S * 3 / 10);
			printf("%s %d way, %s, %.2f s, moment %d: %+d credits, after %d ms\n", set.c_str(), way, b.first, len, k, t->credits - c0, first);
		});
		if (!quick) continue;
		auto press = [c](double on, double off) { joy(c); clk(on * S); joy(0); clk(off * S); };
		auto pause = [pb](uint32_t j) { joy(j | pb); clk(S / 100); joy(j); clk(S / 20); };
		auto test = [&](const char *what, int want, function<void(int)> f) {
			for (int k = 0; k < 10; k++) child([&, k] { clk(FRAME / 10 * k + 1000); f(k); int g = t->credits - c0;
				printf("%s %d way, %s, %s, %d: %+d, expected %+d%s\n", set.c_str(), way, b.first, what, k, g, want, g == want ? "" : "  <<<"); });
		};
		test("two presses, 50 ms on, 50 ms off", 2, [&](int) { press(.05, .05); press(.05, .3); });
		test("two presses, 20 ms on, 20 ms off", 2, [&](int) { press(.02, .02); press(.02, .3); });
		test("four presses, 30 ms on, 30 ms off", 4, [&](int) { for (int i = 0; i < 4; i++) press(.03, .03); clk(S * .3); });
		test("pressed and released during a pause", 1, [&](int) { pause(0); press(.1, .1); pause(0); clk(S * .3); });
		test("menu opened as the button is released", 1, [&](int) { press(.1, 0); t->osd = 1; clk(S / 5); t->osd = 0; clk(S * .3); });
		test("pressed, menu opens, released in the menu", 1, [&](int k) { joy(c); clk(S / 200 * (k + 1)); t->osd = 1; clk(S / 5); joy(0); clk(S / 10); t->osd = 0; clk(S * .3); });
		test("pressed during a pause, released after it", 1, [&](int) { pause(0); joy(c); clk(S / 10); pause(c); clk(S / 2); joy(0); clk(S * .3); });
		test("coin, then Start pressed and released during a pause", 1, [&](int) { press(.1, .3); pause(0); joy(sb); clk(S / 10); joy(0); clk(S / 10); pause(0); clk(S * .3); });
		test("coin, then Start pressed during a pause, released after it", 0, [&](int) { press(.1, .3); pause(0); joy(sb); clk(S / 10); pause(sb); clk(S / 5); joy(0); clk(S * .3); });
		child([&] { for (int i = 0; i < 12; i++) press(.1, .25); clk(S / 2); printf("%s %d way, %s, twelve presses: %d credits, expected 9, port 08 %02x\n", set.c_str(), way, b.first, t->credits, t->cont1); });
		child([&] { joy(c); clk(S / 10); t->hard_reset = 1; clk(500); t->hard_reset = 0; clk(8 * S); int a = t->credits; joy(0); clk(S);
			printf("%s %d way, %s held through a reset for 8 s: %d credits, after the release %d, port 08 %02x\n", set.c_str(), way, b.first, a, t->credits, t->cont1); });
	}
	while (wait(0) > 0) {}
	return 0;
}

int main(int argc, char **argv) {
	string m = argc > 5 ? argv[1] : "";
	if (m == "pos") return pos(argv[2], argv[3], atoi(argv[4]), atoi(argv[5]));
	if (m == "run" && argc > 6) return run(argv[2], argv[3], atol(argv[4]), argv[5], argv[6]);
	if (m == "coin") return coin(argv[2], argv[3], atoi(argv[4]), atoi(argv[5]), argc > 6);
	fprintf(stderr, "see the top of test_robust.cpp\n"); return 2;
}
