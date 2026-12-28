// The whole core without the framework: coin buttons, pauses and CRT positions at random moments
//   tb rom.bin seconds out_prefix seed=n [presses=n for each button] [pauses=n] [long=1 a pause of 12 s] [moves=1] [crc=1 a line for each picture]
#include "Vwhole.h"
#include "Vwhole___024root.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#define B(x) r->whole__DOT__board__DOT__##x
typedef long long ll;
int main(int argc, char **argv)
{
	std::map<std::string, ll> o; for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = atoll(s.c_str() + e + 1); }
	std::vector<unsigned char> rom(0xD120); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	auto *t = new Vwhole; auto *r = t->rootp; std::string p = argv[3];
#ifdef BIG
	const ll MS = 48000; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
#else
	const ll MS = 12000; auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
#endif
	t->reset = 1; ll n = 0; for (size_t i = 0; i < rom.size(); i++, n++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; while (n < 6 * MS) { tick(); n++; } t->reset = 0;
	srand(o["seed"]); auto rnd = [&](ll a, ll b) { return a + (ll)(rand() / (RAND_MAX + 1.0) * (b - a)); };
	FILE *res = fopen((p + ".txt").c_str(), "w"), *cr = o["crc"] ? fopen((p + ".crc").c_str(), "w") : 0;
	const ll T0 = 9000 * MS, END = atoll(argv[2]) * 1000 * MS; const int N = 272 * 224;
	ll left[2] = {o["presses"], o["presses"]}, made[2] = {0, 0}, inp[2] = {0, 0}, tc[2] = {T0, T0 + 333 * MS}, tp = o["pauses"] || o["long"] ? T0 : -1, tm = o["moves"] ? T0 / 9 : -1, tb = -1; bool on[2] = {0, 0}, want = 0; ll npa = o["pauses"], np = 0, ptotal = 0, plong = 0, pon = 0; bool lng = o["long"];
	int maxq = 0; ll added[2] = {0, 0}, full = 0;
	ll cred = 0, bites = 0, moves = 0, edges = 0, rgbdiff = 0, hs0 = 0, vs0 = 0, nl = 0, bad = 0, sizes = 0, pics = 0, diffpic = 0; std::map<ll, ll> hw, vw, vl; std::map<std::string, ll> pp; bool phs = 0, pvs = 0, pr = 0, opa = 0, pvb = 1; std::vector<unsigned> img; unsigned ans = 0;
	for (n = 0; n < END; n++) {
		// press lengths 0.02 to 2 s, evenly spread in their logarithm; the pause by its button or by the menu, in turn
		for (int s = 0; s < 2; s++) if (n == tc[s]) { if (on[s]) { on[s] = 0; tc[s] = n + rnd(300 * MS, 900 * MS); } else if (left[s]) { left[s]--; made[s]++; if (B(pause)) inp[s]++; on[s] = 1; double q = 20; for (int i = 0, k = rand() % 1000; i < k; i++) q *= 1.004616; tc[s] = n + (ll)(q * MS) + rnd(0, MS); } }
		if (n == tp) { want = !want; if (np & 1) t->osd = want; else tb = n + 60 * MS; if (want) { ll d; if (lng) { d = 12000 * MS; lng = 0; } else { d = rnd(5 * MS, 900 * MS); npa--; } tp = n + std::max(d, 150 * MS * !(np & 1)); } else { np++; tp = npa > 0 ? n + rnd(150 * MS, 900 * MS) : -1; } }
		t->joy1 = (on[0] ? 512 : 0) | (on[1] ? 1024 : 0); t->joy2 = (tb > n) ? 2048 : 0;
		if (n == tm) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; moves++; tm = n + rnd(1, 40 * MS); }
		{ bool q = B(ma) == 0x8000 && !B(mreq_n) && !B(rd_n); if (q) ans = B(mcu_q); if (!q && pr && ans & 0x80) cred++; pr = q; }
		for (int s = 0; s < 2; s++) { int q = s ? r->whole__DOT__controls__DOT__slot2__DOT__todo : r->whole__DOT__controls__DOT__slot1__DOT__todo; bool a = s ? r->whole__DOT__controls__DOT__slot2__DOT__add : r->whole__DOT__controls__DOT__slot1__DOT__add; maxq = std::max(maxq, q); if (a) { added[s]++; if (q == 255) full++; } }
		if (B(bite)) bites++;
		if (B(pause) != opa) { opa = !opa; pp[std::string(opa ? "on" : "off") + " at line " + std::to_string(B(timing__DOT__v)) + " dot " + std::to_string(B(timing__DOT__h))]++; if (opa) pon = n; else { ptotal += n - pon; plong = std::max(plong, n - pon); } }
		bool ce = t->ce_pix, hb = t->hblank, vb = t->vblank, hs = t->hsync, vs = t->vsync; unsigned c = t->rgb; tick();
		if (!ce) continue;
		edges++; if (t->rgb != c) rgbdiff++;
		if (hs && !phs) { hs0 = n; nl++; if (!hb) bad++; } if (!hs && phs) hw[n - hs0]++; if (hs && !hb) bad++;
		if (vs && !pvs) { vs0 = n; if (pics > 3) vl[nl]++; nl = 0; } if (!vs && pvs) vw[n - vs0]++; if (vs && !vb) bad++; phs = hs; pvs = vs;
		if (!hb && !vb) img.push_back(c);
		if (vb && !pvb) { if (img.size() != (size_t)N && pics) sizes++; unsigned h = 2166136261u; for (unsigned x : img) h = (h ^ x) * 16777619u; if (cr) fprintf(cr, "%lld %08x\n", pics, h); img.clear(); pics++; }
		pvb = vb;
	}
	auto list = [&](const char *q, auto &m) { fprintf(res, "%s:", q); int k = 0; for (auto &x : m) if (k++ < 6) { if constexpr (std::is_same_v<std::decay_t<decltype(x.first)>, std::string>) fprintf(res, " %s x%lld,", x.first.c_str(), x.second); else fprintf(res, " %lld x%lld,", x.first, x.second); } fprintf(res, "\n"); };
	auto &w = B(ram__DOT__mem);
	fprintf(res, "%lld s, %lld pictures, wrong size %lld\n", (ll)atoll(argv[2]), pics, sizes);
	fprintf(res, "presses: coin 1 %lld (%lld begun in a pause), coin 2 %lld (%lld); credits from the 8741 %lld; credits in the game's memory %02x %02x; %s\n", made[0], inp[0], made[1], inp[1], cred, w[0x180], w[0x181], cred == made[0] + made[1] && !left[0] && !left[1] ? "RIGHT" : "WRONG");
	fprintf(res, "pauses %lld, %.1f s in all, longest %.2f s; watchdog restarts %lld\n", np, ptotal / 1000. / MS, plong / 1000. / MS, bites); list("pause", pp);
	fprintf(res, "presses seen %lld %lld, most coins waiting %d, pressed with 255 waiting %lld\n", added[0], added[1], maxq, full);
	fprintf(res, "position changes %lld\n", moves); list("line sync clocks", hw); list("picture sync clocks", vw); list("lines between picture syncs", vl); fprintf(res, "sync inside the picture: %lld\n", bad);
	fprintf(res, "ce_pix edges %lld, colour different just before and just after: %lld\n", edges, rgbdiff);
	fclose(res); if (cr) fclose(cr); return 0;
}
