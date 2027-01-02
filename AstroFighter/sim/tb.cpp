// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 82.77 kHz) and a log of register writes.
//
//   tb rom.bin game frames out_prefix [key=value ...]
//   keys: in0 dsw cocktail nmi prom prot toggle scr flip l280 first every script
//
// script is a text file with lines "frame name value" that change an input.
#include "Vastrof_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>

int main(int argc, char **argv)
{
	if (argc < 5) { fprintf(stderr, "usage: tb rom game frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"in0",0xff},{"dsw",0},{"cocktail",0},{"nmi",0},{"prom",0},
		{"prot",0},{"toggle",0},{"scr",0},{"flip",0},{"l280",0},{"t0",0},{"t1",0},{"phase",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0}};
	std::vector<int> replay; size_t rp = 0; std::vector<long> irqs; std::vector<int> a3; size_t ap = 0; size_t ri = 0; long cyc = -1;
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 5; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) {
				std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "replay") { std::ifstream f(v); std::string x; while (f >> x) replay.push_back(strtol(x.c_str(), 0, 16)); }
		else if (k == "irqs") { std::ifstream f(v); long x; while (f >> x) irqs.push_back(x); }
		else if (k == "a3") { std::ifstream f(v); std::string x; while (f >> x) a3.push_back(strtol(x.c_str(), 0, 16)); }
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x4120, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[3]);
	std::string prefix = argv[4];
	auto *t = new Vastrof_board;
	auto apply = [&]() {
		t->in0 = opt["in0"]; t->dsw = opt["dsw"]; t->cocktail = opt["cocktail"]; t->nmi = opt["nmi"];
		t->prom_mod = opt["prom"]; t->copy_prot = opt["prot"]; t->coin_toggle = opt["toggle"];
		t->scrambled = opt["scr"]; t->osd_flip = opt["flip"]; t->lines280 = opt["l280"] | opt["t280"]; t->steps_h0 = opt["l280"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->pause = opt["pause"];
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };

	t->game = atoi(argv[2]); t->reset = 1; t->rom_wr = 0; apply();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();
	// release the reset at the start of the blanking, as MAME does, 'phase' CPU clocks later
	while (t->vblank) tick();
	while (!t->vblank) tick();
	for (long i = 0; i < opt["phase"] * 32; i++) tick();
	t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	FILE *tr = opt["t1"] ? fopen((prefix + ".trace").c_str(), "w") : nullptr;
	FILE *wl = fopen((prefix + ".wr").c_str(), "w");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"];
	while (fr < frames) {
		bool ce = t->ce_pix;
		if (rp < replay.size()) {
			t->rep_en = 1; t->rep_vbl = !(replay[rp] & 0x80);
			if (t->dbg_ce && !t->dbg_we && (t->dbg_ab & 0xe007) == 0xa001) rp++;
		}
		else { t->rep_en = !irqs.empty(); t->rep_vbl = !t->vblank; }
		t->rep_a3_en = ap < a3.size(); if (t->rep_a3_en) t->rep_a3 = (a3[ap] >> 3) & 1;
		if (t->rep_a3_en && t->dbg_ce && !t->dbg_we && (t->dbg_ab & 0xe007) == 0xa003) ap++;
		// interrupts at the bus cycle where MAME took them, counted from the reset vector
		t->rep_irq = ri < irqs.size() && cyc == irqs[ri];
		if (t->dbg_ce) {
			if (t->rep_irq) ri++;
			if (cyc >= 0 || t->dbg_ab == 0xfffc) cyc++;
			if (cyc == 0) cyc = 1;
		}
		if (t->dbg_ce && fr >= opt["t0"] && fr < opt["t1"]) fprintf(tr, "%ld %c %04x %d %ld %zu\n", fr, t->dbg_we ? 'w' : 'r', (unsigned)t->dbg_ab, (int)t->rep_irq, cyc, ri);
		if (t->dbg_wr) fprintf(wl, "%ld %x %02x\n", fr, (unsigned)t->dbg_a, (unsigned)t->dbg_d);
		tick(); clk++;
		if (clk % 256 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (fr >= first && (fr - first) % every == 0 && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			img.clear(); lines = 0; w = 0; fr++;
			auto r = script.equal_range(fr);
			for (auto i = r.first; i != r.second; ++i) opt[i->second.first] = i->second.second;
			apply();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); fclose(wl); if (tr) fclose(tr);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld, flip %d\n", 21190.0 / hs_period,
		21190000.0 / vs_period, width, t->flip_latch);
	return 0;
}
