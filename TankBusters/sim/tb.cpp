// Runs the board with a ROM image. Writes pictures, sound (s16le, 55.93 kHz)
// and logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw sys joy joy2 (input ports) flip pause hadj vadj
//         rate=1        exactly 60 pictures per second, as in MAME
//         rules=1       random numbers, sound tempo and interrupts as in MAME
//         first, every  which pictures to save as raw RGB (.rgb, 320 x 240)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input
//         log=<file>    sound chip, latch and sound code writes
//         pauses=<n> n random pauses from frame from=, seed=
//         states=<file> list of saved memories (.ram): shows each of them with
//                       the processors stopped and writes <name>.rgb beside the prefix
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"pauses",0},{"seed",1},{"from",300},{"rate",0},{"rules",0},{"ram",0},{"dsw",0x6b},{"sys",0xff},{"joy",0xff},{"joy2",0xff}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::vector<std::string> states; FILE *log = nullptr;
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
		else if (k == "states") { std::ifstream f(v); std::string line; while (std::getline(f, line)) states.push_back(line); }
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x2c080, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->in_system = opt["sys"]; t->in_joy1 = opt["joy"]; t->in_joy2 = opt["joy2"]; t->mame_rate = opt["rate"]; t->mame_rules = opt["rules"];
		t->osd_flip = opt["flip"]; if (!opt["pauses"]) t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() {
		int d = t->div_o & 3;
		bool c = d == 3, b = d == 1;
		t->clk = 0; t->cpu_clk = 0; t->scpu_clk = 0; t->bus_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->scpu_clk = c && (t->snd_o || !B(rst_n)); t->bus_clk = b; t->eval();
	};
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
#define MEM(m) B(m##__DOT__mem)
	auto script_run = [&](long fr) {
		auto q = script.equal_range(fr);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		apply();
	};
	script_run(0);
	// the machine starts at the first line of the blanking, as in MAME
	while (!t->vblank) tick();
	while (t->vblank) tick();
	while (!t->vblank) tick();
	if (states.size()) {     // C000-D8FF, F000-F7FF, scroll y, x low, x high, E000-E007
		for (auto &name : states) {
			std::vector<unsigned char> st(0x210b);
			f = fopen(name.c_str(), "rb"); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror(name.c_str()); return 2; } fclose(f);
			for (int i = 0; i < 0x800; i++) { MEM(bg_ram)[i] = st[i]; MEM(col_ram)[i] = st[0x800 + i]; MEM(txt_ram)[i] = st[0x1000 + i]; }
			for (int i = 0; i < 0x100; i++) MEM(obj_ram)[i] = st[0x1800 + i];
			std::vector<unsigned char> img; bool pv = true;
			while (true) {
				B(scroll_y) = st[0x2100]; B(scroll_x) = st[0x2101] | (st[0x2102] & 1) << 8; B(latch) = 0x40 | (st[0x2108] & 1) << 5;
				bool ce = t->ce_pix; tick(); if (!ce) continue;
				if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
				if (t->vblank && !pv) break;
				pv = t->vblank;
			}
			std::string b = name.substr(name.rfind('/') + 1); b = b.substr(0, b.rfind('.'));
			f = fopen((prefix + b + ".rgb").c_str(), "wb"); fwrite(img.data(), 1, img.size(), f); fclose(f);
		}
		return 0;
	}
	t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true, prst = false, pw = false, pay = false;
	const double hz = 57.272727e6; int reg[2] = {0, 0}, lat[8] = {0};
	long pauses = opt["pauses"], from = opt["from"], next_pause = 0, end_pause = 0, stopped = 0; std::mt19937 rnd(opt["seed"]);
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"];
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick(); clk++;
		if (pauses) {         // random pauses of up to 10 pictures; the clock of the log and the frames stand still in them
			if (B(paused)) stopped++;
			if (fr >= from && !t->pause && !end_pause && clk >= next_pause) { t->pause = 1; end_pause = clk + 1 + rnd() % 9557760; printf("pause at frame %ld line %d dot %d\n", fr, (int)B(v), (int)B(h)); }
			if (end_pause && clk >= end_pause) { t->pause = 0; end_pause = 0; pauses--; next_pause = clk + 1 + rnd() % 19115520; if (!pauses) pauses = -1, from = 1L << 40; }
		}
		if (clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (B(sio) && !pay && log) {
			int a = B(sa) & 0xff, d = B(sdo);
			if (a == 0xc0) reg[0] = d & 15; if (a == 0x30) reg[1] = d & 15;
			if (a == 0x40 || a == 0x10) fprintf(log, "%.6f ay%d_%X %02X\n", (clk - stopped) / hz, a == 0x10, reg[a == 0x10], d);
		}
		pay = B(sio);
		if (B(mwr) && !pw && log) {
			int a = B(ma), d = B(mdo), b = a & 7;
			if (a >= 0xe000 && a < 0xe008) { if (b >= 2 && b <= 6 && lat[b] != d) fprintf(log, "%.6f latch%d %02X\n", (clk - stopped) / hz, b, d); lat[b] = d; }
			if (a == 0xe803) fprintf(log, "%.6f snd %02X\n", (clk - stopped) / hz, d);
		}
		pw = B(mwr);
		bool rst = B(rst_n);
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb && B(paused)) { img.clear(); lines = 0; w = 0; }
		else if (t->vblank && !pvb) {
			fr++;
			if (fr >= first && (fr - first) % every == 0) {
				if (img.size() != 320 * 240 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.rgb", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), o); fclose(o);
				if (opt["ram"]) {
					snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); o = fopen(name, "wb");
					for (int i = 0; i < 0x800; i++) fputc(MEM(bg_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(MEM(col_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(MEM(txt_ram)[i], o);
					for (int i = 0; i < 0x100; i++) fputc(MEM(obj_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(MEM(main_ram)[i], o);
					fputc(B(scroll_y), o); fputc(B(scroll_x) & 255, o); fputc(B(scroll_x) >> 8, o);
					for (int i = 0; i < 8; i++) fputc(B(latch) >> i & 1, o);
					fclose(o);
				}
			}
			img.clear(); lines = 0; w = 0;
			script_run(fr);
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
