// Plays a script and compares every picture behind shorter_picture.sv with the board's own picture.
//   test_shorter rom frames changes [key=value ...]   keys: t9000 dsw sys a b flip nv script seed mode h v ppm
// changes=0: mode, h and v stay as given and the places of picture and syncs are printed.
// Otherwise mode, H and V Position change at random moments and the game is paused now and then.
#include "Vshorter_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <fstream>
#include <map>
#include <random>
#include <string>
#include <vector>
typedef std::vector<unsigned> pic;
static std::vector<unsigned char> load(const char *n, size_t size) { std::vector<unsigned char> d(size); FILE *f = fopen(n, "rb"); if (!f) { perror(n); exit(2); } size_t g = fread(d.data(), 1, size, f); (void)g; fclose(f); return d; }
// Takes a picture like the video output does: everything at ce.
struct Eye { pic p; bool vb = true, hb = true; long w = 0, bad = 0, lines = 0; std::deque<pic> done;
	void ce(bool hbl, bool vbl, unsigned rgb) {
		if (!hbl && hb) { if (vb && !vbl) { p.clear(); lines = 0; } if (!vb && vbl) { if (lines != 236) bad++; done.push_back(p); } vb = vbl; w = 0; }
		if (!hbl && !vb) { p.push_back(rgb); w++; }
		if (hbl && !hb && !vb) { lines++; if (w != 272) bad++; }
		hb = hbl; } };
int main(int argc, char **argv)
{
	long frames = atol(argv[2]), changes = atol(argv[3]); std::string nv, ppm; std::multimap<long, std::pair<std::string,long>> script;
	std::map<std::string, long> o = {{"t9000",0},{"dsw",0},{"sys",0xfc},{"a",0xff},{"b",0xff},{"flip",0},{"seed",1},{"mode",0},{"h",0},{"v",0}};
	for (int i = 4; i < argc; i++) { std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "nv") nv = v; else if (k == "ppm") ppm = v; else if (k == "script") { std::ifstream f(v); long fr; std::string n, x; while (f >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } else o[k] = strtol(v.c_str(), 0, 0); }
	auto *t = new Vshorter_top; std::mt19937 rnd(o["seed"]); auto rom = load(argv[1], 0x8020);
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto apply = [&]() { t->dsw = o["dsw"]; t->in_system = o["sys"]; t->in_a = o["a"]; t->in_b = o["b"]; t->osd_flip = o["flip"]; t->t9000 = o["t9000"]; };
	apply(); t->mode = o["mode"]; t->h_adj = o["h"] & 15; t->v_adj = o["v"] & 15; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	if (nv.size()) { auto d = load(nv.c_str(), 4096); for (int i = 0; i < 4096; i++) { t->nv_we = 1; t->nv_addr = i; t->nv_din = d[i]; tick(); } t->nv_we = 0; }
	for (int i = 0; i < 2000; i++) tick(); t->reset = 0;
	const long FC = 352L * 258 * 8; Eye e0, e1; long fr = 0, equal = 0, diff = 0, n = 0, clk = 0, pauses = 0; long next = 3 * FC, pon = 50 * FC, poff = -1; bool pvb = true;
	std::map<long,long> hw, vw, hp, vp, gap, first, len; bool ph = false, pv = false, lv = false, phb = true; long h0 = -1, v0 = -1, lce = -1, d0 = -1; std::map<int,long> per;
	while (fr < frames) {
		if (changes && clk == next && n < changes) { t->mode = rnd() % 3; if (rnd() % 2) t->h_adj = rnd() & 15; if (rnd() % 2) t->v_adj = rnd() & 15; n++; next = clk + 1 + rnd() % (2 * frames * FC / changes); per[t->mode]++; }
		if (changes && clk == pon) { t->pause = 1; pauses++; poff = clk + 1 + rnd() % (40 * FC); }
		if (changes && clk == poff) { t->pause = 0; pon = clk + 1 + rnd() % (100 * FC); }
		if (t->ce0) e0.ce(t->hb0, t->vb0, t->rgb0);
		if (t->ce1) { e1.ce(t->hb1, t->vb1, t->rgb1); if (lce >= 0) gap[clk - lce]++; lce = clk;
			if (clk > 2 * FC) {
				// the output takes the vertical sync at the start of a line sync
				if (t->hs1 && !ph) { if (h0 >= 0) hp[clk - h0]++; h0 = clk; if (t->vs1 && !lv) { if (v0 >= 0) vp[(clk - v0) / 2816]++; v0 = clk; } if (!t->vs1 && lv) vw[(clk - v0 + 1408) / 2816]++; lv = t->vs1; }
				if (!t->hs1 && ph) hw[clk - h0]++;
				if (!t->hb1 && phb && h0 >= 0) { first[clk - h0]++; d0 = clk; } if (t->hb1 && !phb && d0 >= 0) len[clk - d0]++;
				ph = t->hs1; phb = t->hb1; } }
		tick(); clk++;
		while (e0.done.size() && e1.done.size()) { fr++; bool ok = e0.done[0] == e1.done[0]; ok ? equal++ : diff++;
			if (!ok && diff < 4) { size_t i = 0; while (i < e0.done[0].size() && i < e1.done[0].size() && e0.done[0][i] == e1.done[0][i]) i++; printf("picture %ld: %zu and %zu dots, first difference at %zu\n", fr, e0.done[0].size(), e1.done[0].size(), i); }
			if (fr == frames && ppm.size()) { FILE *f = fopen(ppm.c_str(), "wb"); fprintf(f, "P6 272 236 255\n"); for (auto c : e1.done[0]) { fputc(c >> 16, f); fputc(c >> 8 & 255, f); fputc(c & 255, f); } fclose(f); }
			e0.done.pop_front(); e1.done.pop_front(); auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; apply(); }
	}
	auto show = [](const char *s, std::map<long,long> &m) { printf("%s", s); int k = 0; for (auto &x : m) { if (++k > 6 && &x != &*m.rbegin()) continue; printf(" %ld (%ld)", x.first, x.second); } puts(""); };
	printf("%ld pictures equal, %ld different, %ld with a wrong size; %ld changes (off %ld, 6%% %ld, 12%% %ld), %ld pauses\n", equal, diff, e0.bad + e1.bad, n, per[0], per[1], per[2], pauses);
	show("line sync, clocks:", hw); show("line to line:", hp); show("screen sync, lines:", vw); show("screen to screen, lines:", vp); show("clocks per dot:", gap); show("line sync to picture:", first); show("picture length:", len);
	bool ok = !diff && !e0.bad && !e1.bad && hw.begin()->first >= 120 && hw.rbegin()->first <= 136 && vw.size() == 1 && vw.count(2) && gap.begin()->first >= 7 && hp.rbegin()->first < 5632;
	puts(ok ? "all good" : "FAULT"); return !ok;
}
