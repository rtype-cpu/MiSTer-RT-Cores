// Pauses and picture positions.
//   tb pause rom.bin seconds out_prefix pauses=<n> [seed=] [two=1] [dsw2=] press=<ms of game time>:<name>:<ms>[,...]
//     writes every write to the chips, coin interrupt and a sum of the RAM at each picture, with the cycle of the game
//     (which stands still in a pause), so that runs with and without pauses can be compared
//   tb pos <rate> [changes] [shorter]
//     all 256 positions, then changes at random moments: line and picture pulses must stay whole
#include "Vcocoloco_game.h"
#include "Vcocoloco_game___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
typedef unsigned char u8; typedef long long ll; typedef unsigned long long u64;
#define B(x) r->cocoloco_game__DOT__board__DOT__##x
static Vcocoloco_game *t; static ll clk = 0; static const ll LN = 320 * DOT;    // clocks per line
static void tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++; }
struct Sync {    // looks at the sync pulses at every clock
	bool ph = 1, pv = 1, seen = 0; ll n = 0, hr = -1, vr = -1; ll hpmin = 1 << 30, hpmax = 0, hwmin = 1 << 30, hwmax = 0, vpmin = 1 << 30, vpmax = 0, vwmin = 1 << 30, vwmax = 0, hs = 0, vs = 0, inpic = 0, off = 0, b0 = -1, a0 = -1, front = -1, back = -1, act = -1, vary = 0; bool pb = 1; void set(ll &x, ll y) { if (x >= 0 && x != y) vary++; x = y; }
	void clear() { bool a = ph, b = pv; *this = Sync(); ph = a; pv = b; }
	void dot() { n++; bool h = t->hsync, v = t->vsync;
		if (h && !ph) { hs++; if (hr >= 0) { hpmin = std::min(hpmin, n - hr); hpmax = std::max(hpmax, n - hr); } hr = n; }
		if (!h && ph && hr >= 0) { hwmin = std::min(hwmin, n - hr); hwmax = std::max(hwmax, n - hr); }
		if (v && !pv) { vs++; if (n != hr) off++; if (vr >= 0) { vpmin = std::min(vpmin, n - vr); vpmax = std::max(vpmax, n - vr); } vr = n; }
		if (!v && pv && vr >= 0) { vwmin = std::min(vwmin, n - vr); vwmax = std::max(vwmax, n - vr); }
		if ((h || v) && !t->hblank && !t->vblank) inpic++; bool b = t->hblank; if (b && !pb && a0 >= 0) { set(act, n - a0); b0 = n; } if (h && !ph && b0 >= 0) set(front, n - b0); if (!b && pb) { if (hr >= 0) set(back, n - hr); a0 = n; } pb = b; ph = h; pv = v; }
	void print(FILE *f) { fprintf(f, "line pulses %lld: %.2f to %.2f dots apart, %.2f to %.2f wide; picture pulses %lld: %.3f to %.3f lines apart, %.3f to %.3f wide; not at a line pulse %lld; dots of a pulse inside the picture %lld\n", hs, hpmin / (double)DOT, hpmax / (double)DOT, hwmin / (double)DOT, hwmax / (double)DOT, vs, vpmin / (double)LN, vpmax / (double)LN, vwmin / (double)LN, vwmax / (double)LN, off, inpic); }
};
int main(int argc, char **argv)
{
	t = new Vcocoloco_game; auto *r = t->rootp; Sync s;
	if (argc > 2 && !strcmp(argv[1], "pos")) {
		int rate = atoi(argv[2]), L = rate == 1 ? 312 : 280, bad = 0; ll F = LN * L; long ch = argc > 3 ? atol(argv[3]) : 3000; std::mt19937 g(7);
		t->rate = rate; t->shorter = argc > 4 && atoi(argv[4]); t->reset = 1; for (int i = 0; i < 100; i++) tick(); t->reset = 0;
		auto dots = [&](ll n) { while (n--) { tick(); s.dot(); } };
		for (int v = 0; v < 16; v++) for (int h = 0; h < 16; h++) {
			t->h_adj = h; t->v_adj = v; dots(2 * F); s.clear(); dots(3 * F); if (!v && (!h || h == 7 || h == 8)) printf("H %d: picture %.2f us, then %.2f us to the line pulse, %.2f us from its start to the picture (%lld changes)\n", (h ^ 8) - 8, s.act / (5.0 * DOT), s.front / (5.0 * DOT), s.back / (5.0 * DOT), s.vary);
			if (s.hs != 3 * L || s.vs != 3 || s.hpmin != LN || s.hpmax != LN || s.hwmin != 24 * DOT || s.hwmax != 24 * DOT || s.vpmin != F || s.vpmax != F || s.vwmin != 3 * LN || s.vwmax != 3 * LN || s.act < 0 || s.off || s.inpic) { bad++; printf("H %d V %d: ", (h ^ 8) - 8, (v ^ 8) - 8); s.print(stdout); }
		}
		printf("rate %d: 256 positions, %d with a fault\n", rate, bad); s.clear();
		for (long i = 0; i < ch; i++) { dots(F / 2 + g() % (2 * F)); for (int k = g() % 97; k; k--) { tick(); s.dot(); } if (argc > 5 && !(g() % 4)) t->shorter = !t->shorter; int w = g() % 3; if (w != 1) t->h_adj = i & 1 ? g() & 15 : (t->h_adj + (g() & 1 ? 1 : 15)) & 15; if (w) t->v_adj = i & 1 ? g() & 15 : (t->v_adj + (g() & 1 ? 1 : 15)) & 15; }
		dots(2 * F); printf("rate %d: %ld changes while running: ", rate, ch); s.print(stdout); return 0;
	}
	std::map<std::string, std::string> o; for (int i = 5; i < argc; i++) { std::string a = argv[i]; size_t e = a.find('='); o[a.substr(0, e)] = a.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(12288); FILE *f = fopen(argv[2], "rb"); if (!f || fread(rom.data(), 1, 12288, f) != 12288) return 2; fclose(f);
	ll end = atoll(argv[3]) * 1250000; std::string p = argv[4]; FILE *log = fopen((p + ".log").c_str(), "w"), *res = fopen((p + ".txt").c_str(), "w");
	struct P { ll on, off; int bit; }; std::vector<P> ps; const std::string K = "rldubstcq";
	{ std::istringstream q(o["press"]); std::string a; while (std::getline(q, a, ',')) { char n[16]; ll b, l; if (sscanf(a.c_str(), "%lld:%15[^:]:%lld", &b, n, &l) != 3) return 3; ps.push_back({b * 1250, (b + l) * 1250, (int)K.find(n[0]) + (n[1] == '2' ? 16 : 0)}); } }
	std::mt19937 g(num("seed", 1)); long want = num("pauses", 0), done = 0, coins = 0, nmi = 0, pics = 0, vb = 0; bool raw = 0, ph = 0, pc = 0, pg = 0; ll next = 6 * 10000000LL, cyc = 0, part = 0, hl0 = 0, whole = 0, nd = 0;
	t->two_sticks = num("two", 0); t->dsw1 = num("dsw1", 0xf0, 16); t->dsw2 = num("dsw2", 0x10, 16); t->reset = 1;
	for (int i = 0; i < 12288; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; t->reset = 0;
	auto &ram = B(ram__DOT__mem); ll gap = want ? (end * 8 - 7 * 10000000LL) / want : 0;    // pauses spread over the play
	while (cyc < end) {
		// the pause button, at any clock
		if (want && clk >= next) { raw = !raw; t->pause = raw; next = clk + (raw ? 50000 + (ll)(g() % 6000000) : 100000 + (ll)(g() % (2 * gap - 200000))); if (raw) nd++; }
		bool halted = B(halted);
		if (halted && !ph) { done++; hl0 = clk; } if (!halted && ph && (clk - hl0) % (LN * 312) == 0) whole++; ph = halted;
		if (B(ce_cpu)) {
			int j = 0, k = 0; for (auto &x : ps) if (cyc >= x.on && cyc < x.off) (x.bit < 16 ? j |= 1 << x.bit : k |= 1 << (x.bit - 16)); t->joy1 = j; t->joy2 = k;
			unsigned a = B(a); if (B(cpu_we) && a >= 0x4000) fprintf(log, "W %lld %04x %02x\n", cyc, a, B(cpu_do)); if (a == 0xfffa && !B(cpu_we)) { nmi++; fprintf(log, "N %lld\n", cyc); }
			cyc++;
		}
		bool ce = t->ce_pix; tick(); bool c = t->rootp->cocoloco_game__DOT__coin != 0; if (c && !pc) coins++; pc = c;
		s.dot(); if (!ce) continue;
		bool e = B(gv) >> 8; if (e && !pg && !B(halted)) { pics++; u64 q = 1469598103934665603ull; for (int i = 0; i < 0x4000; i++) q = (q ^ ram[i]) * 1099511628211ull; fprintf(log, "F %lld %016llx\n", cyc, q); } pg = e;
	}
	fprintf(res, "%.1f s of play, %.1f s in all; pause pressed %lld times, game stopped %ld times (%ld of them for whole pictures); coins %ld, coin interrupts %ld, pictures %ld\n", cyc / 1.25e6, clk / 1e7, nd, done, whole, coins, nmi, pics); s.print(res); fclose(res); fclose(log); return 0;
}
