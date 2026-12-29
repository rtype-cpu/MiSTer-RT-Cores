// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 48 kHz) and a log of port writes.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: game dsw joy joy1 flip nowait longcoin first every window freeze delay hadj vadj script=<file> log=<file> ram=<file>
//
// early=1 reads the picture just before the clock edge with ce_pix, as the
// MiSTer framework does.
// pauses=<seed> stops the board at random times. Stopped pictures are not counted.
//
// script is a text file with lines "frame name value" that change an input.
// freeze=1 draws a chosen picture with the processor stopped, from what is in
// memory at the start of the blank lines. MAME draws its pictures that way.
// poke in a script writes work memory, value = address * 256 + data.
// joy: 1 right, 2 left, 16 fire, 32 start 1, 64 start 2, 128 coin
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <unistd.h>
#include <sys/wait.h>

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"game",0},{"dsw",0},{"joy",0},{"joy1",0},{"flip",0},{"nowait",0},{"longcoin",0},
		{"first",0},{"every",1},{"window",0},{"delay",2000},{"freeze",0},{"pauses",0},{"early",0},{"hadj",0},{"vadj",0},{"pause",0},{"reset",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	FILE *log = nullptr; std::string ram;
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
		else if (k == "ram") ram = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x2400, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	if (fread(rom.data(), 1, rom.size(), f) < 0x2100) fprintf(stderr, "short ROM image\n");
	fclose(f);
	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto apply = [&]() {
		t->game = opt["game"]; t->dsw = opt["dsw"]; t->joy_0 = opt["joy"]; t->joy_1 = opt["joy1"];
		t->osd_flip = opt["flip"]; t->no_wait = opt["nowait"]; t->long_coin = opt["longcoin"]; t->pause = opt["pause"]; t->reset = opt["reset"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (long i = 0; i < opt["delay"]; i++) tick();   // where in the picture the program starts
	apply();

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0;
	bool pvb = true, phs = false, pvs = false, phb = true;
	long clk = 0, last_hs = 0, last_vs = 0, hs_p = 0, vs_p = 0, w = 0, width = 0, lines = 0, waits = 0;
	double au_t = 0;
	long first = opt["first"], every = opt["every"], window = opt["window"], freeze = opt["freeze"]; bool frozen = false;   // window: also the frames just before
	auto *r = t->rootp;
	unsigned rnd = opt["pauses"]; long halted_fr = 0, pause_left = 500000, pause_n = 0;
	auto random = [&](long n) { rnd = rnd * 1103515245u + 12345u; return (long)((rnd >> 8) % n); };
	while (frozen || fr < frames) {
		bool ce = t->ce_pix;
		const unsigned e_rgb = t->rgb; const bool e_hb = t->hblank, e_vb = t->vblank;
		if (opt["pauses"] && !frozen && --pause_left <= 0) {
			t->pause = !t->pause; pause_n += t->pause;
			pause_left = random(t->pause ? 400000 : 1200000) + 1;
		}
		tick(); clk++;
		const bool early = opt["early"];
		const unsigned rgb = early ? e_rgb : t->rgb; const bool hb = early ? e_hb : t->hblank, vb = early ? e_vb : t->vblank;
		if (log && r->top__DOT__board__DOT__io_wr_new)
			fprintf(log, "%ld %d %02x %02x\n", fr, (int)r->top__DOT__board__DOT__v, r->top__DOT__board__DOT__a & 255, r->top__DOT__board__DOT__cpu_do);
		if ((au_t += 48000.0 / 9830400.0) >= 1) { au_t -= 1; short s = (short)t->audio; if (!frozen) fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (!r->top__DOT__board__DOT__wait_n) waits++;
		if (t->hsync && !phs) { hs_p = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_p = clk - last_vs; last_vs = clk; }
		if (!hb && !vb) { img.push_back(rgb >> 16); img.push_back(rgb >> 8); img.push_back(rgb); w++; }
		if (hb && !phb && !vb) { width = w; w = 0; lines++; }
		if (vb && !pvb) {
			auto wanted = [&](long n) { return n >= first && (n - first + window) % every <= window; };
			if ((frozen || (!freeze && wanted(fr))) && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (frozen) _exit(0);
			if (r->top__DOT__board__DOT__halted) { img.clear(); lines = 0; w = 0; pvb = vb; phs = t->hsync; pvs = t->vsync; phb = hb; halted_fr++; continue; }
			img.clear(); lines = 0; w = 0; fr++;
			auto q = script.equal_range(fr);
			for (auto i = q.first; i != q.second; ++i) {
				long v = i->second.second;
				if (i->second.first == "poke") r->top__DOT__board__DOT__ram__DOT__mem[v >> 8 & 1023] = v & 255;
				else opt[i->second.first] = v;
			}
			{ int p = t->pause; apply(); if (opt["pauses"]) t->pause = p; }
			if (freeze && wanted(fr)) {
				while (waitpid(-1, nullptr, WNOHANG) > 0);
				fflush(nullptr);
				if (!fork()) { frozen = true; log = nullptr; t->pause = 1; r->top__DOT__board__DOT__halted = 1; }
			}
		}
		phs = t->hsync; pvs = t->vsync; pvb = vb; phb = hb;
	}
	while (wait(nullptr) > 0);
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld, waiting %.1f%%\n", 9830.4 / hs_p, 9830400.0 / vs_p, width, 200.0 * waits / clk);
	if (pause_n) printf("%ld pauses, %ld pictures long\n", pause_n, halted_fr);
	return 0;
}
