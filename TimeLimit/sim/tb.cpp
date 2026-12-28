// Runs the board with a ROM image. Writes pictures, sound (s16le, 48 kHz) and
// logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw sys joy (input ports) flip pause hadj vadj
//         rate=1        exactly 60 pictures per second, as in MAME
//         first, every  which pictures to save as raw RGB (.rgb, 256 x 224)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input
//         log=<file>    sound chip, latch and sound code writes
//         state=<file>  shows a saved memory with the processors stopped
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
#define B(x) r->top__DOT__board__DOT__##x

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"rate",0},{"ram",0},{"dsw",1},{"sys",3},{"joy",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state; FILE *log = nullptr;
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
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x1a060, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->in_system = opt["sys"]; t->in_joy = opt["joy"]; t->mame_rate = opt["rate"];
		t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() {
		bool c = t->div_o == 7 || !B(rst_n), b = t->div_o == 4;
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->bus_clk = b; t->eval();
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
	std::vector<unsigned char> st;
	// the machine starts at the first line of the blanking, as in MAME
	while (!t->vblank) tick();
	while (t->vblank) tick();
	while (!t->vblank) tick();
	if (state.size()) {                 // 2000 bytes from 8000, scroll x low, high, scroll y, latch
		f = fopen(state.c_str(), "rb"); st.resize(0x2004); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x400; i++) MEM(fg_ram)[i] = st[0x800 + i];
		for (int i = 0; i < 0x800; i++) MEM(bg_ram)[i] = st[0x1000 + i];
		for (int i = 0; i < 0x100; i++) MEM(obj_ram)[i] = st[0x1800 + i];
	}
	else t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true, prst = false, pw = false, pay = false;
	const double hz = 49.152e6; int reg[2] = {0, 0};
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"];
	while (fr < frames) {
		if (st.size()) { B(scroll_x) = st[0x2000] | (st[0x2001] & 1) << 8; B(scroll_y) = st[0x2002]; }
		bool ce = t->ce_pix;
		tick(); clk++;
		if (clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (B(ay_wr) && !pay && log) {
			int a = B(sa) & 0xff, d = B(sdo), c = (a >> 1) & 1;
			if (a & 1) fprintf(log, "%.6f ay%d_%X %02X\n", clk / hz, c, reg[c], d); else reg[c] = d & 15;
		}
		pay = B(ay_wr);
		if (B(mwr) && !pw && log) {
			int a = B(ma), d = B(mdo);
			if (a >= 0xb000 && a < 0xb008 && (a & 7)) fprintf(log, "%.6f latch%d %02X\n", clk / hz, a & 7, d);
			if (a == 0xb800) fprintf(log, "%.6f snd %02X\n", clk / hz, d);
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
		if (t->vblank && !pvb) {
			fr++;
			if (fr >= first && (fr - first) % every == 0) {
				if (img.size() != 256 * 224 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.rgb", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), o); fclose(o);
				if (opt["ram"]) {
					snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); o = fopen(name, "wb");
					for (int i = 0; i < 0x800; i++) fputc(MEM(main_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(i < 0x400 ? MEM(fg_ram)[i] : 0, o);
					for (int i = 0; i < 0x800; i++) fputc(MEM(bg_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(i < 0x100 ? MEM(obj_ram)[i] : 0, o);
					fputc(B(scroll_x) & 255, o); fputc(B(scroll_x) >> 8, o); fputc(B(scroll_y), o); fputc(B(latch), o); fclose(o);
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
