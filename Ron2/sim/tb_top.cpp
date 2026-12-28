// The core with its own timing and unchanged ROMs, played with sticks
//   tb_top rom.bin frames prefix sticks.txt [key=value ...]    lines "picture pad joyhex"
//   dsw= (hex, as on the board) fast= turn= pitch= late=<pictures, all presses later> shot=<n,n|every:n> wav=1 pause=<n> (stops for 60 pictures) pauses=<seed> (random pauses all the time) log=1 (state of each picture) dump=<every n> (for tools/dotcmp.py) fill=1 (tiles by chance)
//   short=<0-2> moves=<seed> (H, V, Shorter Picture and Flip changed at random moments)  live=1 (the sticks go on in a pause)
//   coins=<seed> (one coin in every second pause and some between, with live=1)  hold=1 (each coin button from 0.02 to 2 s)  pmax=<n> (stop pausing after n)
//   "picture" is always a picture of the game: those of a pause are not counted, and the sticks wait too reset=<n>
#include "Vtop.h"
#include "Vtop___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#ifndef MUL
#define MUL 1
#endif
#define B(x) r->top__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int c, char **v) {
	if (c < 5) return 2;
	std::map<std::string, std::string> o; for (int i = 5; i < c; i++) { std::string s = v[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, long d, int b = 10) { return o.count(k) ? strtol(o[k].c_str(), 0, b) : d; };
	auto *t = new Vtop; auto *r = t->rootp; std::vector<u8> rom(0x8220); FILE *f = fopen(v[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(v[2]), late = num("late", 0); std::string p = v[3]; std::multimap<long, std::pair<int, unsigned>> s; { FILE *g = fopen(v[4], "r"); long a; int q; unsigned b; while (g && fscanf(g, "%ld %d %x", &a, &q, &b) == 3) s.insert({a + late, {q, b}}); }
	std::set<long> shots; long every = 0; { std::string q = o["shot"]; if (q.rfind("every:", 0) == 0) every = atol(q.c_str() + 6); else { std::istringstream i(q); while (std::getline(i, q, ',')) shots.insert(atol(q.c_str())); } }
	const bool livectl = num("live", 0); ll held = 0; auto tick = [&] { bool k = t->cpu_step, m = t->snd_step, run = !B(hold) || livectl; t->ctl_clk = 0; if (B(hold)) held++; t->clk = 0; t->cpu_clk = 0; t->snd_clk = 0; t->eval(); t->clk = 1; if (run) t->ctl_clk = 1; t->cpu_clk = k; t->snd_clk = m; t->eval(); };
	const double CLK = 15468480. * MUL; ll clk = 0;
	ll hs0 = 0, vs0 = 0, hp[2] = {1 << 30, 0}, vp[2] = {1 << 30, 0}, hw[2] = {1 << 30, 0}, vw[2] = {1 << 30, 0}; bool ph = 0, pv = 0, pvb = 1, pb = 1; long hn = 0, vn = 0, inpic = 0, badsize = 0;
	auto mm = [](ll *a, ll x) { a[0] = std::min(a[0], x); a[1] = std::max(a[1], x); };
	std::vector<unsigned> img, old; long n = 0, still = 0, maxstill = 0, changed = 0; long nmi = 0, iow = 0; ll lastw = 0, longw = 0; ll acc = 0; FILE *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *ev = fopen((p + ".events").c_str(), "w");
	long words[4] = {0, 0, 0, 0}, vbits = 0, clip = 0; int peak = 0, low = 0; bool pt = 0, pnmi = 0, ppl = 0; std::map<int, long> snd; int credit = -1;
	t->dsw = num("dsw", 0xEF, 16); t->fast = num("fast", 0); t->turn = num("turn", 0); t->pitch = num("pitch", 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->shorter = num("short", 0); t->ps2_key = 0; const bool live = num("live", 0);
	t->reset = 1; size_t load = 0; bool loading = true; long rst = num("reset", -1), pau = num("pause", -1);
	long inpause = 0; long seed = num("pauses", 0), rn = 0, asked = 0, holds = 0, moved = 0; ll next = 0; bool ohold = 0; int hs = 0, at[4] = {9999, -1, 9999, -1}; std::mt19937 rnd(seed); FILE *lg = num("log", 0) ? fopen((p + ".log").c_str(), "w") : 0;
	auto any = [&](double a, double b) { return std::uniform_real_distribution<double>(a, b)(rnd); };
	long dump = num("dump", 0); u8 map0[2048], map1[2048]; FILE *df = dump ? fopen((p + ".dump").c_str(), "wb") : 0;
	const ll PIC = 257808 * MUL, SEC = (ll)CLK; long mseed = num("moves", 0), mv = 0, inh = 0, inv = 0, pmax = num("pmax", 1 << 30), presses = 0, ch = num("hold", 0); ll mnext = PIC * 8, coff = -1, cn2 = 5 * SEC, con = -1; int cbtn = 0, hi = 0; std::mt19937 mr(mseed), cr2(num("coins", 0)); bool longp = false;
	const double dur[] = {.02, .05, .1, .3, 1, 2}; auto btn = [&](int b, bool on) { if (b == 0) t->joy1 = on ? t->joy1 | 0x800 : t->joy1 & ~0x800; else if (b == 1) t->joy2 = on ? t->joy2 | 0x800 : t->joy2 & ~0x800; else t->ps2_key = ((t->ps2_key ^ 0x400) & 0x400) | (on ? 0x200 : 0) | 0x2E; };
	ll pl[2] = {1 << 30, 0}, pr[2] = {1 << 30, 0}, lit[2] = {1 << 30, 0}; bool phb2 = 1; long pn[2] = {1 << 30, 0}, linev = 0, visl[2] = {1 << 30, 0};
	while (n < frames) {
		if (mseed && !loading && clk >= mnext) { int k = mr() % 8; if (t->hsync) inh++; if (t->vsync) inv++; if (k < 3) t->h_adj = mr() & 15; else if (k < 6) t->v_adj = mr() & 15; else if (k == 6) t->shorter = mr() & 3; else { t->h_adj = mr() & 15; t->v_adj = mr() & 15; t->shorter = mr() & 3; } mv++; mnext = clk + mr() % (mr() & 1 ? PIC : 984 * MUL * 3); }
		if (coff >= 0 && clk >= coff) { btn(cbtn, false); coff = -1; if (o.count("coins") && t->pause && next - clk > 3 * PIC && cr2() % 2) con = clk + PIC; }
		if (ch && clk >= cn2 && coff < 0 && hi < 18) { cbtn = hi / 6; double d = dur[hi % 6]; hi++; btn(cbtn, true); presses++; fprintf(ev, "%ld %s held %.2f s\n", n, cbtn == 0 ? "pad 1" : cbtn == 1 ? "pad 2" : "key 5", d); coff = clk + (ll)(d * SEC); cn2 = coff + SEC / 2 + mr() % PIC; }
		if (con >= 0 && clk >= con && coff < 0) { cbtn = cr2() % 3; btn(cbtn, true); presses++; if (B(hold)) inpause++; coff = clk + (ll)((.02 + cr2() % 100 / 250.) * SEC); con = -1; }
		if (seed && !loading && clk >= next && (t->pause || asked < pmax)) {      // from a tenth of a picture to 40 pictures, on and off at any moment
			t->pause = !t->pause; asked += t->pause; next = clk + (ll)(257808 * MUL * (any(0, 1) < .5 ? any(.1, 2) : any(2, 40)));
			if (t->pause && asked == pmax / 2) { next = clk + (ll)(10.5 * CLK); longp = true; }          // one long one
			if (o.count("coins") && clk > 5 * CLK && (asked & 1) == t->pause && con < 0 && coff < 0) { if (t->pause && next - clk < 3 * PIC) next = clk + 3 * PIC; con = clk + PIC + PIC / 7; if (!t->pause) next = clk + 40 * PIC; }
		}
		if (loading) { t->rom_wr = 1; t->rom_addr = load; t->rom_data = rom[load]; if (clk % 8 == 0) load++; if (load == rom.size()) { loading = false; t->rom_wr = 0; t->reset = 0; } }     // the ROMs come in while the picture already runs
		if (B(iow)) { iow++; if (lg) fprintf(lg, "W %02x %02x %lld\n", B(ma) & 255, B(mdo), clk - held); longw = std::max(longw, clk - lastw); lastw = clk; if ((B(ma) & 255) == 7) { snd[B(mdo)]++; } }
		if (B(nmi) && !pnmi) { nmi++; if (lg) fprintf(lg, "I %lld\n", clk - held); } pnmi = B(nmi);
		bool pe = B(picture_end) && !B(hold); if (B(picture_end)) { rn++; if (pau >= 0) t->pause = rn >= pau && rn < pau + 60; }
		if (lg && pe) {
			unsigned long long hh = 1469598103934665603ull; auto add = [&](unsigned x) { hh = (hh ^ x) * 1099511628211ull; };
			for (int i = 0; i < 2048; i++) add(B(ram__DOT__mem)[i]); for (int i = 0; i < 1024; i++) { add(B(upper__DOT__mem)[i]); add(B(lower__DOT__mem)[i]); }
			fprintf(lg, "P %ld %016llx %d %lld\n", n, hh, (short)t->audio, clk - held);
		}
		int bh = B(timing__DOT__h), bv = B(timing__DOT__v); tick(); clk++;
		if (B(hold) != ohold) { int i = ohold ? 2 : 0, w = bv * 328 + bh; at[i] = std::min(at[i] == 9999 ? 1 << 30 : at[i], w); at[i + 1] = std::max(at[i + 1], w); ohold = B(hold); holds += ohold; hs = 0; }
		if (pe) {
			n++; auto q = s.equal_range(n); for (auto i = q.first; i != q.second; ++i) (i->second.first == 2 ? t->joy2 : t->joy1) = i->second.second;
			if (rst >= 0) t->reset = n >= rst && n < rst + 5;
			int cr = B(ram__DOT__mem)[4]; if (cr != credit) { fprintf(ev, "%ld %.2f s credit %02x\n", n, n / 60., cr); credit = cr; }
			if (t->playing != ppl) { ppl = t->playing; fprintf(ev, "%ld %.2f s %s\n", n, n / 60., ppl ? "game starts" : "game over"); }
			if (n % 3000 == 0) { printf("%s %ld\n", p.c_str(), n); fflush(stdout); }
		}
		bool tk = B(sound__DOT__talk); if (tk && !pt) { int a = B(sound__DOT__first), w = a == 0 ? 0 : a == 0x6b ? 1 : a == 0x99 ? 2 : 3; words[w]++; fprintf(ev, "%ld %.2f s word %d\n", n, n / 60., w + 1); } pt = tk; vbits += tk;
		if (au && (acc += 48000) >= CLK) { acc -= CLK; short a = t->audio; fwrite(&a, 2, 1, au); }
		if (!t->q_ce) continue;
		short a = t->audio; peak = std::max<int>(peak, a); low = std::min<int>(low, a); clip += a == 32767 || a == -32768;
		if (t->q_hsync && !ph) { if (hn++) mm(hp, clk - hs0); hs0 = clk; } if (!t->q_hsync && ph) mm(hw, clk - hs0); ph = t->q_hsync;
		if (t->q_vsync && !pv) { if (vn++) mm(vp, clk - vs0); vs0 = clk; } if (!t->q_vsync && pv) mm(vw, clk - vs0); pv = t->q_vsync;
		if (t->q_hblank != phb2 && !t->q_vblank) { mm(t->q_hblank ? pr : pl, clk - hs0); } phb2 = t->q_hblank;
		if (!t->q_hblank && !t->q_vblank && t->q_rgb) mm(lit, clk - hs0);
		if (!t->q_hblank && !t->q_vblank) { if (t->q_hsync || t->q_vsync) inpic++; img.push_back((t->q_rgb & 4 ? 0xFF0000 : 0) | (t->q_rgb & 2 ? 0xFF00 : 0) | (t->q_rgb & 1 ? 0xFF : 0)); }
		auto snap = [&](u8 *d) { for (int i = 0; i < 1024; i++) { d[i] = B(upper__DOT__mem)[i]; d[i + 1024] = B(lower__DOT__mem)[i]; } };
		if (dump && !t->q_vblank && pvb) snap(map0);
		if (t->q_vblank && !pvb) {
			if (img.size() != 256 * 224) { if (vn > 1) badsize++; }
			else {
				if (dump && n % dump == 0) {        // the maps before and after the picture, the red letters, the picture as sent
					u8 b[2052]; memcpy(b, map0, 2048); snap(map1); b[2048] = t->mark1; b[2049] = t->mark2; b[2050] = t->turn; b[2051] = !memcmp(map0, map1, 2048);
					fwrite(&n, 4, 1, df); fwrite(b, 1, 2052, df); for (unsigned d : img) { u8 k = (d >> 21 & 4) | (d >> 14 & 2) | (d & 1); fwrite(&k, 1, 1, df); }
				}
				if (num("fill", 0)) for (int i = 0; i < 1024; i++) { B(upper__DOT__mem)[i] = n & 1 ? rnd() : 0; B(lower__DOT__mem)[i] = rnd(); }      // tiles by chance in every place, for the edges
				if (t->turn) std::reverse(img.begin(), img.end());
				if (shots.count(n) || (every && n % every == 0)) { FILE *g = fopen((p + "_" + std::to_string(n) + ".ppm").c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned d = img[x * 256 + 255 - y]; u8 b[3] = {(u8)(d >> 16), (u8)(d >> 8), (u8)d}; fwrite(b, 1, 3, g); } fclose(g); }
				if (B(hold) && ++hs > 1 && img != old) moved++;
				if (img == old) { if (!(pau >= 0)) maxstill = std::max(maxstill, ++still); } else { still = 0; changed++; } old = img;
			}
			img.clear();
		}
		pvb = t->q_vblank;
	}
	FILE *q = fopen((p + ".txt").c_str(), "w");
	fprintf(q, "%ld pictures, %.1f s, switches %02x, Z80 %s, %s\n", n, clk / CLK, t->dsw, t->fast ? "3.867 MHz" : "1.934 MHz", t->turn ? "turned" : "upright");
	fprintf(q, "sync from the first clock on, also while the ROMs come in: line %lld to %lld clocks = %.4f kHz, %lld to %lld wide; picture %lld to %lld clocks = %.4f Hz, %lld to %lld wide; %ld lines, %ld dots of sync in the picture, wrong size %ld\n", hp[0], hp[1], CLK / 1000 / hp[1], hw[0], hw[1], vp[0], vp[1], CLK / vp[1], vw[0], vw[1], hn, inpic, badsize);
	fprintf(q, "picture after the beginning of the line pulse: %.3f to %.3f us, dots alight %.3f to %.3f us (Shorter Picture %d, H %d, V %d)\n", pl[0] * 1e6 / CLK, pr[1] * 1e6 / CLK, lit[0] * 1e6 / CLK, lit[1] * 1e6 / CLK, t->shorter, t->h_adj, t->v_adj);
	if (mv) fprintf(q, "%ld changes of H, V and Shorter Picture, %ld in a line pulse, %ld in a picture pulse\n", mv, inh, inv);
	if (presses) fprintf(q, "coin presses %ld, %ld of them in a pause; credits at the end %02x\n", presses, inpause, (unsigned)B(ram__DOT__mem)[4]);
	fprintf(q, "interrupts %ld, port writes %ld, longest time without one %.2f s, last one %.2f s before the end; pictures that changed %ld, longest time without a change %.1f s\n", nmi, iow, longw / CLK, (clk - lastw) / CLK, changed, maxstill / 60.);
	fprintf(q, "sound %d to %d of 32767, %ld at the limit; words %ld %ld %ld %ld, %.1f s of voice; sounds", low, peak, clip, words[0], words[1], words[2], words[3], vbits / CLK); for (auto &x : snd) fprintf(q, " %02x:%ld", x.first, x.second); fprintf(q, "\n");
	if (holds) fprintf(q, "pause asked for %ld times, %ld pauses, %ld pictures in all (%lld clocks); begins at line %d dot %d (all: %s), ends at line %d dot %d (all: %s); pictures that moved in a pause %ld\n", asked, holds, rn - n, held, at[0] / 328, at[0] % 328, at[0] == at[1] ? "yes" : "NO", at[2] / 328, at[2] % 328, at[2] == at[3] ? "yes" : "NO", moved);
	if (lg) fclose(lg); if (df) fclose(df); fclose(q); fclose(ev); if (au) fclose(au); return 0;
}
