// Runs the board as MAME does and saves the same things as cap.lua.
// tb rom frames prefix [key=value]
//   mame=1    picture rate, interrupt, sound and unturned picture of MAME
//   first= every=   which frames to save    script=file  lines "frame name value"
//   ram=1     save memory    render=1  save the picture made from memory in one go (.ren), as MAME draws
//   edge=1    look at the picture just before the dot clock instead of just after
//   log=f     writes to sound and latch     quiet=1  no pictures
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
typedef std::vector<unsigned char> bytes;
static bytes rom(0x7340, 0);

// MAME's screen_update on a dump: 800 RAM, 400 characters, 400 colours, 100 stones, latch
static void render(const bytes &s, bytes &out)
{
	const unsigned char *vr = &s[0x800], *cr = &s[0xC00], *st = &s[0x1000], *ch = &rom[0x5000], *bx = &rom[0x7000], *by = &rom[0x7100], *bd = &rom[0x7200], *pal = &rom[0x7300];
	bool board = !(s[0x1100] & 4); static int idx[256][256];
	for (auto &l : idx) for (int &p : l) p = 0x20;
	if (board) for (int pass = 0; pass < 3; pass++) for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) {
		int d = bd[bx[x] + (by[y] << 4)], m = st[(((255 - x - 2) / 14) | (((255 - y - 10) / 14) << 4)) & 0xff], c = -1;
		if (pass == 0) { c = 0x20; if (d & 1) c = 0x21; if (d & 2) c = 0x20; }
		if (pass == 1 && (d & 4)) c = m & 1 ? 0x2f : m & 2 ? 0x22 : -1;
		if (pass == 2 && (d & 8)) c = m & 4 ? 0x2f : m & 8 ? 0x22 : -1;
		if (c >= 0) idx[(255 - y - 1) & 255][(255 - x + 7) & 255] = c;
	}
	out.clear();
	for (int y = 16; y < 240; y++) for (int x = 0; x < 256; x++) {
		int t = (y >> 3) * 32 + (x >> 3), a = cr[t], fx = (a & 0x40 ? ~x : x) & 7, fy = (a & 0x80 ? ~y : y) & 7;
		int b = ch[vr[t] * 16 + fy * 2 + (fx >> 2)], k = fx & 3, pen = (b >> (7 - k) & 1) << 1 | (b >> (3 - k) & 1);
		int c = pal[pen ? (a & 15) * 4 + pen : idx[y][x]];
		out.push_back((c & 1) * 0x21 + (c >> 1 & 1) * 0x47 + (c >> 2 & 1) * 0x97);
		out.push_back((c >> 3 & 1) * 0x21 + (c >> 4 & 1) * 0x47 + (c >> 5 & 1) * 0x97);
		out.push_back((c >> 6 & 1) * 0x47 + (c >> 7 & 1) * 0x97);
	}
}

int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> opt = {{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"mame",0},{"ram",0},{"render",0},{"dsw",0x1000},{"joy1",0},{"joy2",0},{"slow",0},{"quiet",0},{"edge",0}};
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f); if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() {
		t->sw = opt["dsw"]; t->joy1 = opt["joy1"]; t->joy2 = opt["joy2"]; t->as_mame = opt["mame"]; t->osd_flip = opt["flip"];
		t->pause = opt["pause"]; t->slow_lines = opt["slow"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { bool m = t->m_step_o; t->clk = 0; t->m_clk = 0; t->eval(); t->clk = 1; t->m_clk = m; t->eval(); };
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second; apply(); };
	run_script(0); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	t->clk = 0; t->eval(); while (!B(vbl_start)) tick(); tick();     // the machine starts where a picture ends, as in MAME
	t->reset = 0;
	auto dump = [&]() {
		bytes d(0x1108, 0);
		for (int i = 0; i < 0x800; i++) d[i] = MEM(main_ram)[i];
		for (int i = 0; i < 0x400; i++) { d[0x800 + i] = MEM(tile_ram)[i]; d[0xC00 + i] = MEM(attr_ram)[i]; }
		for (int i = 0; i < 0x100; i++) d[0x1000 + i] = MEM(cell_ram)[i];
		d[0x1100] = B(latch) & 0x06;
		return d;
	};
	auto save = [&](long fr, const char *e, const bytes &d) { char nm[600]; snprintf(nm, sizeof nm, "%s_%05ld.%s", prefix.c_str(), fr, e); FILE *o = fopen(nm, "wb"); fwrite(d.data(), 1, d.size(), o); fclose(o); };
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	const double hz = 12.288e6; double next_au = 0;
	bytes img, ren; long fr = 0, clk = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0, height = 0; bool pvb = false, phs = false, pvs = false, phb = true;
	long first = opt["first"], every = opt["every"], shown = 0; bool ended = false, quiet = opt["quiet"];
	while (shown < frames) {
		bool ce = t->ce_pix, vbl = B(vbl_start);
		if (log && B(wr)) {
			int a = B(a), d = B(dout);
			if ((a & 0xF000) == 0x6000 || ((a & 0xF800) == 0x7000 && (a & 7))) fprintf(log, "%.6f %c%02X %X\n", clk / hz, (a >> 12) == 7 ? 'l' : (a & 0x800) ? 'p' : 'a', a & 31, (a >> 12) == 7 ? d >> 1 & 1 : d & 15);
		}
		if (vbl) {
			ended = true; fr++;
			bool want = fr >= first && (fr - first) % every == 0;
			if (want && (opt["ram"] || opt["render"])) {
				bytes d = dump();
				if (opt["ram"]) save(fr, "ram", d);
				if (opt["render"]) { render(d, ren); save(fr, "ren", ren); }
			}
			run_script(fr);
		}
		bool pre = opt["edge"]; struct { bool hs, vs, hb, vb; unsigned rgb; } o{(bool)t->hsync, (bool)t->vsync, (bool)t->hblank, (bool)t->vblank, t->rgb};
		tick(); clk++;
		if (clk / hz >= next_au) { short s = (short)t->audio; fwrite(&s, 2, 1, au); next_au += 1 / 48000.0; }
		if (!ce) continue;
		if (!pre) o = {(bool)t->hsync, (bool)t->vsync, (bool)t->hblank, (bool)t->vblank, t->rgb};
		if (o.hs && !phs) { hp = clk - lhs; lhs = clk; }
		if (o.vs && !pvs) { vp = clk - lvs; lvs = clk; }
		if (!o.hb && !o.vb) { if (!quiet) { img.push_back(o.rgb >> 16); img.push_back(o.rgb >> 8); img.push_back(o.rgb); } w++; }
		if (o.hb && !phb && !o.vb) { width = w; w = 0; lines++; }
		if (o.vb && !pvb) {
			if (ended) { shown = fr; height = lines; if (!quiet && fr >= first && (fr - first) % every == 0) save(fr, "rgb", img); }
			img.clear(); w = 0; lines = 0;
		}
		phs = o.hs; pvs = o.vs; pvb = o.vb; phb = o.hb;
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, %ld x %ld\n", hz / 1000 / hp, hz / vp, width, height);
	return 0;
}
