// Runs the board with a ROM image and writes pictures (PPM), sound (s16le at
// 48 kHz) and a log of the writes: "cpu clock, address, value". It has ports 1-7,
// the sound chip and the bytes of the screen memory that change.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: in0 in1 dsw0 dsw1 x y flip mame first every window freeze delay hadj vadj pause wide early raw script=<file> log=<file> pics=<file>
//
// raw=1 writes prefix.raw and prefix.idx as mame_capture.lua does, in place of PPM files.
// beam=1 adds the line of the picture (0 is the first one shown) to the log.
// script is a text file with lines "frame name value" that change an input.
// freeze=1 draws a chosen picture with the processor stopped, from what is in
// memory at the start of the blank lines. MAME draws its pictures that way.
// pics is a list of picture numbers to write, in place of first, every and window.
// mame=1 uses MAME's picture rate and starts the program where MAME does. early=n starts it n clocks
// before that: the interrupts then come n / 6 processor clocks later in the program. With 6, which mame=1
// takes, they come at the same clock as in MAME. With mame=1 a change of the script takes effect when the
// program sets bit 1 of port 4, see mame_capture.lua.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <unistd.h>
#include <sys/wait.h>

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"in0",0},{"in1",0},{"dsw0",0},{"dsw1",1},{"x",0},{"y",0},{"flip",0},{"mame",0},
		{"first",0},{"every",1},{"window",0},{"delay",0},{"freeze",0},{"hadj",0},{"vadj",0},{"pause",0},{"reset",0},{"raw",0},{"beam",0},{"wide",0},{"early",-1}};
	std::multimap<long, std::pair<std::string,long>> script;
	FILE *log = nullptr;
	std::set<long> pics_wanted;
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
		else if (k == "pics") { std::ifstream f(v); long n; while (f >> n) pics_wanted.insert(n); pics_wanted.insert(-1); }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x6000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	if (fread(rom.data(), 1, rom.size(), f) != 0x6000) fprintf(stderr, "short ROM image\n");
	fclose(f);
	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto apply = [&]() {
		t->in0 = opt["in0"]; t->in1 = opt["in1"]; t->dsw0 = opt["dsw0"]; t->dsw1 = opt["dsw1"]; t->ball_x = opt["x"]; t->ball_y = opt["y"];
		t->osd_flip = opt["flip"]; t->wide = opt["wide"]; t->mame_rate = opt["mame"]; t->pause = opt["pause"]; t->reset = opt["reset"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	if (opt["mame"]) { while (t->vblank) tick(); while (!t->vblank) tick(); }
	if (opt["early"] < 0) opt["early"] = opt["mame"] ? 6 : 0;
	if (opt["early"]) for (long i = opt["early"]; i < 199680; i++) tick();
	for (long i = 0; i < opt["delay"]; i++) tick();
	apply();

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0;
	if (opt["early"]) fr = -1;
	bool pvb = t->vblank, phs = false, pvs = false, phb = true;
	long clk = 0, last_hs = 0, last_vs = 0, hs_p = 0, vs_p = 0, h_at = 0, v_at = 0, w = 0, width = 0, lines = 0;
	double au_t = 0;
	std::vector<unsigned char> vram(0x4000, 0), shown;
	FILE *raw = nullptr, *idx = nullptr; long pics = 0;
	if (opt["raw"]) { raw = fopen((prefix + ".raw").c_str(), "wb"); idx = fopen((prefix + ".idx").c_str(), "w"); }
	long first = opt["first"], every = opt["every"], window = opt["window"], freeze = opt["freeze"]; bool frozen = false, pending = false;
	auto *r = t->rootp;
	auto wanted = [&](long n) { if (!pics_wanted.empty()) return pics_wanted.count(n) != 0; return n >= first && (n - first + window) % every <= window; };
	while (frozen || fr < frames) {
		tick(); clk++;
		if (pending && r->top__DOT__board__DOT__io_wr && (r->top__DOT__board__DOT__a & 255) == 4 && (r->top__DOT__board__DOT__cpu_do & 2)) { pending = false; apply(); }
		if (log && (r->top__DOT__board__DOT__io_wr || r->top__DOT__board__DOT__mem_wr)) {
			int ad = r->top__DOT__board__DOT__a, d = r->top__DOT__board__DOT__cpu_do; bool put;
			if (r->top__DOT__board__DOT__io_wr) { ad &= 255; put = ad != 0; }
			else if (ad >= 0x8000 && ad < 0xC000) { put = vram[ad - 0x8000] != d; vram[ad - 0x8000] = d; }
			else put = r->top__DOT__board__DOT__ay_sel;
			if (put) {
				fprintf(log, "%ld %04x %02x", clk / 6, ad, d);
				if (opt["beam"]) fprintf(log, " %ld", t->vblank ? -1 : lines);
				fputc('\n', log);
			}
		}
		if ((au_t += 48000.0 / 11980800.0) >= 1) { au_t -= 1; short s = (short)(t->audio * 32); if (!frozen) fwrite(&s, 2, 1, au); }
		if (!t->ce_pix) continue;
		if (t->hsync && !phs) { hs_p = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_p = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++; }
		if (!t->hblank && phb && !t->vblank) { h_at = clk - last_hs; if (!lines) v_at = clk - last_vs; }
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (fr < 0) ;
			else if (raw) {
				if (img != shown) { fwrite(img.data(), 1, img.size(), raw); shown = img; pics++; }
				fprintf(idx, "%ld\n", pics - 1);
			}
			else if ((frozen || (!freeze && wanted(fr))) && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (frozen) _exit(0);
			img.clear(); lines = 0; w = 0; fr++;
			auto q = script.equal_range(fr);
			for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
			if (opt["mame"]) pending = true; else apply();
			if (freeze && wanted(fr)) {
				while (waitpid(-1, nullptr, WNOHANG) > 0);
				fflush(nullptr);
				if (!fork()) { frozen = true; log = nullptr; t->pause = 1; }
			}
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	while (wait(nullptr) > 0);
	fclose(au); if (log) fclose(log);
	if (raw) { fclose(raw); fclose(idx); }
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld, first dot %.0f dots after hsync, first line %.0f lines after vsync\n",
		11980.8 / hs_p, 11980800.0 / vs_p, width, h_at / 2.4, floor((double)v_at / hs_p));
	return 0;
}
