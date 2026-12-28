// Play with random pauses and coins, buttons and board together: tb rom.bin pauses seed [0 = no pauses, 2 = the second one lasts 12 s, 3 4 = no pauses, that many times coin 1 or 2, held 0.02 to 2 s]
// Every coin must give one credit, every picture outside a pause its interrupt, and a pause may begin and end at one place only
#include "Vpause_top.h"
#include "Vpause_top___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <vector>
#define B(x) r->pause_top__DOT__board__DOT__##x
typedef long long ll;
int main(int c, char **v) {
	if (c < 4) return 2; std::vector<unsigned char> rom(0x12040); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	long want = atol(v[2]); srand(atoi(v[3])); int mode = c < 5 ? 1 : atoi(v[4]); bool with = mode == 1 || mode == 2, press = mode >= 3; std::vector<unsigned char> keep; long changed = 0, longest = 0; ll p0 = 0;
	auto *t = new Vpause_top; auto *r = t->rootp; t->eval(); t->reset = 1; t->pause = 0; t->joy = 0;
	auto tick = [&]() { bool a = t->cpu_step, b = t->snd_step; t->clk = t->cpu_clk = t->snd_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = a; t->snd_clk = b; t->eval(); };
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 20000; i++) tick(); t->reset = 0;
	const ll S = 12288000; auto &w = B(ram__DOT__mem);
	ll np = 6 * S, nc = 5 * S, coinup = 0, end = 0, stopclk = 0, waitst = 0; long pauses = 0, coins = 0, inp = 0, near_ = 0, credits = 0, spent = 0, games = 0, badplace = 0, pics = 0, nmi = 0, missed = 0, sndi = 0, active = 0, maxcr = 0; int slot = 0; long cr = 0; bool st = 0, on = 0; ll starts = 0, laststop = 0;
	bool pn = 0; ll held = 0, shortest = 1e12;
	for (ll i = 0; !end || i < end; i++) {
		if (!end && i >= np && with) { t->pause = !t->pause; pauses += t->pause; np = i + 1 + (t->pause && mode == 2 && pauses == 2 ? 12 * S : t->pause ? rand() % (S / 2) : S / 10 + rand() % S); laststop = i; if (!t->pause && pauses >= want) end = i + 6 * S; }
		if (press && !end && coins >= want && !coinup) end = i + 3 * S;
		if (!with && !press && !end && i > 6 * S + want * S * 85 / 100) end = i + 6 * S;
		if (press ? (!end && !coinup && coins < want && i >= nc) : (!end && i >= nc)) { slot = press ? mode - 3 : rand() & 1; t->joy |= 1 << (10 + slot); coinup = i + S / 50 + rand() % (press ? S * 198 / 100 : S / 2); held = std::max<ll>(held, coinup - i); shortest = std::min<ll>(shortest, coinup - i); coins++; if (t->stopped) inp++; nc = press ? coinup + S / 5 + rand() % (S / 2) : i + S / 2 + rand() % (S * 3);  }
		if (coinup && i >= coinup) { t->joy &= ~(3 << 10); coinup = 0; }
		int phase = i / (S / 10) % 8; unsigned keys = 0; if (i > 7 * S) { if (phase == 0) keys |= 1 << 4; if (phase == 4) keys |= 1 << 5; if (i / S % 5 < 2) keys |= 1 << 6; if (i / S % 10 == 7 && phase < 2 && (!press || i < 12 * S)) keys |= 1 << 8; } t->joy = (t->joy & (3 << 10)) | keys;
		bool here = B(stop_here), s0 = B(stop), pe = B(picture_end), en = B(nmi_on), n0 = B(m_nmi);
		tick(); if (s0 != (bool)B(stop) && !here) badplace++; if (B(stop)) stopclk++;
		if (B(stop) && !s0) p0 = i; if (B(stop) && i == p0 + 4) keep.assign(&w[0], &w[0] + 4096);   // a write of the last cycle lands one clock later
		 if (!B(stop) && s0) { longest = std::max<long>(longest, i - p0); for (int k = 0; k < 4096; k++) if (keep[k] != w[k]) { changed++; break; } }
		if (pe) { pics++; if (!en) { missed++; printf("no interrupt in picture %ld\n", pics); } else if (B(m_nmi) && !n0) nmi++; }
		if (pe) { int x = (w[0xf81] & 15) * 10 + (w[0xf80] & 15); if (x > cr) credits += x - cr; if (x < cr) { spent += cr - x; games++; } cr = x; if (x > maxcr) maxcr = x; }
	}
	printf("%ld pauses, %.1f s of %.1f s; begun or ended at another place than line 252 dot 0: %ld\n", pauses, stopclk / (double)S, end / (double)S, badplace);
	printf("longest pause %.1f s, pauses in which the memory changed %ld; coin buttons held %.2f to %.2f s\n", longest / (double)S, changed, shortest / (double)S, held / (double)S);
	printf("coins %ld (%ld put in during a pause), credits given %ld, used %ld in %ld games, left %ld, most %ld\n", coins, inp, credits, spent, games, cr, maxcr);
	printf("pictures of the game %ld, interrupts %ld, missed %ld (the first picture ends before the program has switched them on)\n", pics, nmi, missed);
	return badplace || changed || coins != credits || missed > 1 || nmi + missed != pics;
}
