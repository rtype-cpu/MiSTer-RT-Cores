// reset_tb rom.bin seed lf resets heavy [tile file] : does the game come up after every reset, with the SDRAM busy at random?
// Resets come in pairs: one in the running game, then one 0 to 130 pictures after a start. After each one that counts: 170 pictures, in which
// the title has to be the one of an undisturbed start. heavy = 0: up to 4 refreshes in a row; the picture must stay right, too.
// heavy = 1: up to 40 in a row, more than the picture can stand (its words must be right all the same). heavy = 2: no delays.
// A picture in which the title changes can hold a half written state, by the moment of the reset; so single ones may differ, between two right ones.
// The sums at the end of each line (tile memories and pictures of all 170) have to be the same with and without delays for the same seed.
#include "Vemu_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>
#include <set>
#include <vector>
typedef unsigned long long u64;
int main(int c, char **v) {
	auto *t = new Vemu_top; int seed = atoi(v[2]), lf = atoi(v[3]), n = atoi(v[4]), heavy = atoi(v[5]); std::mt19937 g(seed), gb(seed + 1000); auto rnd = [&](long a, long b) { return a + (long)(g() % (unsigned long)(b - a)); }; const long F = 801720;
	std::vector<unsigned char> rom(0x78000); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	FILE *dump = c > 6 ? fopen(v[6], "wb") : nullptr;     // tile memory of every picture
	long clk = 0, words = 0, wrong = 0, mw = 0, mbad = 0, sw = 0, sbad = 0, refs = 0, wait_n = 0, waits = 0, waitsum = 0, waitmax = 0, mack = 0, sack = 0, swr = 0, pics = 0; int burst = 0, rest = 0, longest = 0; bool on = true, chk = false, pi = false, pr = false, pm = false, ps = false, pv = false; u64 ph = 0; std::vector<u64> P, V;
	auto tick = [&]() {
		if (heavy == 2) on = false; bool ce = t->ce, idle = t->d_idle, ref = t->d_ref; t->busy = 0;
		if (ref && !pr) { refs++; burst++; if (burst > longest) longest = burst; if (on && (heavy ? burst < 40 && gb() % 16 : burst < 4 && gb() % 2)) t->busy = 1; } if (!ref && !idle) burst = 0; pr = ref;
		if (rest) rest--; else if (on && idle) { if (gb() % (heavy ? 32 : 2) == 0) t->busy = 1; if (!heavy) rest = 24; }     // a row begins; it goes on from within the refresh
		if (t->d_grd) { if (!t->d_gok) wait_n++; else { waits++; waitsum += wait_n; if (wait_n > waitmax) waitmax = wait_n; wait_n = 0; } }
		if (chk && t->d_ce && t->d_mrd) { mw++; if (t->d_md != rom[t->d_ma]) if (mbad++ < 5) printf("main program: wrong byte at %04x: %02x not %02x, clock %ld\n", t->d_ma, t->d_md, rom[t->d_ma], clk); }
		if (chk && t->d_ce && t->d_srd) { sw++; if (t->d_sd != rom[0x10000 + t->d_sa]) if (sbad++ < 5) printf("sound program: wrong byte at %04x: %02x not %02x, clock %ld\n", t->d_sa, t->d_sd, rom[0x10000 + t->d_sa], clk); }
		if (chk && t->d_gok && (t->d_tile || (t->d_spr && t->d_st9))) { const unsigned char *p = &rom[0x18000 + 4 * t->d_want]; unsigned w = p[0] | p[1] << 8 | p[2] << 16 | (unsigned)p[3] << 24; words++; if (w != t->d_gq) if (wrong++ < 5) printf("wrong picture word %05x\n", t->d_want); }
		if (t->d_mack && !pm) mack++; pm = t->d_mack; if (t->d_sack && !ps) sack++; ps = t->d_sack; if (t->d_swr) swr++;
		if (ce && t->de) ph = (ph ^ t->rgb) * 1099511628211ULL + 7;
		if (t->vs && !pv && chk) { u64 h = 7; for (int i = 0; i < 2048; i++) { t->pk = i; t->eval(); h = (h ^ t->pk_vram) * 1099511628211ULL; if (dump) fputc(t->pk_vram, dump); } P.push_back(ph); V.push_back(h); ph = 0; pics++; } pv = t->vs;
		t->clk = 1; t->eval(); t->clk = 0; t->eval(); clk++; };
	auto run = [&](long k) { for (long i = 0; i < k; i++) tick(); };
	auto look = [&](const char *s) { long b = 0; for (int i = 0; i < 0xC000; i++) { t->pk = i; t->eval(); b += t->pk_main != rom[i]; } long b2 = 0; for (int i = 0; i < 0x8000; i++) { t->pk = i; t->eval(); b2 += t->pk_snd != rom[0x10000 + i]; } long b3 = 0; for (int i = 0; i < 0x30000; i++) { t->pk = i; t->eval(); b3 += t->pk_gfx != (rom[0x18000 + 2 * i] | rom[0x18001 + 2 * i] << 8); }
		printf("%s: bytes unlike the ROM: main program %ld of 49152, sound program %ld of 32768, pictures (words) %ld of 196608\n", s, b, b2, b3); fflush(stdout); };
	t->locked = 0; for (int i = 0; i < 50; i++) tick(); t->locked = 1;
	auto wr = [&](int idx, long a, int d) { t->dl = 1; t->idx = idx; while (t->waitq) tick(); t->adr = a; t->dat = d; t->wr = 1; tick(); t->wr = 0; tick(); tick(); };
	wr(1, 0, lf); t->dl = 0; for (int i = 0; i < 20; i++) tick();
	for (size_t i = 0; i < rom.size(); i++) wr(0, i, rom[i]); while (t->waitq) tick(); t->dl = 0; for (int i = 0; i < 100; i++) tick();
	wr(254, 0, lf ? 0xDA : 0xFA); wr(254, 1, lf ? 0xF5 : 0xFF); t->dl = 0; look("after loading"); while (t->vs) tick(); while (!t->vs) tick();
	auto rst = [&]() { int k = rnd(0, 3); long len = rnd(0, 2) ? rnd(1, 40) : rnd(40, F); if (k == 0) t->RESET = 1; else if (k == 1) t->buttons = 2; else t->status[0] |= 1; run(len); t->RESET = 0; t->buttons = 0; t->status[0] &= ~1u; };
	// the start to compare with: no delays
	on = false; t->RESET = 1; run(1000); t->RESET = 0; chk = true; run(F * 230); std::set<u64> RP(P.begin() + 130, P.end()), RV(V.begin() + 130, V.end()); std::set<u64> early(V.begin(), V.begin() + 60); int same = 0; for (u64 x : RV) same += early.count(x);
	printf("undisturbed start: %zu different pictures and %zu tile memories from picture 130 to 230, %d of them also before picture 60; interrupts main %ld, sound %ld, sound chip writes %ld\n", RP.size(), RV.size(), same, mack, sack, swr); fflush(stdout); on = true; longest = 0; waits = waitsum = waitmax = wait_n = refs = 0;
	long up = 0, start = 0, start_up = 0, pg = 0, pt = 0, m0 = 1e9, m1 = 0, s0 = 1e9, s1 = 0, w0 = 1e9, w1 = 0;
	for (int i = 0; i < n; i++) {
		bool st = i & 1; if (st) { rst(); run(rnd(1, F * 130)); start++; } else run(rnd(1, F * 60));
		rst(); P.clear(); V.clear(); mack = sack = swr = 0; run(F * 170); int gv = 0, gp = 0; for (size_t k = 140; k < V.size(); k++) { gv += RV.count(V[k]); gp += RP.count(P[k]); } int all = V.size() - 140;
		bool single = true; for (size_t k = 140; k + 1 < V.size(); k++) if (!RV.count(V[k]) && !RV.count(V[k + 1])) single = false; u64 sv = 7, sp = 7; for (u64 x : V) sv = (sv ^ x) * 1099511628211ULL; for (u64 x : P) sp = (sp ^ x) * 1099511628211ULL;
		bool ok = gv >= all - 4 && single && mack >= 70 && sack > 200; up += ok; if (st) start_up += ok; pg += gp; pt += all; m0 = std::min(m0, mack); m1 = std::max(m1, mack); s0 = std::min(s0, sack); s1 = std::max(s1, sack); w0 = std::min(w0, swr); w1 = std::max(w1, swr);
		printf("reset %d%s: %s; title in %d, picture right in %d of %d; interrupts %ld %ld; sums %016llx %016llx\n", i, st ? " during start-up" : "", ok ? "up" : "NOT UP", gv, gp, all, mack, sack, sv, sp); fflush(stdout);
	}
	look("at the end");
	printf("RESULT %s seed %d %s: came up %ld of %d, of these during start-up %ld of %ld; main program %ld bytes, %ld wrong; sound program %ld, %ld wrong; picture words %ld, %ld wrong; pictures of the title right %ld of %ld\n", lf ? "ladyfrog" : "toucheme", seed, heavy == 2 ? "none" : heavy ? "heavy" : "mild", up, n, start_up, start, mw, mbad, sw, sbad, words, wrong, pg, pt);
	if (dump) fclose(dump);
	printf("  after a reset, 170 pictures: main interrupts %ld-%ld, sound interrupts %ld-%ld, sound chip writes %ld-%ld; %ld refreshes, longest row %d; clocks until a word came: %.1f on average, %ld at most; SDRAM rule faults %d; %ld pictures in all\n", m0, m1, s0, s1, w0, w1, refs, longest, (double)waitsum / waits, waitmax, t->d_bad, pics); return 0;
}
