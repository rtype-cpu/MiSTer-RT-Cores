// Runs the board with a ROM image and writes frames (PPM), memory dumps,
// sound (s16le at 48 kHz) and a log of the register writes.
//
//   tb rom.bin game frames out_prefix [key=value ...]
//   game is 0 for Jolly Jogger, 1 for Frog & Spiders
//   keys: dsw1 dsw2 play sys (input ports) flip pause hadj vadj first every near
//         script=<file> log=<file> wlog=<file> state=<file> au=0
//
// script is a text file with lines "frame name value" that change an input.
// state shows one picture from a memory dump of cap.lua, with the CPU stopped.
// Entries for frame 0 count from the start.
// mame=N puts the interrupt, the inputs and the memory dumps (every Nth frame) on the exact
// times MAME uses, k / 59.18 s after the start, so that both must do the same step by step.
// The picture starts again at the same moment, which adds about 5 CPU cycles to its blanking.
// cal=<CPU cycles> moves these times.
// shake=N changes H/V Position N times and pauses=N pauses N times, at random moments; frames,
// inputs and sound then count without the pauses. pre=1 reads the picture before the clock edge.
// near=N dumps the picture memory around every Nth frame (6 before to 6 after).
#include <algorithm>
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->board__DOT__##x
#define MEM(m) r->board__DOT__##m##__DOT__mem
#define VID(m) r->board__DOT__video__DOT__##m

