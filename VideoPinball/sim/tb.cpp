// Runs the board with a ROM image.
// rom.bin comes from make_rom.py: the board byte, then the ROM stream.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw joy stick flip pause test hadj vadj script=<file> log=<file> nowait game
//   art=1: also outline (bit 1), lamp (2), lamp lit (3)
// Writes <prefix>.vid (one byte per pixel, all frames), <prefix>.s16 (48 kHz),
// <prefix>.led (32 bits per frame) and the log of port writes.
// script: lines "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> opt = {{"dsw",0x89}};
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w"); else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x4421); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2;
	long frames = atol(argv[2]); std::string p = argv[3]; auto *t = new Vtop;
	auto apply = [&]() { t->dsw = opt["dsw"]; t->joy = opt["joy"]; t->stick_y = opt["stick"]; t->flip = opt["flip"]; t->pause = opt["pause"]; t->test = opt["test"]; t->game = opt["game"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	if (!opt.count("game")) opt["game"] = rom[0] & 1;
	t->bytes = rom[0] >> 1; apply(); t->reset = 1; auto *r = t->rootp;
	for (size_t i = 0; i + 1 < rom.size(); i++) { t->io_wr = 1; t->io_addr = i; t->io_data = rom[i + 1]; tick(); }
	t->io_wr = 0; while (r->top__DOT__board__DOT__line != 0) tick();
	t->reset = 0;
	// nowait=1: start at once, as MAME does. The board waits for the watchdog counter.
	if (opt["nowait"]) { tick(); r->top__DOT__board__DOT__wdog = 0; }
	FILE *vid = fopen((p + ".vid").c_str(), "wb"), *au = fopen((p + ".s16").c_str(), "wb"), *led = fopen((p + ".led").c_str(), "wb");
	long done = -1, fr = 0, clk = 0, lh = 0, lv = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0; bool ph = 0, pv = 0, pvb = 0, phb = 1; long at = 0;
	std::vector<unsigned char> img;
	while (fr < frames) {
		if (log) { t->clk = 0; t->eval(); if (r->top__DOT__board__DOT__io_wr) fprintf(log, "%ld %d %x %02x\n", fr, r->top__DOT__board__DOT__line, r->top__DOT__board__DOT__a & 7, r->top__DOT__board__DOT__cpu_do); }
		bool ce = t->ce_pix; tick(); clk++;
		if ((at += 48000) >= 48384000) { at -= 48384000; short s = t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (t->hsync && !ph) { hp = clk - lh; lh = clk; } if (t->vsync && !pv) { vp = clk - lv; lv = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(opt["art"] ? t->video | t->outline << 1 | t->lamp << 2 | t->lamp_lit << 3 : t->video); w++; }
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			img.resize(304 * 240); fwrite(img.data(), 1, img.size(), vid); unsigned l = t->leds; fwrite(&l, 4, 1, led);
			img.clear(); w = 0; fr++; if (fr == frames) printf("lines %ld ", lines); lines = 0;
		}
		// Switches change before line 256, as in MAME.
		if (r->top__DOT__board__DOT__line == 255 && done != fr) {
			done = fr; auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second; apply();
		}
		ph = t->hsync; pv = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	printf("width %ld hsync %.4f kHz vsync %.4f Hz\n", width, 48384.0 / hp, 48384000.0 / vp);
	fclose(vid); fclose(au); fclose(led); if (log) fclose(log); return 0;
}
