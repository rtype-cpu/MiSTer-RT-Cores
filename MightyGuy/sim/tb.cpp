// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 p1 p2 sys, joy joy1 usejoy (MiSTer controls), hadj vadj pause reset, shift (frames the script comes earlier), script=<file>
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
// HT, VT: size of the whole picture, given by build.sh
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw1",0xE7},{"dsw2",0xFF},{"p1",0xFF},{"p2",0xFF},{"sys",0xFF},{"lead",16}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x36500, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the
	// reset, so it is let go "lead" clocks before, but does not see that first interrupt.
	do { tick(); } while (!B(vbl_tick));
	for (long i = 0; i < (long)HT * VT * 8 - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i <= o["lead"]; i++) tick();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0, pw = 0, pio = 0;
	unsigned seed = o["rndpause"]; long next = 5000000, real = 0, halted = 0, presses = 0;
	while (fr < frames) {
		bool ce = t->ce_pix;
		if (o["rndpause"] && --next <= 0) { t->pause = !t->pause; presses++; next = 1 + (seed = seed * 1103515245 + 12345, (seed >> 8) % (t->pause ? 4000000 : 24000000)); }
		bool stop = B(halt); tick(); real++; if (stop) { halted++; if (ce) { phs = t->hsync; pvs = t->vsync; } continue; } clk++;
		long T = clk;
		if (B(io_wr) && !pw) fprintf(lg, "%ld main %02x %02x\n", T, B(a) & 255, B(dout));
		if (B(sound__DOT__io_wr) && !pio) fprintf(lg, "%ld snd %02x %02x\n", T, B(sound__DOT__a) & 255, B(sound__DOT__dout));
		pw = B(io_wr); pio = B(sound__DOT__io_wr);
		if (clk % 1000 == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
		}
		if (B(vbl_tick)) {
			if (fr && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(256 * 224 * 4);
			if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			fwrite(&B(ram__DOT__mem)[0], 1, 4096, rm); fwrite(&B(video__DOT__bg_ram0__DOT__mem)[0], 1, 2048, rm); fwrite(&B(video__DOT__bg_ram1__DOT__mem)[0], 1, 2048, rm);
			fwrite(&B(video__DOT__fg_ram__DOT__mem)[0], 1, 1024, rm); fwrite(&B(video__DOT__obj_ram__DOT__mem)[0], 1, 256, rm);
			fr++;
			auto e = script.equal_range(fr + o["shift"]); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			{ int p = t->pause; apply(); if (o["rndpause"]) t->pause = p; }
		}
	}
	if (halted) printf("paused %ld times, %.2f s of %.2f s\n", presses / 2, halted / 48e6, real / 48e6);
	printf("line %.4f kHz, picture %.4f Hz, %ld lines\n", 48000.0 / hp, 48000000.0 / vp, vp / hp);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
