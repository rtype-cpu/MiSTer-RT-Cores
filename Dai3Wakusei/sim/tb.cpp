// Runs the board with a ROM image and writes frames (PPM), sound (s16le,
// 48077 Hz) and a log of the three output ports.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: in0 in1 white bw prot runaway upright flip hadj vadj pause first every script=<file> log=<file>
//         dump=<file> (each frame: 3 ports, 0, screen memory, work RAM)
//
// in0 and in1 are the bytes the program reads. script has lines "frame name
// value" that change a key while the game runs.
#include "Vsiv01_board.h"
#include "Vsiv01_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"in0",0},{"in1",0},{"white",0},{"bw",0},{"prot",0},{"runaway",0},{"upright",0},{"flip",0},
		{"hadj",0},{"vadj",0},{"pause",0},{"reset",0},{"first",0},{"every",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	FILE *log = nullptr, *dump = nullptr;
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
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "dump") dump = fopen(v.c_str(), "wb");
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x2000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	size_t got = fread(rom.data(), 1, rom.size(), f); fclose(f); (void)got;
	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vsiv01_board;
	auto apply = [&]() {
		t->in0 = opt["in0"]; t->in1 = opt["in1"]; t->white_dip = opt["white"]; t->black_white = opt["bw"];
		t->protection = opt["prot"]; t->runaway = opt["runaway"]; t->upright = opt["upright"]; t->osd_flip = opt["flip"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->pause = opt["pause"]; t->reset = opt["reset"];
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// the game starts with the end of a picture, as in MAME
	while (t->vblank) tick();
	while (!t->vblank) tick();
	apply();

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0, clk = 0, last_hs = 0, last_vs = 0, hsp = 0, vsp = 0, w = 0, width = 0, lines = 0;
	bool pvb = true, phs = false, pvs = false, phb = true; int old = -1;
	long first = opt["first"], every = opt["every"];
	auto *r = t->rootp;
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick(); clk++;
		int now = r->siv01_board__DOT__snd1 | r->siv01_board__DOT__snd2 << 8 | r->siv01_board__DOT__snd3 << 16;
		if (now != old && log) fprintf(log, "%ld %02x %02x %02x %.1f\n", fr, now & 255, (now >> 8) & 255, now >> 16, clk / 4.0);
		old = now;
		if (clk % 208 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (t->hsync && !phs) { hsp = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vsp = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++; }
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (dump) {
				unsigned char p[4] = {(unsigned char)now, (unsigned char)(now >> 8), (unsigned char)(now >> 16), 0};
				fwrite(p, 1, 4, dump);
				fwrite(&r->siv01_board__DOT__vram__DOT__mem[0], 1, 0x4000, dump);
				fwrite(&r->siv01_board__DOT__ram__DOT__mem[0], 1, 0x400, dump);
			}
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
	fclose(au); if (log) fclose(log); if (dump) fclose(dump);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", 10000.0 / hsp, 1e7 / vsp, width);
	return 0;
}
