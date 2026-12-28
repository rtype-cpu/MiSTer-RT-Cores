// Checks before a run on a cabinet. Board and controls together, the board's own timing
//   tb_final rom.bin sync  <changes> <seed>             random H/V Position changes: every sync pulse, in clocks
//   tb_final rom.bin play  <pictures> <pauses> <seed> <sticks.txt> <out>   the game's doings for each picture of game time; compare with pauses 0
//   tb_final rom.bin coins <out>                         both coin buttons, 0.02 to 2 s
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <string>
#include <vector>
#define B(x) t->rootp->top__DOT__board__DOT__##x
typedef unsigned long long u64;
#ifndef DOT
#define DOT 3
#endif
const long PIC = 384L * 264 * DOT, CYC = 76032;     // clocks and processor cycles of a picture
Vtop *t; long edge = 0, edgebad = 0;
static void tick() {
	bool k = t->cpu_step, ce = t->ce_pix; unsigned p = t->prom_q | t->hblank << 8 | t->vblank << 9;
	t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = k; t->eval();
	if (ce) { edge++; if ((p & 255) != t->prom_q) edgebad++; }
}
static void mix(u64 &h, u64 v) { h = (h ^ v) * 1099511628211ULL; h ^= h >> 29; }
int main(int c, char **v) {
	t = new Vtop; std::vector<unsigned char> rom(0x14020); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 9000; i++) tick();
	B(timing__DOT__h) = 2; B(timing__DOT__v) = 240; B(pdiv) = 0; B(cacc) = 0; B(half) = 0; t->reset = 0; edge = edgebad = 0;
	std::string m = v[2];
	if (m == "sync") {
		int left = atoi(v[3]), want = left; std::mt19937 r(atoi(v[4])); long k = 0, next = PIC, hr = -1, vr = -1, hn = 0, vn = 0, hbad = 0, vbad = 0, pbad = 0, pic = 0, inh = 0, inv = 0; bool hs = 0, vs = 0; long hp0 = 1e9, hp1 = 0, vp0 = 1e9, vp1 = 0, end = 0;
		while (!end || k < end) {
			if (left && k >= next) {      // one third at any time, one third inside a line's sync, one third inside the picture's
				int w = left % 3; if (w == 0 || (w == 1 && t->hsync) || (w == 2 && t->vsync)) { inh += t->hsync; inv += t->vsync; unsigned a = t->h_adj | t->v_adj << 4, b; do b = r() & 255; while (b == a); t->h_adj = b & 15; t->v_adj = b >> 4; left--; next = k + 1 + r() % (PIC * 3 / 2); if (w == 1) next += r() % (32 * DOT); if (!left) end = k + 3 * PIC; }
			}
			tick(); k++;
			if (t->hsync != hs) { if (t->hsync) { if (hr >= 0) { long p = k - hr; hp0 = std::min(hp0, p); hp1 = std::max(hp1, p); } hr = k; } else if (hr >= 0) { hn++; if (k - hr != 32 * DOT) hbad++; } hs = t->hsync; }
			if (t->vsync != vs) { if (t->vsync) { if (vr >= 0) { long p = k - vr; vp0 = std::min(vp0, p); vp1 = std::max(vp1, p); } vr = k; } else if (vr >= 0) { vn++; if (k - vr != 8L * 384 * DOT) vbad++; } vs = t->vsync; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) pbad++;
		}
		printf("%d changes (%ld inside a line sync, %ld inside a picture sync), %ld pictures: %ld line syncs, %ld of wrong length; %ld picture syncs, %ld of wrong length; sync inside the picture: %ld clocks\n", want, inh, inv, k / PIC, hn, hbad, vn, vbad, pbad);
		printf("lines %.0f expected; from sync to sync %.1f to %.1f dots, pictures %.3f to %.3f lines\n", k / 384. / DOT, hp0 / (double)DOT, hp1 / (double)DOT, vp0 / 384. / DOT, vp1 / 384. / DOT); return 0;
	}
	long cyc = 0, k = 0;
	if (m == "play") {
		long pics = atol(v[3]); int np = atoi(v[4]); std::mt19937 r(atoi(v[5])); FILE *o = fopen(v[7], "w");
		std::multimap<long, std::pair<int, unsigned>> s; std::vector<std::pair<long, long>> coin; long down[2] = {-1, -1};
		{ FILE *g = fopen(v[6], "r"); long a; int p; unsigned b; while (g && fscanf(g, "%ld %d %x", &a, &p, &b) == 3) { a = a * CYC + 40000; s.insert({a, {p, b}}); if (p != 2) { if (b & 0x2800) down[0] = a; else if (down[0] >= 0) { coin.push_back({down[0], a}); down[0] = -1; } } } }
		std::map<long, int> pa; int inc = 0;       // cycle of the request, length in pictures. Never two in one picture
		auto add = [&](long at) { long q = at / CYC; for (auto &x : pa) if (labs(x.first / CYC - q) < 2) return false; pa[at] = 1 + r() % 12; return true; };
		if (np) { for (auto &x : coin) if (add(x.first + r() % (x.second - x.first))) inc++; while ((int)pa.size() < np) add(100 * CYC + (long)(r() / 4294967296. * (pics - 110) * CYC)); }
		u64 h = 14695981039346656037ULL, hp = h, pic = h; long pn = 0, paused = 0, clr = 0; long bucket = 0; unsigned j1 = 0, j2 = 0, jp = 0, jc = 0; int seen = 0; bool vb = 1, dirty = false, old = false; long rel = -1; std::vector<u64> ph; int phn = 0;
		while (cyc < pics * CYC) {
			if (!t->halt) { auto q = s.begin(); while (q != s.end() && q->first <= cyc) { (q->second.first == 1 ? jp : q->second.first == 2 ? j2 : jc) = q->second.second; j1 = jp | jc; s.erase(q); q = s.begin(); t->joy1 = j1; t->joy2 = j2; }
				if (!t->pause_in && !pa.empty() && pa.begin()->first <= cyc) { t->pause_in = 1; rel = k + pa.begin()->second * PIC - (long)(r() % PIC); pa.erase(pa.begin()); } }
			else if (t->halt && t->pause_in) { if (!old) { old = true; pn++; rel = std::max(rel, k + PIC / 2); } if (k >= rel) { t->pause_in = 0; t->joy1 = j1; t->joy2 = j2; } else if (k % 50000 == 0) { t->joy1 = r() & 0x1ffff; t->joy2 = r() & 0x1ffff; } }   // stick, coin and other buttons at random while it stands
			if (t->halt) { paused++; dirty = true; } else old = false;
			if (B(cen_p)) { cyc++; mix(h, B(mix)); if (cyc / CYC != bucket) { u64 q = h; for (int i = 0; i < 2048; i++) mix(q, B(ram__DOT__mem)[i]); fprintf(o, "g %ld %016llx %02x\n", bucket, q, B(ram__DOT__mem)[6]); bucket = cyc / CYC; } }
			if (B(mwr)) mix(h, cyc * 4ULL << 24 | B(ma) << 8 | B(mdo)); if (B(iow)) mix(h, (cyc * 4ULL + 1) << 24 | (B(ma) & 255) << 8 | B(mdo));
			bool ce = t->ce_pix, hb = t->hblank, w = t->vblank; unsigned d = t->prom_q | t->mark1 << 8 | t->mark2 << 12;
			tick(); k++;
			if (ce && !hb && !w) mix(pic, d);
			if (ce && w && !vb) { fprintf(o, "p %ld %016llx %d\n", cyc / CYC, pic, dirty); pic = 14695981039346656037ULL; dirty = false; } if (ce) vb = w;
		}
		fclose(o); printf("%s: %ld pictures of game time, %ld pauses (%d of them asked for during a coin press), %.1f pictures long together; picture before and after the ce_pix edge: %ld of %ld differ\n", v[7], pics, pn, inc, paused / (double)PIC, edgebad, edge); return 0;
	}
	// coins
	const double SEC = 6144000. * DOT; auto run = [&](double s) { for (long n = (long)(s * SEC); n > 0; n--) tick(); }; auto credit = [&] { return (int)B(ram__DOT__mem)[6]; };
	std::mt19937 r(5); run(4); FILE *o = fopen(v[3], "w"); int all = 0, good = 0; double len[] = {.02, .1, .5, 2};
	for (int slot = 0; slot < 2; slot++) for (int l = 0; l < 4; l++) for (int i = 0; i < (l ? 2 : 12); i++) {
		run(r() % 1000 / 60000.); int a = credit(); t->joy1 = slot ? 0x2000 : 0x800; run(len[l]); t->joy1 = 0; run(.25); int b = credit(); int g = b - a; all++; good += g == 1;
		fprintf(o, "coin %d held %.2f s: credits %02x to %02x\n", slot + 1, len[l], a, b); fflush(o);
	}
	fprintf(o, "%d presses, %d gave one credit; ce_pix edge: %ld of %ld differ\n", all, good, edgebad, edge); fclose(o);
}
