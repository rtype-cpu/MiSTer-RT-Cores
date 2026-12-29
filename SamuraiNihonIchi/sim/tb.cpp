// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 48 kHz), memory dumps and a log of the sound writes.
//
//   tb rom.bin game frames out_prefix [key=value ...]
//   game: bits 1:0 kind of board, 3:2 protection, as in the .mra (index 1)
//   keys: dsw1 dsw2 sys p1 p2 (input ports) flip pause hadj vadj
//         first every (pictures) near (pictures and memory around every n-th frame)
//         script=<file> log=<file> state=<file>
//         rate60=1 leaves out 1376 dots below the picture. That makes exactly 60 pictures
//         per second, as in MAME, and the programs get the same time for each.
//
// script is a text file with lines "frame name value" that change an input. The name
// memXXX writes to the work memory instead, XXX counted from C000.
// state shows one picture from a memory dump, with the processors stopped.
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

int main(int argc, char **argv)
{
	if (argc < 5) { fprintf(stderr, "usage: tb rom game frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"near",0},{"rate60",0},{"start",3},{"dsw1",0},{"dsw2",0xfc},{"sys",0},{"p1",0},{"p2",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state; FILE *log = nullptr;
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
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x46000, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n < rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[3]);
	std::string prefix = argv[4];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->in_system = opt["sys"]; t->in_p1 = opt["p1"]; t->in_p2 = opt["p2"];
		t->flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	for (auto q = script.equal_range(0); q.first != q.second; ++q.first) opt[q.first->second.first] = q.first->second.second;
#define B(x) r->top__DOT__board__DOT__##x
	auto tick = [&]() {
		int c = t->count_o; bool rst = !B(rst_n);
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = rst || (c & 7) == 7; t->bus_clk = rst || (c & 7) == 4 || (c & 7) == 5; t->eval();
	};

	int game = strtol(argv[2], 0, 0); bool gong = (game & 3) == 2;
	apply(); t->game = game; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();

	// Memory dump, as cap.lua writes it: C000-CFFF, E000-F3FF, scroll x, scroll y, back colour, switches, colour (VS Gong Fight)
	const size_t DUMP = 0x1000 + 0x1400 + 5;
	auto cell = [&](size_t i) -> unsigned char * {
		if (i < 0x1000) return &B(work_ram__DOT__mem)[i];
		i -= 0x1000;
		if (i < 0x400) return &B(chr_ram__DOT__mem)[i];
		if (i < 0x800) return gong ? &B(obj_ram__DOT__mem)[i & 0x3ff] : &B(col_ram__DOT__mem)[i & 0x3ff];
		static unsigned char none; none = 0;
		if (gong) return &none;
		if (i < 0x1000) return &B(bg_ram__DOT__mem)[i & 0x7ff];
		return &B(obj_ram__DOT__mem)[i & 0x3ff];
	};
	std::vector<unsigned char> st;
	auto regs = [&]() { unsigned char *q = st.data() + 0x2400; B(scroll_x) = q[0]; B(scroll_y) = q[1]; B(back_colour) = q[2]; B(latch) = q[3]; B(chr_colour) = q[4] & 31; };
	if (state.size()) {
		f = fopen(state.c_str(), "rb"); st.resize(DUMP); if (!f || fread(st.data(), 1, DUMP, f) != DUMP) { perror("state"); return 2; }
		for (size_t i = 0; i < 0x2400; i++) *cell(i) = st[i];
	}
	else {
		t->reset = 0;
		// in MAME the first picture ends 1/60 s after power-on
		if (opt["rate60"]) { B(timing__DOT__v) = 223; B(timing__DOT__h) = 256 + opt["start"]; }          // start: dots from there; at 3 the stack is equal to MAME's in every idle frame
	}

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	const double hz = 48e6; int reg = 0, d1 = 0, d2 = 0, dn = 0; bool pay = false;
	long sum = 0, clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	bool rate60 = opt["rate60"];
	long first = opt["first"], every = opt["every"];
	while (fr < frames) {
		if (st.size()) regs();
		bool ce = t->ce_pix;
		if (log) {
			if (B(cmd_a)) fprintf(log, "%.6f cmda %02X\n", clk / hz, (int)B(mdo));
			if (B(cmd_b)) fprintf(log, "%.6f cmdb %02X\n", clk / hz, (int)B(mdo));
			if (B(cmd_c)) fprintf(log, "%.6f cmdc %02X\n", clk / hz, (int)B(mdo));
			if (B(cmd_gong)) fprintf(log, "%.6f cmdg %02X\n", clk / hz, (int)B(mdo));
			if (d1 != B(dac1)) { d1 = B(dac1); fprintf(log, "%.6f dac1 %02X\n", clk / hz, d1); }
			if (d2 != B(dac2)) { d2 = B(dac2); fprintf(log, "%.6f dac2 %02X\n", clk / hz, d2); }
		}
		tick(); clk++;
		if (rate60 && B(timing__DOT__v) == 259 && B(timing__DOT__h) == 160) { B(timing__DOT__v) = 263; B(timing__DOT__h) = 0; }
		sum += (short)t->audio;
		if (clk % 1000 == 0) { short s = (short)(sum / 1000); sum = 0; fwrite(&s, 2, 1, au); }     // the mean, so that fast noise doesn't fold down
		bool ay = B(ay_on);
		if (ay && !pay) {
			if (B(ay_reg)) reg = B(ay_d) & 15; else if (log) fprintf(log, "%.6f ay%X %02X\n", clk / hz, reg, (int)B(ay_d));
		}
		pay = ay;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (lines && w) { width = w; lines++; }
			bool near = opt["near"] && fr > 10 && (fr + 6) % opt["near"] < 13;
			if (((fr >= first && (fr - first) % every == 0) || near) && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (near) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb");
				for (size_t i = 0; i < 0x2400; i++) fputc(*cell(i), o);
				fputc(B(scroll_x), o); fputc(B(scroll_y), o); fputc(B(back_colour), o); fputc(B(latch), o); fputc(B(chr_colour), o); fclose(o);
			}
			img.clear(); lines = 0; w = 0; fr++;
			auto q = script.equal_range(rate60 ? fr - 1 : fr);         // MAME hands an input over one frame later
			for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
			q = script.equal_range(fr);                                // memory writes are not late
			for (auto i = q.first; i != q.second; ++i) if (!i->second.first.compare(0, 3, "mem")) *cell(strtol(i->second.first.c_str() + 3, 0, 16)) = i->second.second;
			apply();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
