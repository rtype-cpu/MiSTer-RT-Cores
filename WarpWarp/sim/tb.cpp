// Runs the board with a ROM image and writes frames (PPM) and sound (s16le at
// 48 kHz). log=1 adds prefix.log with every write to a register, "CPU clock,
// address, value", for the comparison with mame_writes.lua.
//
//   tb rom.bin game frames out_prefix [key=value ...]
//   keys: sw0 sw1 dsw vol flip film mono fastv hadj vadj pause first every log align script
//   align=1 starts the CPU at the start of the vertical blanking and the sound
//   counters at zero, as MAME does
//
// script is a text file with lines "frame name value" that change an input.
#include "Vwarpwarp_board.h"
#include "Vwarpwarp_board___024root.h"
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
	std::map<std::string, long> opt = {{"sw0",0xff},{"sw1",0xff},{"dsw",0},{"vol",0x60},{"flip",0},{"film",0},
		{"mono",0},{"fastv",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"log",0},{"align",0}};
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
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x4800, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[3]);
	std::string prefix = argv[4];
	auto *t = new Vwarpwarp_board;
	auto apply = [&]() {
		// the coin door as in controls.sv; nolock=1 for the machine without a lockout
		static bool coin_old[2], coin_in[2];
		int refused = 0;
		for (int i = 0; i < (t->game == 0 || t->game == 4 ? 2 : 1); i++) {
			bool coin = !(opt["sw0"] >> i & 1);
			if (coin && !coin_old[i]) coin_in[i] = t->coin_open || opt["nolock"];
			coin_old[i] = coin;
			if (coin && !coin_in[i]) refused |= 1 << i;
		}
		t->sw0 = opt["sw0"] | refused; t->sw1 = opt["sw1"]; t->dsw = opt["dsw"]; t->vol = opt["vol"];
		t->osd_flip = opt["flip"]; t->film = opt["film"]; t->mono = opt["mono"]; t->fast_v = opt["fastv"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->pause = opt["pause"];
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };

	t->game = atoi(argv[2]); t->reset = 1; t->rom_wr = 0; apply(); if (opt["align"]) t->pause = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	if (!opt["align"]) for (int i = 0; i < 200; i++) tick();
	else {
		// pause holds the sound counters; the CPU needs the last clocks for its reset
		t->pause = 1;
		while (t->vblank) tick();
		while (!t->vblank) tick();
		for (int i = 0; i < 384 * 264 * 8 - 200; i++) tick();
		t->pause = opt["pause"];
		for (int i = 0; i < 200; i++) tick();
	}
	t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	FILE *lg = opt["log"] ? fopen((prefix + ".log").c_str(), "w") : nullptr;
	auto *r = t->rootp;
	const int gm = atoi(argv[2]);
	auto is_reg = [&](int a) { return gm < 4 ? (a & 0x6000) == 0x6000 : (a & 0x4000) && (a & (gm == 5 ? 0x8000 : 0x2000)); };
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long lamp_clk = -1;
	long first = opt["first"], every = opt["every"];
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick(); clk++;
		if (lg && r->warpwarp_board__DOT__wr && is_reg(r->warpwarp_board__DOT__cpu_a))
			fprintf(lg, "%ld %04x %02x\n", clk / 24, r->warpwarp_board__DOT__cpu_a, r->warpwarp_board__DOT__cpu_dout);
		if (clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (t->lamps && lamp_clk < 0) lamp_clk = clk;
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
			auto e = script.equal_range(fr);
			for (auto i = e.first; i != e.second; ++i) opt[i->second.first] = i->second.second;
			apply();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (lg) fclose(lg);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld, lamps %d flip %d lamp_clk %ld\n", 49152.0 / hs_period,
		49152000.0 / vs_period, width, t->lamps, t->flip_latch, lamp_clk);
	return 0;
}
