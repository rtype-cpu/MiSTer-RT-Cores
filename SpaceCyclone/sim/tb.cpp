// Runs the board as MAME does and saves the same things as cap.lua.
// tb rom frames prefix [key=value]
//   mame=1    clocks of MAME, and collisions found at the end of the picture as in MAME
//   first= every=   which frames to save    script=file  lines "frame name value"
//   pokeXXXX in a script writes a byte of the work RAM, to reach later scenes sooner
//   ram=1     save memory    render=1  save the picture made from memory in one go (.ren), as MAME draws
//   changes=1 save which dots changed in memory while the picture was drawn (.chg: 1 bitmap, 2 sprite, 4 stars)
//   pauses=n seed= from= to=   n pauses at random moments between two frames, each up to 3 pictures long
//   shorter=1|2  the shorter pictures, only when built with FULL=1 build.sh
//   early=1   reads the picture before the clock edge of ce_pix, as the video framework does, not after it
//   timed=f   lines "seconds coin1|coin2|pokeXXXX value" at any moment    watch=addr  logs changes of one byte of RAM
//   state=f   no processors: show the memory saved in f    log=f  writes to sound and ports
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
#ifdef FULL_CLOCK
const int FULL = 2;   // all clocks, needed for shorter=1 or 2
#else
const int FULL = 1;
#endif
typedef std::vector<unsigned char> bytes;
static bytes rom(0x6000, 0);

// MAME's screen_update, on a dump (400 RAM, 5400 bitmap, 8 registers). Returns the collision.
static bool render(const bytes &s, bytes &out)
{
	const unsigned char *vr = &s[0x400], *g = &s[0x5800], *spr = &rom[0x5000], *pal = &rom[0x5800], *star = &rom[0x5C00];
	bool hit = false; out.assign(256 * 224 * 3, 0);
	for (int y = 0; y < 224; y++) for (int x = 0; x < 256; x++) {
		int a = y * 32 + x / 8, c = 0, rgb = 0;
		for (int p = 0; p < 3; p++) c |= (vr[a + 0x1C00 * p] >> (x & 7) & 1) << p;
		int sx = (x + g[4]) & 255, sy = (y + 32) & 255, st = star[(sy >> 3) << 5 | sx >> 3] & 15;
		if (x >= 64 && (sx & 7) == 7 && (sy & 7) == 7 && st) rgb = ((g[5] + (st << 2)) >> 3) & 7;
		if (c) rgb = c;
		int px = x - (0xE0 - g[0]), py = y - (0xE0 - g[1]);
		if (px >= 0 && px < 32 && py >= 0 && py < 32) {
			int d = spr[(g[3] & 7) * 256 + (px >> 2) * 32 + py], k = px & 3;
			int pix = (d >> (7 - k) & 1) << 1 | (d >> (3 - k) & 1);
			if (pix) { int q = pal[(g[2] & 3) * 4 + pix]; rgb = (q >> 2 & 1) | (q & 2) | (q & 1) << 2; if (c == 7) hit = true; }
		}
		for (int k = 0; k < 3; k++) out[(y * 256 + x) * 3 + k] = rgb >> k & 1 ? 255 : 0;
	}
	return hit;
}

