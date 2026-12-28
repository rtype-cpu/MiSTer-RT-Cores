// chk_tb rom.bin mode out seed lf frames [dsw1 dsw2] : checks with random moments, the core's own timing, inputs through the MiSTer controls
//   mode ref    play with random inputs; OUT = one line per picture of the game: hash of all memory and of all writes to the sound chips so far
//   mode pause  the same play with 100 random pauses and one of 610 pictures; coins of the play go in during a pause where there is one. OUT must equal that of ref
//   mode coin   60 coins of 0.02 to 2 s at random moments, on both controllers in turn; counts what the program adds to its credits
// All modes: rgb, blanking and sync have to stand still from 3 clocks before the pixel clock to 3 after it
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef unsigned long long u64;
static u64 mix(u64 h, u64 x) { h ^= x; h *= 0x100000001b3ULL; return h ^ (h >> 29); }
int main(int c, char **v) {
	std::string mode = v[2]; int seed = atoi(v[4]), lf = atoi(v[5]); long frames = atol(v[6]); auto *t = new Vtop; auto *r = t->rootp; const long F = 801720;
	std::vector<unsigned char> rom(0x78000); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	t->dsw1 = c > 7 ? strtol(v[7], 0, 0) : lf ? 0xDA : 0xFA; t->dsw2 = c > 8 ? strtol(v[8], 0, 0) : lf ? 0xF5 : 0xFF; t->p1 = t->sys = 255; t->spr_high = lf; t->use_joy = 1;
	long clk = 0, still = 0, moved = 0; u64 h4[8] = {0}; int since = 99;
	auto tick = [&]() { bool ce = t->ce_pix; t->clk = 0; t->ck = 0; t->eval(); t->ck = t->d_en; t->clk = 1; t->eval(); clk++;
		u64 o = (u64)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; memmove(h4 + 1, h4, 56); h4[0] = o;      // h4[k] = k edges ago
		if (ce) since = 0; else since++;
		if (since == 3) { bool ok = true; for (int k = 0; k < 7; k++) ok &= h4[k] == h4[0]; (ok ? still : moved)++; } };
	t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; do tick(); while (!t->d_vbl_tick); for (int i = 0; i < 1000; i++) tick(); t->reset = 0; still = moved = 0;
	std::mt19937 g(seed); auto rnd = [&](long a, long b) { return a + (long)(g() % (unsigned long)(b - a)); };
	FILE *out = fopen(v[3], "w"); long gf = 0, off = 0; u64 wh = 1469598103934665603ULL; long nw = 0; bool sw = 0; const int cr = lf ? 0xAEE : 0xD68; auto credit = [&]() { return B(ram__DOT__mem)[cr] | B(ram__DOT__mem)[cr + 1] << 8; };
	if (mode == "coin") {
		int added = 0, taken = 0, old = 0, n = 0, bad = 0; long next = F * 130 + rnd(0, F), end = 0; bool on = false; double sec = 0; int first = 1; std::vector<int> per(1, 0);
		auto look = [&]() { int x = credit(); if (x != old) { if (gf > 100) { if (x == old + 1) added++; else if (x == old - 1) taken++; else { printf("credits %d to %d at picture %ld\n", old, x, gf); bad++; } } old = x; } };
		while (n < 60 || on || clk < end + F * 60) { tick(); if (clk % 3060 == 0) look();
			if (!on && n < 60 && clk >= next) { on = true; sec = exp(log(0.02) + (log(2.0) - log(0.02)) * rnd(0, 10000) / 10000.0); if (n % 6 == 0) sec = 0.02; if (n % 10 == 9) sec = 2; (n & 1 ? t->joy_1 : t->joy_0) |= 128; end = clk + (long)(sec * 48e6); fprintf(out, "press %d pad %d at %.4f s for %.3f s, credits before %d\n", n + 1, n & 1, clk / 48e6, sec, old); }
			if (on && clk >= end) { on = false; (n & 1 ? t->joy_1 : t->joy_0) &= ~128; n++; next = end + rnd(48000, n % 5 == 0 ? F * 2 : F * 90); }
			if (t->d_frame) { gf++; if (gf % 600 == 400) t->joy_0 |= 32; if (gf % 600 == 406) t->joy_0 &= ~32; if (gf > 600) { if (gf % 23 == 0) t->joy_0 = (t->joy_0 & ~31) | (1 << rnd(0, 5)); } } }
		printf("coins: %d presses, %d credits added, %d taken by starts, %d other changes, %ld pictures\n", n, added, taken, bad, gf);
		fprintf(out, "added %d taken %d\n", added, taken);
	} else {
		struct E { long k, o; int joy0, joy1; }; std::vector<E> ev; int j = 0;                 // the play: same for ref and pause
		for (long k = 130; k < frames; k += rnd(6, 24)) { if (k < 300 && rnd(0, 3)) continue; j = 1 << rnd(0, 5); if (rnd(0, 3) == 0) j |= 16; ev.push_back({k, rnd(1000, F - 1000), j, 0}); }
		for (long k : {320L, 350L, 700L, 1000L, 1300L, 1600L}) { ev.push_back({k, rnd(1000, F - 1000), -32, 0}); ev.push_back({k + 5, rnd(1000, F - 1000), -1, 0}); }
		std::sort(ev.begin(), ev.end(), [](const E &a, const E &b) { return a.k != b.k ? a.k < b.k : a.o < b.o; }); size_t ei = 0;
		std::vector<long> coin; for (long k = 140; k < frames - 20; k += rnd(16, 90)) coin.push_back(k);                // coin k: before tick k + 1
		std::mt19937 q(seed + 1000); auto rq = [&](long a, long b) { return a + (long)(q() % (unsigned long)(b - a)); };
		std::map<long, long> ps; if (mode == "pause") { ps[rq(300, frames - 50)] = 610; while (ps.size() < 101) { long k = rq(100, frames - 10); if (rq(0, 3) == 0 && !coin.empty()) k = coin[rq(0, coin.size())] - 1; if (!ps.count(k)) ps[k] = rq(0, 6); } }
		size_t ci = 0; int held = 0; long pend = -1, coin_on = -1, coin_off = -1; long stops = 0, inpause = 0, npause = 0; int base = 0, start = 0;
		auto sample = [&]() { u64 h = 1469598103934665603ULL; auto add = [&](const unsigned char *p, int n) { for (int i = 0; i < n; i++) h = mix(h, p[i]); };
			add(&B(ram__DOT__mem)[0], 8192); add(&B(video__DOT__vram__DOT__mem)[0], 2048); add(&B(video__DOT__obj_ram__DOT__mem)[0], 256); add(&B(sram__DOT__mem)[0], 2048);
			fprintf(out, "%ld %016llx %016llx %ld credits %d\n", gf, h, wh, nw, credit()); };
		long wall = 0;
		// a pause of pictures n asked at a random moment of game picture k: it starts at the next blanking. n = 0: asked and gone again within the picture
		long pk = -1, pn = 0, p_at = 0, an = 0, a_at = 0; bool last = false;
		auto newpic = [&]() { last = pk == gf - 1 && pk >= 0 && pn > 0; auto it = ps.find(gf); if (it != ps.end()) { pk = gf; pn = it->second; p_at = rq(1000, F - 1000); npause++; } else pk = -1;
			coin_on = -1; if (ci < coin.size() && coin[ci] == gf) { ci++; coin_on = last ? -2 : rq(1000, F / 2); } };
		newpic();
		while (gf < frames) {
			if (!t->pause && pk == gf && off == p_at) { t->pause = 1; wall = 0; an = pn; a_at = p_at; }
			if (t->pause) { wall++; if (wall == (an ? an * F - 5000 + (F - a_at) : 600)) t->pause = 0; }
			while (ei < ev.size() && (ev[ei].k < gf || (ev[ei].k == gf && ev[ei].o <= off))) { int x = ev[ei++].joy0; if (x == -32) start = 32; else if (x == -1) start = 0; else base = x; }
			t->joy_0 = base | start | held;
			if (coin_on >= 0 && off == coin_on) { held = 128; coin_off = clk + rq(1000, F / 3); }
			if (held && clk >= coin_off) held = 0;
			tick();
			bool stop = B(stop);
			if (stop) { stops++; if (coin_on == -2) { coin_on = -1; held = 128; coin_off = clk + rq(1000, F); inpause++; } }
			bool w = t->d_s_wr; if (w && !sw) { wh = mix(wh, (u64)(gf * F + off) << 24 ^ t->d_sa << 8 ^ t->d_sdout); nw++; } sw = w;
			if (!stop) off++;
			if (t->d_frame) { gf++; off = 0; sample(); newpic(); }
		}
		printf("%s: %ld pictures of the game, %ld pauses, %.2f pictures stopped, %ld coins put in while stopped, credits at the end %d\n", mode.c_str(), gf, npause, (double)stops / F, inpause, credit());
	}
	printf("picture steady around the pixel clock: %ld of %ld\n", still, still + moved); fclose(out); return 0;
}
