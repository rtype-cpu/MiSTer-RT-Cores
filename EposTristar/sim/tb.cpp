// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// about 48 kHz) and a log of port accesses.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: t9000 dsw sys a b flip nowait first every nv=<file> script=<file> log=<file> vram=<frame>
//
// script is a text file with lines "frame name value" that change an input.
#include "Vtristar_board.h"
#include "Vtristar_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>

static std::vector<unsigned char> load(const char *name, size_t size)
{
	std::vector<unsigned char> d(size, 0);
	FILE *f = fopen(name, "rb");
	if (!f) { perror(name); exit(2); }
	size_t n = fread(d.data(), 1, size, f); fclose(f);
	if (n != size) fprintf(stderr, "warning: %s is %zu bytes\n", name, n);
	return d;
}

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"t9000",0},{"dsw",0x28},{"sys",0xfc},{"a",0xff},{"b",0xff},{"flip",0},
		{"nowait",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"reset",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string nv; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) {
				std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "nv") nv = v;
		else if (k == "log") log = fopen(v.c_str(), "w");
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	auto rom = load(argv[1], 0x8020);
	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtristar_board;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->in_system = opt["sys"]; t->in_a = opt["a"]; t->in_b = opt["b"];
		t->osd_flip = opt["flip"]; t->no_wait = opt["nowait"]; t->t9000 = opt["t9000"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->pause = opt["pause"]; t->reset = opt["reset"];
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };

	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	if (nv.size()) {
		auto d = load(nv.c_str(), 0x1000);
		for (size_t i = 0; i < d.size(); i++) { t->nv_we = 1; t->nv_addr = i; t->nv_din = d[i]; tick(); }
		t->nv_we = 0;
	}
	for (int i = 0; i < 2000; i++) tick();
	apply();

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true, pio = false;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0, wd = 0, last_wd = 0, max_wd = 0, resets = 0, waits = 0;
	bool prst = true;
	long first = opt["first"], every = opt["every"];
	auto *r = t->rootp;
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick(); clk++;
		bool rst = r->tristar_board__DOT__rst_n;
		if (prst && !rst) { resets++; printf("watchdog reset in frame %ld\n", fr); }
		prst = rst;
		bool io = !r->tristar_board__DOT__iorq_n && r->tristar_board__DOT__m1_n && (!r->tristar_board__DOT__rd_n || !r->tristar_board__DOT__wr_n);
		if (!io && pio && log) fprintf(log, "%ld %c %02x %02x\n", fr, wd ? 'W' : 'R', (int)last_wd & 255, (int)(last_wd >> 8));
		if (io) { wd = !r->tristar_board__DOT__wr_n; last_wd = (r->tristar_board__DOT__a & 255) | ((wd ? r->tristar_board__DOT__cpu_do : r->tristar_board__DOT__cpu_di) << 8); }
		pio = io;
		if (r->tristar_board__DOT__wd_cnt > max_wd) max_wd = r->tristar_board__DOT__wd_cnt;
		if (clk % 229 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (!r->tristar_board__DOT__wait_n) waits++;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (w) { width = w; w = 0; lines++; }
			if (fr >= first && (fr - first) % every == 0 && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			img.clear(); lines = 0; w = 0; fr++;
			auto q = script.equal_range(fr);
			for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
			apply();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (log) fclose(log);
	double mhz = opt["t9000"] ? 11059.2 : 11000.0;
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld, watchdog max %ld, resets %ld, waiting %.1f%%\n", mhz / hs_period,
		mhz * 1000 / vs_period, width, max_wd, resets, 200.0 * waits / clk);
	return 0;
}