int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> opt = {{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"mame",0},{"ram",0},{"render",0},{"dsw",0xE5},{"joy1",0},{"joy2",0},{"fx",0},{"changes",0},{"early",0},{"shorter",0},{"coin1",0},{"coin2",0},{"watch",0},{"pauses",0},{"seed",1},{"from",300},{"to",1800}};
	std::multimap<long, std::pair<std::string,long>> script; std::string state; std::vector<std::pair<double, std::pair<std::string,long>>> timed; size_t nt = 0; int seen = -1; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "timed") { std::ifstream f(v); double s; std::string n, x; while (f >> s >> n >> x) timed.push_back({s, {n, strtol(x.c_str(), 0, 0)}}); }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f); if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->joy1 = opt["joy1"] | opt["coin1"]; t->joy2 = opt["joy2"] | opt["coin2"]; t->as_mame = opt["mame"]; t->osd_flip = opt["flip"];
		t->pause = opt["pause"]; t->effects_on = opt["fx"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->shorter = opt["shorter"] & 3;
	};
	auto tick = [&]() { bool m = t->m_step_o, s = t->s_step_o; t->clk = 0; t->m_clk = 0; t->s_clk = 0; t->eval(); t->clk = 1; t->m_clk = m; t->s_clk = s; t->eval(); };
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { auto &k = i->second.first; if (k.substr(0, 4) == "poke") MEM(main_ram)[strtol(k.c_str() + 4, 0, 16) & 0x3FF] = i->second.second; else opt[k] = i->second.second; } apply(); };
	run_script(0); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	bytes st;
	if (state.size()) {
		f = fopen(state.c_str(), "rb"); st.resize(0x5808); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x1C00; i++) MEM(vram)[i] = st[0x400 + i] | st[0x2000 + i] << 8 | st[0x3C00 + i] << 16;
	}
	t->clk = 0; t->eval(); while (!B(vbl_start)) tick(); tick();     // the machine starts where a picture ends, as in MAME
	t->reset = state.size() ? 1 : 0;
	auto dump = [&]() {
		bytes d(0x5808, 0);
		for (int i = 0; i < 0x400; i++) d[i] = MEM(main_ram)[i];
		for (int i = 0; i < 0x1C00; i++) { unsigned v = MEM(vram)[i]; for (int p = 0; p < 3; p++) d[0x400 + 0x1C00 * p + i] = v >> (8 * p); }
		unsigned char g[8] = {(unsigned char)B(spr_x), (unsigned char)B(spr_y), (unsigned char)B(spr_colour), (unsigned char)B(spr_code), (unsigned char)B(scroll), (unsigned char)B(frame), (unsigned char)B(ctrl), 0};
		for (int i = 0; i < 8; i++) d[0x5800 + i] = g[i];
		return d;
	};
	auto save = [&](long fr, const char *e, const bytes &d) { char nm[600]; snprintf(nm, sizeof nm, "%s_%05ld.%s", prefix.c_str(), fr, e); FILE *o = fopen(nm, "wb"); fwrite(d.data(), 1, d.size(), o); fclose(o); };
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	const double hz = (opt["mame"] ? 20e6 : 19.974e6) * FULL; double next_au = 0;
	bytes img, ren, old_chg; long fr = 0, clk = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0, height = 0; bool pvb = false, phs = false, pvs = false, phb = true, pc = false;
	const long FRAME = 320 * 262 * 4 * FULL; std::mt19937 rnd(opt["seed"]); std::vector<long> at; bytes chg(256 * 224, 0);
	for (long i = 0; i < opt["pauses"]; i++) at.push_back(std::uniform_int_distribution<long>(opt["from"] * FRAME, opt["to"] * FRAME)(rnd));
	std::sort(at.begin(), at.end()); size_t np = 0; long real = 0, until = -1, stopped = 0, mi = 0, si = 0; bool pmi = false, psi = false;
	auto box = [&](int gx, int gy) { for (int y = std::max(0, 0xE0 - gy); y < std::min(224, 0x100 - gy); y++) for (int x = std::max(0, 0xE0 - gx); x < std::min(256, 0x100 - gx); x++) chg[y * 256 + x] |= 2; };
	long first = opt["first"], every = opt["every"], shown = 0; bool ended = false;
	while (shown < frames) {
		if (st.size()) { B(spr_x) = st[0x5800]; B(spr_y) = st[0x5801]; B(spr_colour) = st[0x5802]; B(spr_code) = st[0x5803]; B(scroll) = st[0x5804]; B(frame) = st[0x5805]; }
		bool run = B(run), ce = t->ce_pix, vbl = B(vbl_start) && run, io = B(iow), sw = B(swr);
		if (log && io) { int a = B(ma) & 255, d = B(mdo); if (a == 3 || a == 0xE || a == 0xF) fprintf(log, "%.6f m%02X %02X\n", clk / hz, a, d); }
		if (log && sw && (B(sa) >> 12) == 3) { int a = B(sa) & 7; if (a == 0 || a == 2 || a == 3) fprintf(log, "%.6f s%d %02X\n", clk / hz, a, B(sdo)); }
		if (vbl) {
			ended = true; fr++;
			bool want = fr >= first && (fr - first) % every == 0;
			if (opt["mame"] || (want && (opt["ram"] || opt["render"]))) {
				bytes d = dump(); d[0x5805] = B(frame);
				bool h = render(d, ren);
				if (opt["mame"]) B(hit_now) = h;
				if (want && opt["ram"]) save(fr, "ram", d);
				if (want && opt["render"]) save(fr, "ren", ren);
			}
			if (opt["changes"]) { if (want) old_chg = chg; std::fill(chg.begin(), chg.end(), 0); }
			run_script(fr);
		}
		// clk counts the time of the game, real the time that passes
		if (opt["pauses"]) {
			if (until >= 0 && real >= until) { until = -1; t->pause = opt["pause"] = 0; }
			if (until < 0 && np < at.size() && clk >= at[np]) { until = real + 1 + rnd() % (3 * FRAME); t->pause = opt["pause"] = 1; np++; }
		}
		while (nt < timed.size() && clk / hz >= timed[nt].first) { auto &k = timed[nt].second.first; if (k.substr(0, 4) == "poke") MEM(main_ram)[strtol(k.c_str() + 4, 0, 16) & 0x3FF] = timed[nt].second.second; else { opt[k] = timed[nt].second.second; apply(); } if (log) fprintf(log, "%.6f %s %02lX\n", clk / hz, timed[nt].second.first.c_str(), timed[nt].second.second); nt++; }
		if (opt["watch"] && MEM(main_ram)[opt["watch"] & 0x3FF] != seen) { seen = MEM(main_ram)[opt["watch"] & 0x3FF]; if (log) fprintf(log, "%.6f ram %02X\n", clk / hz, seen); }
		unsigned px = t->rgb; bool phsy = t->hsync, pvsy = t->vsync, phbl = t->hblank, pvbl = t->vblank;
		bool watch = opt["changes"] && B(v) < 224, vw = watch && B(mwr) && B(sel_vram); int va = vw ? B(va) & 0x1FFF : 0; unsigned ov = vw ? MEM(vram)[va] : 0;
		int port = watch && io ? B(ma) & 255 : 0; if (port == 4 || port == 5 || port == 8 || port == 9) box(B(spr_x), B(spr_y));
		if (B(m_inta) && !pmi) { mi++; if (log) fprintf(log, "%.6f mint 00\n", clk / hz); }
		if (B(s_inta) && !psi) { si++; if (log && opt["pauses"] >= 0) fprintf(log, "%.6f sint 00\n", clk / hz); }
		pmi = B(m_inta); psi = B(s_inta);
		tick(); real++; if (run) clk++; else stopped++;
		if (vw) { unsigned d = ov ^ MEM(vram)[va]; d = (d | d >> 8 | d >> 16) & 255; for (int k = 0; k < 8; k++) if (d >> k & 1) chg[va * 8 + k] |= 1; }
		if (port == 4 || port == 5) box(B(spr_x), B(spr_y));
		if (port == 10) for (auto &c : chg) c |= 4;
		if (log && B(coin) != pc) { pc = B(coin); fprintf(log, "%.6f coin %02X\n", clk / hz, pc); }
		if (clk / hz >= next_au) { short s = (short)t->audio; fwrite(&s, 2, 1, au); next_au += 1 / 48000.0; }
		if (!ce) continue;
		if (!opt["early"]) { px = t->rgb; phsy = t->hsync; pvsy = t->vsync; phbl = t->hblank; pvbl = t->vblank; }
		if (phsy && !phs) { hp = real - lhs; lhs = real; }
		if (pvsy && !pvs) { vp = real - lvs; lvs = real; }
		if (!phbl && !pvbl) { img.push_back(px >> 16); img.push_back(px >> 8); img.push_back(px); w++; }
		if (phbl && !phb && !pvbl) { width = w; w = 0; lines++; }
		if (pvbl && !pvb) {
			if (ended) { shown = fr; height = lines; if (fr >= first && (fr - first) % every == 0) { save(fr, "rgb", img); if (opt["changes"]) save(fr, "chg", old_chg); } ended = false; }
			img.clear(); w = 0; lines = 0;
		}
		phs = phsy; pvs = pvsy; pvb = pvbl; phb = phbl;
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, %ld x %ld\n", hz / 1000 / hp, hz / vp, width, height);
	printf("game %.4f s, stopped %.4f s in %zu pauses, main interrupts %ld, sound interrupts %ld\n", clk / hz, stopped / hz, np, mi, si);
	return 0;
}
