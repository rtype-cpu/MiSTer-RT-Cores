// Runs the whole core with a ROM image. Writes pictures, sound (s16le, 48 kHz) and a log of writes.
//   tb rom.bin pictures out_prefix [key=value ...]
//   keys: p1 p2 coins dsw1 dsw2 (input ports, 0 = pressed) hadj vadj pause reset
//         first, every   which pictures to save as raw RGB (.rgb, 256 x 240)
//         load=1         load the ROMs through the loader and the SDRAM
//         wait=<clocks>  the reset ends that long after the start of the blanking
//         dirty=1        the board's memories hold random bytes at the start
//         ram=1          save the memory C000-FFFF with each saved picture
//         script=<file>  lines "picture name value" that change an input
//         log=<file>     sound codes and YM2203 writes
#include "Vsim_top.h"
#include "Vsim_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->sim_top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"p1", 0xff}, {"p2", 0xff}, {"coins", 7}, {"dsw1", 0xbf}, {"dsw2", 0xff}, {"hadj", 0}, {"vadj", 0}, {"pause", 0}, {"reset", 0}, {"first", 1}, {"every", 60}, {"ram", 0}, {"load", 0}, {"dirty", 0}, {"wait", 0}};
	std::multimap<long, std::pair<std::string, long>> script; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xA6000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom?\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vsim_top; auto *r = t->rootp;
	auto apply = [&]() { t->p1 = o["p1"]; t->p2 = o["p2"]; t->coins = o["coins"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() {
		int s = t->steps;
		t->clk = t->z80_clk = t->mcu_clk = t->snd_clk = t->z80_bus = t->mcu_bus = t->snd_bus = 0; t->eval();
		t->clk = 1; t->z80_clk = s & 1; t->mcu_clk = s >> 1 & 1; t->snd_clk = s >> 2 & 1; t->z80_bus = s >> 3 & 1; t->mcu_bus = s >> 4 & 1; t->snd_bus = s >> 5 & 1; t->eval();
	};
	apply(); t->reset = 1;
	for (int i = 0; i < 17000; i++) tick();
	if (o["load"]) // through the loader, as the .mra does it. Otherwise straight into the memories, faster
	for (size_t i = 0; i < rom.size(); i++) { t->dl_wr = 1; t->dl_a = i; t->dl_d = rom[i]; tick(); t->dl_wr = 0; t->eval(); while (t->dl_wait) tick(); }
	else {
		for (int i = 0; i < 0x8000; i++) { B(rom_fix__DOT__mem)[i] = rom[i]; B(sound_board__DOT__rom__DOT__mem)[i] = rom[0x8000 + i]; }
		for (int i = 0; i < 0x10000; i++) B(rom_bank__DOT__mem)[i] = rom[0x10000 + i];
		for (int i = 0; i < 0x4000; i++) B(video__DOT__text_rom__DOT__mem)[i] = rom[0x20000 + i];
		for (int i = 0; i < 0x1000; i++) B(mcu_memory__DOT__rom)[i] = rom[0x24000 + i];
		for (int i = 0; i < 0x200; i++) { B(video__DOT__prom_b__DOT__mem)[i] = rom[0x25000 + i]; B(video__DOT__prom_rg__DOT__mem)[i] = rom[0x25200 + i]; }
		for (int i = 0; i < 0x80000; i++) {
			int w = (i >> 18) << 17 | (i & 0xffff) << 1 | (i >> 17 & 1); unsigned short &m = r->sim_top__DOT__model__DOT__mem[w];
			m = (i >> 16 & 1) ? (m & 0xff) | rom[0x26000 + i] << 8 : (m & 0xff00) | rom[0x26000 + i];
		}
	}
	for (int i = 0; i < 3000; i++) tick();
	if (o["dirty"]) {
		srand(o["dirty"]);
		for (int i = 0; i < 0x2000; i++) B(ram__DOT__mem)[i] = rand() >> 8;
		for (int i = 0; i < 0x200; i++) { B(obj_l__DOT__mem)[i] = rand() >> 8; B(obj_h__DOT__mem)[i] = rand() >> 8; }
		for (int i = 0; i < 0x800; i++) B(txt__DOT__mem)[i] = rand() >> 8;
		for (int i = 0; i < 0x1000; i++) B(bg__DOT__mem)[i] = rand() >> 8;
	}
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; apply(); };
	// the machine starts with the first line of the blanking
	while (!t->vblank) tick(); while (t->vblank) tick(); while (!t->vblank) tick();
	for (long i = 0; i < o["wait"]; i++) tick();
	run_script(0);
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0, clk = 0, last_h = 0, last_v = 0, ph = 0, pv = 0, late = 0; bool hs = 0, vs = 0, vb = 1, pwr = 0, pswr = 0; int reg = 0;
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick();
		if (++clk % 1000 == 0) { short s = t->audio; fwrite(&s, 2, 1, au); }
		if (log) {
			if (B(wr) && !pwr && B(a) == 0xe00c) fprintf(log, "%.6f snd %02X\n", clk / 48e6, B(cpu_do));
			bool sw = B(sound_board__DOT__wr) && (B(sound_board__DOT__a) >> 1) == 0x400;
			if (sw && !pswr) { int d = B(sound_board__DOT__cpu_do); if (B(sound_board__DOT__a) & 1) fprintf(log, "%.6f ym%02X %02X\n", clk / 48e6, reg, d); else reg = d; }
			pswr = sw; pwr = B(wr);
		}
		if (!ce) continue;
		if (t->hsync && !hs) { ph = clk - last_h; last_h = clk; }
		if (t->vsync && !vs) { pv = clk - last_v; last_v = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
		if (t->hblank == 0 && t->rgb == 0) {}
		if (t->vblank && !vb) {
			fr++;
			if (fr >= o["first"] && (fr - o["first"]) % o["every"] == 0) {
				char name[600]; snprintf(name, 600, "%s_%05ld.rgb", prefix.c_str(), fr); FILE *p = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), p); fclose(p);
				if (img.size() != 256 * 240 * 3) printf("picture %ld: %zu bytes\n", fr, img.size());
				if (o["ram"]) {
					snprintf(name, 600, "%s_%05ld.ram", prefix.c_str(), fr); p = fopen(name, "wb");
					for (int i = 0; i < 0x2000; i++) fputc(B(ram__DOT__mem)[i], p);
					for (int i = 0; i < 0x400; i++) fputc(0, p);
					for (int i = 0; i < 0x200; i++) { fputc(B(obj_l__DOT__mem)[i], p); fputc(B(obj_h__DOT__mem)[i], p); }
					for (int i = 0; i < 0x800; i++) fputc(B(txt__DOT__mem)[i], p);
					for (int i = 0; i < 0x1000; i++) fputc(B(bg__DOT__mem)[i], p);
					fclose(p);
				}
			}
			img.clear(); run_script(fr);
		}
		hs = t->hsync; vs = t->vsync; vb = t->vblank;
	}
	printf("line %.4f kHz, picture %.3f Hz\n", 48000.0 / ph, 48e6 / pv);
	if (log) fclose(log); fclose(au); return 0;
}
