// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 48 kHz, two channels), memory dumps and a log of the sound writes.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 sys p1 p2 (input ports) flip pause hadj vadj
//         first every (pictures) near (pictures and memory around every n-th frame)
//         script=<file> log=<file> state=<file>
//         rate60=1 leaves out 1376 dots below the picture. That makes exactly 60 pictures
//         per second, as in MAME, and the programs get the same time for each.
//
// script is a text file with lines "frame name value" that change an input.
// state shows one picture from a memory dump, with the processors stopped.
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

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"near",0},{"rate60",0},{"tickofs",0},{"pauses",0},{"dsw1",0},{"dsw2",1},{"sys",0},{"p1",0},{"p2",0}};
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
	std::vector<unsigned char> rom(0x32000, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n < rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	const long START = 383;         // the first picture interrupt comes as the processors start, as in MAME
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
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->ay_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = rst || (c & 7) == 7; t->bus_clk = rst || (c & 7) == 4 || (c & 7) == 5; t->ay_clk = rst || c == 3; t->eval();
	};

	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();

	// Memory dump, as cap.lua writes it: C000-CFFF, E000-E3FF, E400-E47F, F000-F0FF, back colour, road colour, page, flip y, switches
	const size_t RAM = 0x1000 + 0x400 + 0x80 + 0x100, DUMP = RAM + 5;
	auto cell = [&](size_t i) -> unsigned char * {
		if (i < 0x1000) return &B(work_ram__DOT__mem)[i];
		i -= 0x1000;
		if (i < 0x400) return &B(chr_ram__DOT__mem)[i];
		i -= 0x400;
		if (i < 0x80) return &B(col_ram__DOT__mem)[i];
		return &B(obj_ram__DOT__mem)[i - 0x80];
	};
	std::vector<unsigned char> st;
	auto regs = [&]() { unsigned char *q = st.data() + RAM; B(back_colour) = q[0]; B(road_colour) = q[1] & 31; B(road_page) = q[2]; B(flip_y) = q[3] & 1; B(latch) = q[4]; };
	if (state.size()) {
		f = fopen(state.c_str(), "rb"); st.resize(DUMP); if (!f || fread(st.data(), 1, DUMP, f) != DUMP) { perror("state"); return 2; }
		for (size_t i = 0; i < RAM; i++) *cell(i) = st[i];
	}
	else {
		t->reset = 0;
		// in MAME the first picture ends 1/60 s after power-on
		if (opt["rate60"]) { while (!B(rst_n)) tick(); B(timing__DOT__v) = 223; B(timing__DOT__h) = START; }
	}

	long suml = 0, sumr = 0;
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	const double hz = 48e6; int reg[3] = {0}, fx[16] = {0}, pay = 0, lat = 0;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	bool rate60 = opt["rate60"]; t->tick_ext = rate60;
	long first = opt["first"], every = opt["every"];
	std::mt19937 rnd(opt["pauses"]); long next_pause = 48000000, paused = 0, stood = 0;
	while (fr < frames) {
		if (st.size()) regs();
		if (opt["pauses"] && clk == next_pause) {     // at any moment: up to 1.5 s of play, then a pause of up to 0.4 s
			opt["pause"] ^= 1; t->pause = opt["pause"]; if (opt["pause"]) paused++;
			next_pause = clk + 1 + rnd() % (opt["pause"] ? 20000000 : 72000000);
		}
		bool ce = t->ce_pix;
		if (log) {
			if ((B(latch) ^ lat) & 0x8d) fprintf(log, "%.6f latch %02X\n", clk / hz, B(latch) & 0x8d);
			lat = B(latch);
			if (B(cmd_wr)) fprintf(log, "%.6f cmd %02X\n", clk / hz, (int)B(mdo));
			if (B(fx_wr) && fx[B(ma) & 15] != B(mdo)) { fx[B(ma) & 15] = B(mdo); fprintf(log, "%.6f fx%X %02X\n", clk / hz, B(ma) & 15, (int)B(mdo)); }
		}
		t->tick_in = rate60 && clk % 200000 == (384 - START) * 8 + opt["tickofs"];
		tick(); clk++;
		if (rate60 && B(timing__DOT__v) == 259 && B(timing__DOT__h) == 160) { B(timing__DOT__v) = 263; B(timing__DOT__h) = 0; }
		suml += (short)t->audio_l; sumr += (short)t->audio_r;     // the mean, so that nothing far above hearing folds back
		if (clk % 1000 == 0) { short s[2] = {(short)(suml / 1000), (short)(sumr / 1000)}; suml = sumr = 0; fwrite(s, 2, 2, au); }
		int ay = B(ay_on);
		for (int c = 0; c < 3; c++) if ((ay & ~pay) >> c & 1) {
			if (B(ay_reg)) reg[c] = B(ay_d) & 15; else if (log) fprintf(log, "%.6f ay%d%X %02X\n", clk / hz, c, reg[c], (int)B(ay_d));
		}
		pay = ay;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb && !B(run)) { img.clear(); lines = 0; w = 0; stood++; }     // paused: not a picture of the game
		else if (t->vblank && !pvb) {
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
				for (size_t i = 0; i < RAM; i++) fputc(*cell(i), o);
				fputc(B(back_colour), o); fputc(B(road_colour), o); fputc(B(road_page), o); fputc(B(flip_y), o); fputc(B(latch), o); fclose(o);
			}
			img.clear(); lines = 0; w = 0; fr++;
			auto q = script.equal_range(fr - 1);         // cap.lua sets an input after the interrupt of that frame
			for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
			apply();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	if (paused) printf("%ld pauses, %ld pictures stood still\n", paused, stood);
	return 0;
}
