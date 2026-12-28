// The finished game module with its controls, at its own timing and with unchanged ROMs.
//   tb rom.bin <milliseconds> <prefix> [script=<file>] [dsw=<n>] [shot=<ms,ms,..>] [wav=1] [pauses=<seed>] [pics=1] [hops=<seed>]
// script lines: "millisecond signal value" (game time: it stands still in a pause); signals: a.<key> b.<key> with the keys right left fast slow
//   hookl hookr start start2 coin, poke.<address in 0e00-0eff, hex>, and flip cocktail onepad sound h v pause reset loadrom
// pics=1 writes a sum of every picture, a flipped one is turned back first, and how many changes were written while it was shown
// hops=<seed>: H/V Position get a random value about every 20 ms, at any clock
// The picture is watched from the first clock on, so also while the ROMs load and during a reset.
// GAME in the result: sum over every write of the program with its time; equal sums = the same game.
#include "Vbowl3d_game.h"
#include "Vbowl3d_game___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->bowl3d_game__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll; typedef unsigned long long ull;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o; for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	std::vector<u8> rom(0x2000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	ll ms = atoll(argv[2]); std::string p = argv[3]; const ll MS = 5000 * DOT; const int LINE = 320 * DOT;
	const char *jn[11] = {"right","left","","","fast","slow","hookl","hookr","start","start2","coin"};
	std::multimap<ll, std::pair<std::string,int>> sc; if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); ll t; std::string n; int v; if (q >> t >> n >> v) sc.insert({t, {n, v}}); } }
	std::multimap<ll, int> shots; { std::istringstream q(o["shot"]); std::string s; while (std::getline(q, s, ',')) shots.insert({atoll(s.c_str()), 0}); }
	bool rp = o.count("pauses"); std::mt19937 rng(rp ? atoi(o["pauses"].c_str()) : 0); ll flip_at = rp ? rng() % (MS * 900) : -1; int npause = 0, busy = 0, hops = 0, coinpause = 0, polls = 0; bool hp0 = o.count("hops"); std::mt19937 hr(hp0 ? atoi(o["hops"].c_str()) : 0); ll hop_at = hp0 ? 20 * MS + hr() % (20 * MS) : -1; std::vector<u8> pre, prelast; ll same = 0, unlike = 0; bool ppvb = 0;
	auto *t = new Vbowl3d_game; auto *r = t->rootp; FILE *log = fopen((p + ".txt").c_str(), "w"), *au = o.count("wav") ? fopen((p + ".s16").c_str(), "wb") : 0; if (!log) return 2; FILE *ph = o.count("pics") ? fopen((p + ".pics").c_str(), "w") : 0;
	t->dsw = o.count("dsw") ? strtol(o["dsw"].c_str(), 0, 0) : 0; t->reset = 1; int load = 1;
	auto &ram = B(ram__DOT__mem);
	ll clk = 0, game = 0, now = -1, real = 0, hs0 = 0, vs0 = 0, at = 0, touch_h = 0, touch_v = 0, be = 0, hse = 0, ve = 0, vse = 0, bd[4] = {0}, bl[4] = {0}; bool phs = 0, pvs = 0, ohb = 0, ovb = 0, pvb = 0, ofr = 0;
	std::map<ll, ll> hp, vp, hw, vw, place; std::vector<u8> img, last; ll amax = 0, amin = 0, writes = 0, irqs = 0, resets = 0; ull sum = 1469598103934665603ULL; int obits = 0, st[5] = {-1,-1,-1,-1,-1}; bool pirq = 0;
	auto key = [&](std::string n, int v) { if (n.size() < 3 || n[1] != '.') return false; for (int k = 0; k < 11; k++) if (n.substr(2) == jn[k]) { auto &j = n[0] == 'a' ? t->joy0 : t->joy1; j = v ? j | 1 << k : j & ~(1 << k); return true; } return false; };
	while (now < ms) {
		if (game / MS != now) {
			now = game / MS; auto q = sc.equal_range(now);
			for (auto i = q.first; i != q.second; ++i) {
				std::string n = i->second.first; int v = i->second.second; if (key(n, v)) continue;
				if (n.substr(0, 5) == "poke.") ram[strtol(n.c_str() + 5, 0, 16) & 255] = v; else if (n == "flip") t->flip = v; else if (n == "cocktail") t->cocktail = v; else if (n == "onepad") t->one_pad = v; else if (n == "sound") t->sound_on = v; else if (n == "h") t->h_adj = v & 15; else if (n == "v") t->v_adj = v & 15;
				else if (n == "pause") t->pause = v; else if (n == "reset") t->reset = v; else if (n == "loadrom") { load = 1; t->reset = 1; } else { fprintf(log, "unknown %s\n", n.c_str()); return 3; }
			}
			int s[5] = {ram[0x11], ram[0x08], t->player2, ram[0x0b], ram[0x45]};
			if (memcmp(s, st, sizeof s)) fprintf(log, "%lld ms: frame %02x beer frame %02x player %d credits %02x sound mask %02x\n", now, s[0], s[1], s[2] + 1, s[3], s[4]); memcpy(st, s, sizeof s);
		}
		if (clk == flip_at) { t->pause = !t->pause; npause += t->pause; if (t->pause && ((t->joy0 | t->joy1) >> 10 & 1)) coinpause++; flip_at = clk + MS * 5 + rng() % (MS * (t->pause ? 300 : 900)); }
		if (clk == hop_at) { if (hr() & 1) t->h_adj = hr() & 15; else t->v_adj = hr() & 15; hops++; hop_at = clk + 1 + hr() % (40 * MS); }
		if (load && clk % 8 == 0) { if (load > (int)rom.size()) { load = 0; t->rom_wr = 0; t->reset = 0; } else { t->rom_wr = 1; t->rom_addr = load - 1; t->rom_data = rom[load - 1]; load++; } }
		bool ce = t->ce_pix; t->clk = 0; t->eval();
		if (ce) { if (!t->hblank && !t->vblank) pre.push_back(t->level); if (t->vblank && !ppvb) { prelast = pre; pre.clear(); if (last.size() && prelast.size() == last.size()) (prelast == last ? same : unlike)++; else if (last.size()) unlike++; } ppvb = t->vblank; }  // what the video part of MiSTer takes at the pixel edge
		if (B(ce_cpu) && B(wr) && !t->reset) { int ad = B(ca) & 0x1fff, d = B(cdo); writes++; if ((ad >= 0x1c00 && B(vid__DOT__mem)[ad & 1023] != d) || (ad & 0x1ff0) == 0xd00) busy++; for (ull x : {(ull)game, (ull)ad, (ull)d}) sum = (sum ^ x) * 1099511628211ULL; if (ad == 0xc00 && d != obits) { fprintf(log, "%lld ms: sound bits %02x\n", now, d); obits = d; } }
		if (B(ce_cpu) && B(first) && B(ca) == 0 && !t->reset && game > MS) resets++;
		if (B(ce_cpu) && B(first) && !t->reset) { int a = B(ca); if (a == 0x0134) fprintf(log, "%lld ms: clears the screen for the instructions\n", now); if (a == 0x0137) fprintf(log, "%lld ms: writes the instructions\n", now); if (a == 0x0198 && !polls) fprintf(log, "%lld ms: looks at Start for the first time\n", now); if (a == 0x0198) polls = 1; if (a == 0x02e) polls = 0; if (a == 0x012b) polls = 0; if (a == 0x01c7 || a == 0x0234) fprintf(log, "%lld ms: takes Start %s\n", now, a == 0x0234 ? "" : "2 Players"); }
		bool irq = B(irq); if (irq && !pirq) { irqs++; fprintf(log, "%lld ms: coin interrupt\n", now); } pirq = irq;
		bool fr = B(stop); if (fr != ofr) place[B(v) * 1000 + B(h)]++; ofr = fr;
		t->clk = 1; t->eval(); clk++; if (!fr && !load) game++;
		short a = t->audio; if (a > amax) amax = a; if (a < amin) amin = a; if (au && (at += 48000) >= MS * 1000) { at -= MS * 1000; fwrite(&a, 2, 1, au); }
		if (!ce) continue;
		{	// Borders between picture and sync, one log line whenever they change; a sync pulse that touches the picture is counted
			bool hb = t->hblank, vb = t->vblank;
			if (t->hsync && !hb) touch_h++; if (t->vsync && !vb) touch_v++;
			if (hb && !ohb) be = clk; if (t->hsync && !phs) bd[0] = clk - be; if (!t->hsync && phs) hse = clk; if (!hb && ohb) bd[1] = clk - hse;
			if (vb && !ovb) ve = clk; if (t->vsync && !pvs) bd[2] = clk - ve; if (!t->vsync && pvs) vse = clk;
			if (!vb && ovb) { bd[3] = clk - vse; if (memcmp(bd, bl, sizeof bd)) fprintf(log, "%lld ms: borders h %d v %d: dots before sync %.0f after %.0f, lines before %.2f after %.2f\n", now, (int)t->h_adj, (int)t->v_adj, bd[0] / (double)DOT, bd[1] / (double)DOT, bd[2] / (double)LINE, bd[3] / (double)LINE); memcpy(bl, bd, sizeof bd); }
			ohb = hb; if (vb && ovb) busy = 0; ovb = vb;
		}
		if (t->hsync && !phs) { if (hs0) hp[clk - hs0]++; hs0 = clk; } if (!t->hsync && phs) hw[clk - hs0]++; if (t->vsync && !pvs) { if (vs0) vp[clk - vs0]++; vs0 = clk; } if (!t->vsync && pvs) vw[clk - vs0]++; phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) img.push_back(t->level);
		if (t->vblank && !pvb) { if (img.size() == 256 * 224) { last = img; if (ph) { ull a = 14695981039346656037ULL; for (size_t i = 0; i < img.size(); i++) a = (a ^ img[t->flip ? img.size() - 1 - i : i]) * 1099511628211ULL; fprintf(ph, "%lld %016llx %d\n", now, a, busy); } } else if (clk > LINE * 600) fprintf(log, "%lld ms: picture of %zu dots\n", now, img.size()); img.clear();
			while (last.size() && !shots.empty() && shots.begin()->first <= now) { ll k = shots.begin()->first; shots.erase(shots.begin()); FILE *g = fopen((p + "_" + std::to_string(k) + ".pgm").c_str(), "wb"); fprintf(g, "P5\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { static const int l[4] = {0, 0xb0, 0xe0, 0xff}; fputc(l[last[(223 - x) * 256 + y]], g); } fclose(g); } }
		pvb = t->vblank;
	}
	real = clk / MS;
	fprintf(log, "game time %lld ms, real time %lld ms, pauses %d, program started again %lld times, coin interrupts %lld, sound output %lld..%lld\n", ms, real, npause, resets, irqs, amin, amax);
	fprintf(log, "GAME writes %lld sum %016llx memory %02x\n", writes, sum, [&] { int s = 0; for (int i = 0; i < 256; i++) s = (s * 31 + ram[i]) & 0xffffff; return s; }());
	fprintf(log, "sync inside the picture, dots: line sync %lld picture sync %lld\n", touch_h, touch_v);
	fprintf(log, "pictures read before the pixel edge: like those after it %lld, unlike %lld; position changes %d; pauses that began while a coin was in %d\n", same, unlike, hops, coinpause);
	auto pr = [&](const char *n, std::map<ll,ll> &m, double u) { fprintf(log, "%s:", n); for (auto &x : m) fprintf(log, " %.3f x %lld", x.first / u, x.second); fprintf(log, "\n"); };
	pr("lines, us", hp, 5. * DOT); pr("line sync, us", hw, 5. * DOT); pr("pictures, lines", vp, LINE); pr("picture sync, lines", vw, LINE); pr("pause begins or ends at line x 1000 + dot", place, 1);
	fclose(log); if (ph) fclose(ph); if (au) fclose(au); return 0;
}
