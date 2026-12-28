// tb rom(68080h) frames outdir [key=value]: the whole core with the memory chip
//   hvrand=seed: H/V Position changes at random moments
//   script=f lines "frame name value", names: joy0 joy1 (bits as in controls.sv) ana mouse (x | y<<9, one packet) alley pad flip original narrow h v pause reset
//   pix=n every n-th shown picture to pic.gz   skip=1 no loading through the chip   from=n log sticks
#include "Vtb_full.h"
#include "Vtb_full___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
typedef unsigned char u8; typedef long long ll;
#include "carve.h"
int main(int argc, char **argv)
{
	std::map<std::string, ll> o{{"pix", 0}}; std::multimap<long, std::pair<std::string, ll>> sc;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); std::string k = s.substr(0, e), v = s.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; if (!f) return 3; while (std::getline(f, l)) { std::istringstream q(l); long fr; std::string n, x; if (q >> fr >> n >> x) sc.insert({fr, {n, strtoll(x.c_str(), 0, 0)}}); } }
		else o[k] = strtoll(v.c_str(), 0, 0); }
	std::vector<u8> rom(0x68080); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string dir = argv[3];
	FILE *log = fopen((dir + "/full.txt").c_str(), "w"), *pic = popen(("gzip -1 > " + dir + "/pic.gz").c_str(), "w"), *au = fopen((dir + "/full.s16").c_str(), "wb");
	auto *t = new Vtb_full; ll clk = 0, acc = 0; bool mt = 0;
	std::vector<u8> out(320 * 240), cur(320 * 240); std::vector<std::vector<u8>> hist; std::map<unsigned, u8> col; for (int c = 255; c >= 0; c--) {
		auto lev = [](int v) { return (v & 4 ? 151 : 0) + (v & 2 ? 71 : 0) + (v & 1 ? 33 : 0); }; col[lev(c & 7) << 16 | lev(c >> 3 & 7) << 8 | ((c & 128 ? 168 : 0) + (c & 64 ? 79 : 0))] = c; }
	auto apply = [&]() { t->joy0 = o["joy0"]; t->joy1 = o["joy1"]; t->ana0 = o["ana"]; t->alley = o["alley"]; t->pad_speed = o["pad"]; t->flip = o["flip"]; t->original = o["original"]; t->narrow = o["narrow"]; t->h_adj = o["h"] & 15; t->v_adj = o["v"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	// sync measurements, for each period between two changes of a setting
	ll hb = 0, vb = 0, lh = -1, hw = -1, hr = 0; long lines = 0; bool ph = 0, pv = 0, pb = 1, phb = 1; int ox = 0, oy = 0, vsl = 0; ll vclk = -1;
	struct R { ll a = 1 << 30, b = -1; void add(ll x) { a = std::min(a, x); b = std::max(b, x); } } hpos, vpos, line, hsw, vline, vsw, wid, hei; long shown = 0, same = 0, old_ = 0, torn = 0, late = 0, sameagain = 0; int owed = 0, settle = 2; long lastn = -1, coins = 0; bool pc = 0;
	auto report = [&](long fr) { auto p = [&](const char *n, R &r) { if (r.b >= 0) fprintf(log, " %s %lld-%lld", n, r.a, r.b); }; fprintf(log, "%ld h%lld v%lld flip%lld orig%lld narrow%lld:", fr, o["h"], o["v"], o["flip"], o["original"], o["narrow"]);
		p("line", line); p("front", hpos); p("vfront", vpos); p("hsync", hsw); p("lines", vline); p("vsync", vsw); p("width", wid); p("height", hei); fprintf(log, " shown %ld whole %ld torn %ld again %ld late %ld owed %d bad %d coins %ld\n", shown, same, torn, sameagain, late, owed, (int)t->bad, coins);
		line = hsw = vline = vsw = wid = hei = hpos = vpos = R(); shown = same = torn = sameagain = late = 0; owed = 0; fflush(log); };
	std::vector<std::pair<long, std::vector<u8>>> q; long fr = 0; bool loading = true;
	ll nexthv = 0, hvn = 0; unsigned long long rq = o["hvrand"]; auto rnd = [&]() { rq ^= rq << 13; rq ^= rq >> 7; rq ^= rq << 17; return rq >> 8; };
	auto tick = [&]() {
		// what the video part of the framework sees: the values just before the clock edge at which ce_pix is high
		struct { bool ce_pix, hsync, vsync, hblank, vblank; unsigned rgb; } S{(bool)t->ce_pix, (bool)t->hsync, (bool)t->vsync, (bool)t->hblank, (bool)t->vblank, t->rgb};
		if (rq && clk >= nexthv && nexthv) { nexthv = clk + 1 + rnd() % (2 * 955776); if (rnd() & 1) o["h"] = rnd() & 15; else o["v"] = rnd() & 15; t->h_adj = o["h"]; t->v_adj = o["v"]; hvn++; }
		t->clk = t->m_clk = t->s_clk = t->m_pre = t->s_pre = 0; t->eval(); bool ms = t->m_step | t->reset, ss = t->s_step | t->reset;
		if (ms | ss) { t->m_pre = ms; t->s_pre = ss; t->eval(); } t->clk = 1; t->m_clk = ms; t->s_clk = ss; t->eval(); clk++;
		if (t->px_we) cur[t->px_y * 320 + t->px_x] = t->px_c;
		if (t->coin1 && !pc) coins++; pc = t->coin1;
		if (t->late) late++; owed = std::max(owed, (int)t->owed);
		if (t->px_end) { q.push_back({fr, cur}); if (q.size() > 4) q.erase(q.begin()); }
		if (S.ce_pix) {
			if (S.hsync && !ph) { if (settle <= 0 && clk - hb < 3000) hpos.add(clk - hb); if (lh >= 0 && settle <= 0) line.add(clk - lh); lh = hr = clk; lines++; if (S.vsync) vsl++; }
			if (!S.hsync && ph && settle <= 0) hsw.add(clk - hr);
			if (S.vsync && !pv) { if (vclk >= 0 && settle <= 0) vline.add((clk - vclk)); if (settle <= 0) vpos.add(clk - vb); vclk = clk; }
			if (!S.vsync && pv) { if (settle <= 0) vsw.add(clk - vclk); }
			ph = S.hsync; pv = S.vsync;
			if (!S.hblank && !S.vblank) { if (ox < 320 && oy < 240) { auto i = col.find(S.rgb); out[oy * 320 + ox] = i == col.end() ? 0 : i->second; } ox++; }
			if (S.hblank && !phb) { if (S.hblank) hb = clk; if (ox && settle <= 0) wid.add(ox); if (ox) oy++; ox = 0; }
			if (S.vblank && !pb) { vb = clk;
				if (settle <= 0) hei.add(oy); int rows = oy; if (settle > 0) settle--; oy = 0; shown++;
				std::vector<u8> z = out; int nl = rows == 230 ? 230 : 240; z.resize(nl * 320); if (o["flip"]) std::reverse(z.begin(), z.end());
				auto cutl = [&](const std::vector<u8> &p) { if (nl == 240) return p; std::vector<u8> r(230 * 320); carve(p.data(), r.data(), o["flip"]); return r; };
				if (o["pix"] && shown % o["pix"] == 0) fwrite(out.data(), 1, out.size(), pic);
				bool ok = false; for (int i = (int)q.size() - 1; i >= 0 && !ok; i--) if (cutl(q[i].second) == z) { ok = true; if (q[i].first == lastn) sameagain++; lastn = q[i].first; }
				if (ok) same++; else if (settle <= 0 && q.size() > 3) torn++;
			}
			phb = S.hblank; pb = S.vblank;
		}
		if ((acc += 48000 * 11) >= 630000000) { acc -= 630000000; fwrite(&t->audio, 2, 1, au); }
	};
	apply(); t->reset = 1; t->locked = t->load = 0; for (int i = 0; i < 50; i++) tick(); t->locked = 1; t->rom_wr = 0;
	for (int i = 0; i < 20; i++) tick(); while (t->rom_wait) tick();
	t->load = 1; for (int i = 0; i < 8; i++) tick(); while (t->rom_wait) tick();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; tick(); while (t->rom_wait) tick(); }
	t->load = 0; fprintf(log, "loading %lld clk: ", clk); report(-1);
	for (int i = 0; i < 64; i++) tick(); apply(); ll next = clk;
	bool pe = 0; auto go = [&]() { auto z = sc.equal_range(fr); bool rep = false; for (auto i = z.first; i != z.second; ++i) { auto &n = i->second.first; if (!rep && (n == "h" || n == "v" || n == "flip" || n == "original" || n == "narrow")) { rep = true; report(fr); } if (n == "mouse") { mt = !mt; int v = i->second.second; int x = v % 1000, y = v / 1000; if (abs(x) > 500) x = 0; t->mouse = mt << 24 | (y & 255) << 16 | (x & 255) << 8 | (y < 0) << 5 | (x < 0) << 4; } else o[n] = i->second.second; } apply(); };
	go(); nexthv = clk + 100000;
	while (fr < frames) { tick(); if (t->px_end && !pe) { fr++; go(); if (o["from"] && fr >= o["from"]) fprintf(log, "stick %ld y %d x %d\n", fr, t->stick_y, t->stick_x); } pe = t->px_end; }
	report(fr); if (rq) fprintf(log, "H/V Position changed %lld times\n", hvn); pclose(pic); fclose(au); fclose(log); return 0;
}