int main(int argc, char **argv)
{
	if (argc < 5) { fprintf(stderr, "usage: tb rom game frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"near",0},{"dsw1",-1},{"dsw2",-1},{"sys",0},{"play",0},{"au",1},{"mame",0},{"cal",0},{"shake",0},{"pauses",0},{"seed",1},{"pre",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state; FILE *log = nullptr, *wlog = nullptr;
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
		else if (k == "wlog") wlog = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xb020, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }

	long frames = atol(argv[3]);
	std::string prefix = argv[4];
	auto *t = new Vboard;
	auto *r = t->rootp;
	bool sp = atoi(argv[2]);
	if (opt["dsw1"] < 0) opt["dsw1"] = sp ? 0xFF : 0x82;
	if (opt["dsw2"] < 0) opt["dsw2"] = sp ? 0x70 : 0x0F;
	auto apply = [&]() {
		t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->in_system = opt["sys"]; t->in_play = opt["play"];
		t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() {
		bool cpu = (t->count_o & 3) == 3 || !B(rst_n);
		t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = cpu; t->eval();
	};

	{ auto q = script.equal_range(0); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second; }
	apply(); t->fspider = sp; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();
	std::vector<unsigned char> st;
	if (state.size()) {                 // 9000-93FF, 9800-98FF, A000-FFFF, register 8FFC
		f = fopen(state.c_str(), "rb"); st.resize(0x6501);
		if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		fclose(f);
		for (int i = 0; i < 0x400; i++) MEM(vram)[i] = st[i];
		unsigned char *q = &st[0x400];
		for (int i = 0; i < 32; i++) { VID(scroll)[i] = q[i * 2]; VID(colour)[i] = q[i * 2 + 1]; }
		for (int i = 0; i < 16; i++) { VID(obj_y)[i] = q[64 + i * 4]; VID(obj_code)[i] = q[65 + i * 4]; VID(obj_col)[i] = q[66 + i * 4]; VID(obj_x)[i] = q[67 + i * 4]; }
		for (int i = 0; i < 8; i++) { VID(shot_y)[i] = q[0xa0 + i * 2]; VID(shot_x)[i] = q[0xa1 + i * 2]; }
		q = &st[0x500];
		for (int i = 0; i < 0x2000; i++) { MEM(dots0)[i] = q[i]; MEM(dots1)[i] = q[0x2000 + i]; MEM(dots2)[i] = q[0x4000 + i]; }
	}
	else t->reset = 0;

	FILE *au = opt["au"] && st.empty() ? fopen((prefix + ".s16").c_str(), "wb") : nullptr;
	std::vector<unsigned char> img; long fr = 0; long scount = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	const double hz = 24e6; int reg = 0, pmisc = -1;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0, sum = 0;
	long first = opt["first"], every = opt["every"], near = opt["near"];
	auto dump = [&](long k) {
		char name[600]; snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), k);
		FILE *o = fopen(name, "wb");
		for (int i = 0; i < 0x400; i++) fputc(MEM(vram)[i], o);
		for (int i = 0; i < 0x100; i++) fputc(MEM(attr)[i], o);
		for (int i = 0; i < 0x2000; i++) fputc(MEM(dots0)[i], o);
		for (int i = 0; i < 0x2000; i++) fputc(MEM(dots1)[i], o);
		for (int i = 0; i < 0x2000; i++) fputc(MEM(dots2)[i], o);
		fputc(B(misc), o);
		for (int i = 0; i < 0x800; i++) fputc(MEM(ram)[i], o);
		fclose(o);
	};
	auto inputs = [&](long k) {
		auto q = script.equal_range(k);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		apply();
	};
	srand48(opt["seed"]); const long total = frames * 405504L;
	std::vector<long> shake, pauses;
	for (long i = 0; i < opt["shake"]; i++) shake.push_back(total * 0.02 + drand48() * total * 0.96);
	for (long i = 0; i < opt["pauses"]; i++) pauses.push_back(total * 0.02 + drand48() * total * 0.96);
	std::sort(shake.begin(), shake.end()); std::sort(pauses.begin(), pauses.end());
	size_t si = 0, pi = 0; long game = 0, resume = -1, npause = 0, moves = 0; bool cut = false, run_old = true;
	std::map<long, long> hw, vw, hn, vn; long hon = 0, von = 0, hc = 0, vc = 0; bool chs = false, cvs = false, chb = false, cvb = false;
	std::vector<std::pair<int,int>> held;
	long mk = 1, t0 = -1; t->replay = opt["mame"] != 0;
	while (fr < frames) {
		if (st.size()) B(misc) = st[0x6500];
		bool ce = t->ce_pix;
		if (opt["mame"]) {
			if (t0 < 0 && B(rst_n)) t0 = clk + 8 * opt["cal"];
			t->nmi_in = t0 >= 0 && clk >= t0 + long(mk * hz / 59.18);
			if (t->nmi_in) { if (mk % opt["mame"] == 0) dump(mk); inputs(mk); mk++; B(timing__DOT__h) = 0; B(timing__DOT__v) = 240; }
		}
		if (si < shake.size() && clk >= shake[si]) { si++; moves++; opt["hadj"] = lrand48() & 15; opt["vadj"] = lrand48() & 15; apply(); }
		if (opt["pauses"]) {
			if (pi < pauses.size() && game >= pauses[pi] && resume < 0) { pi++; npause++; opt["pause"] = 1; apply(); resume = clk + long(drand48() * 3 * 405504); }
			if (resume >= 0 && clk >= resume) { resume = -1; opt["pause"] = 0; apply(); }
			if (B(run) != run_old) cut = true;
			run_old = B(run); if (run_old) game++;
		}
		int prgb = t->rgb, phbl = t->hblank, pvbl = t->vblank, phsy = t->hsync, pvsy = t->vsync;
		tick(); clk++;
		{       // every sync pulse, in clocks, and their number per line and picture
			bool a = t->hsync, b = t->vsync, c = t->hblank, d = t->vblank;
			if (a) hon++; else if (chs) { hw[hon]++; hon = 0; hc++; }
			if (b) von++; else if (cvs) { vw[von]++; von = 0; vc++; }
			if (!c && chb) { hn[hc]++; hc = 0; }
			if (!d && cvb) { vn[vc]++; vc = 0; }
			chs = a; cvs = b; chb = c; cvb = d;
		}
		if (au && B(run)) { sum += (short)t->audio; if (++scount % 500 == 0) { short s = sum / 500; sum = 0; fwrite(&s, 2, 1, au); } }
		if (wlog && B(wr) && mk > first - 3 && (B(a) == 0x8ffc || B(a) >= 0x9000)) {     // see compare_beam.py
			int a = B(a), i = a == 0x8ffc ? 0x6500 : a < 0x9400 ? a - 0x9000 : a >= 0xa000 ? a - 0xa000 + 0x500 : a >= 0x9800 && a < 0x9900 ? a - 0x9800 + 0x400 : -1;
			if (i >= 0) fprintf(wlog, "%ld %d %d %X %X\n", mk - 1, B(timing__DOT__v), B(timing__DOT__h), i, B(cpu_do));
		}
		if (log && B(wr) && (B(a) & 0xfff8) == 0x8ff8) {
			int d = B(cpu_do);
			switch (B(a) & 7) {
				case 0: reg = d & 15; break;
				case 2: fprintf(log, "%.6f ay%X %02X\n", ((opt["pauses"] ? game : clk) - (t0 < 0 ? 0 : t0)) / hz, reg, d); break;
				case 4: if (d != pmisc) fprintf(log, "%.6f misc %02X\n", ((opt["pauses"] ? game : clk) - (t0 < 0 ? 0 : t0)) / hz, d); pmisc = d; break;
				case 5: fprintf(log, "%.6f coin %02X\n", ((opt["pauses"] ? game : clk) - (t0 < 0 ? 0 : t0)) / hz, d); break;
			}
		}
		if (!ce) continue;
		int rgb = t->rgb, hbl = t->hblank, vbl = t->vblank;
		if (opt["pre"]) { rgb = prgb; hbl = phbl; vbl = pvbl; }
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!hbl && !vbl) {
			img.push_back(rgb >> 16); img.push_back(rgb >> 8); img.push_back(rgb); w++;
		}
		if (hbl && !phb && !vbl) { width = w; w = 0; lines++; }
		if (vbl && !pvb) {
			// with mame=N the blanking starts just before the interrupt number mk
			long pk = opt["mame"] ? mk : fr;
			if (pk >= first && (pk - first) % every == 0 && !cut && B(run) && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), pk);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (near && B(run) && fr > 10 && (fr + 6) % near < 13) {      // memory as in the captures of cap.lua
				dump(fr);
			}
			img.clear(); lines = 0; w = 0; cut = !B(run);
			if (B(run)) { fr++; if (!opt["mame"]) inputs(fr); }
		}
		phs = t->hsync; pvs = t->vsync; pvb = vbl; phb = hbl;
	}
	if (au) fclose(au);
	if (log) fclose(log);
	if (wlog) fclose(wlog);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	auto show = [](const char *n, std::map<long,long> &m) { printf("%s", n); for (auto &i : m) printf(" %ld (%ld times)", i.first, i.second); printf("\n"); };
	if (moves || npause) {
		printf("%ld position changes, %ld pauses\n", moves, npause);
		show("hsync length in clocks:", hw); show("vsync length in clocks:", vw); show("hsyncs per line:", hn); show("vsyncs per picture:", vn);
	}
	return 0;
}
