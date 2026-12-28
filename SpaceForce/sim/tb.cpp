// Runs the board with a ROM image. Writes pictures, sound (s16le, 48 kHz) and
// logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw p1 p2 (input ports) meteors flip pause hadj vadj
//         first, every  which pictures to save: one byte per dot, 256 x 224 (.pix)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input
//         log=<file>    writes to the sound chips, sound code, latch, lamps
//         state=<file>  shows saved memories (4096 bytes and latch each) with the
//                       processor stopped, one per picture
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
#define MEM(m) B(m##__DOT__mem)

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"ram",0},{"dsw",0xAA},{"p1",0xff},{"p2",0xff},{"meteors",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			if (!f) { perror(v.c_str()); return 2; }
			while (std::getline(f, line)) {
				std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x8000, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->in_p1 = opt["p1"]; t->in_p2 = opt["p2"]; t->meteors = opt["meteors"];
		t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	auto script_run = [&](long fr) {
		auto q = script.equal_range(fr);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		if (q.first != q.second) apply();
	};
	script_run(0);
	std::vector<unsigned char> st;
	// the machine starts at the first line of the blanking, as in MAME
	while (!t->vblank) tick();
	while (t->vblank) tick();
	FILE *sf = nullptr;
	if (state.size()) { sf = fopen(state.c_str(), "rb"); if (!sf) { perror("state"); return 2; } st.resize(0x1001); }
	auto next_state = [&]() {
		if (fread(st.data(), 1, st.size(), sf) != st.size()) return false;
		for (int i = 0; i < 0x400; i++) { MEM(code_ram)[i] = st[0x400 + i]; MEM(attr_ram)[i] = st[0x800 + i]; MEM(move_ram)[i] = st[0xC00 + i]; }
		return true;
	};
	while (!t->vblank) tick();
	if (sf) { if (!next_state()) return 2; } else t->reset = 0;

	FILE *au = sf ? nullptr : fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	const double hz = 24.576e6; int pp2 = 0xff; bool pint = true;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0;
	long first = opt["first"], every = opt["every"];
	while (fr < frames) {
		if (sf) B(latch) = st[0x1000];
		bool ce = t->ce_pix, mwr = B(mwr); int ma = B(ma), mdo = B(mdo);
		tick(); clk++;
		if (au && clk % 512 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		int p2 = B(p2);
		if (log && p2 != pp2) for (int c = 0; c < 3; c++)
			if ((pp2 >> (6 - c) & 1) && !(p2 >> (6 - c) & 1)) fprintf(log, "%.6f sn%d %02X\n", clk / hz, c, (int)B(p1));
		pp2 = p2;
		if (mwr && log && (ma & 0xfff0) == 0x7000) {
			if (ma & 8) fprintf(log, "%.6f latch%d %02X\n", clk / hz, ma & 7, mdo);
			else if ((ma & 15) < 3) fprintf(log, "%.6f %s %02X\n", clk / hz, (const char *[]){"code", "int", "lamps"}[ma & 3], mdo);
		}
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb); w++; }
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; }
		if (t->vblank && !pvb) {
			fr++;
			if (fr >= first && (fr - first) % every == 0) {
				if (img.size() != 256 * 224) printf("picture %ld has %zu dots\n", fr, img.size());
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.pix", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), o); fclose(o);
				if (opt["ram"]) {
					snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); o = fopen(name, "wb");
					for (int i = 0; i < 0x400; i++) fputc(MEM(main_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(code_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(attr_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(move_ram)[i], o);
					fputc(B(latch), o); fclose(o);
				}
			}
			img.clear(); w = 0;
			script_run(fr);
			if (sf && !next_state()) break;
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	if (au) fclose(au);
	if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
