// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 48 kHz) and a log of the writes to the ports and the sound chips.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 sys p1 p2 (input ports) flip pause hadj vadj first every near
//         script=<file> log=<file> state=<file>
//         pauses=<n> about n clocks in a billion start a pause (random length and moment)
//         moves=<n>  about n clocks in a billion change H/V Position; seed=<n> for both
//
// Time, pictures and sound stand still in a pause, so a run with pauses must give
// the same files as one without.
//
//         work=1 saves the program's own memory (8000 to 8fff) with every picture
//
// script is a text file with lines "frame name value" that change an input. A name
// from 8000 to 8fff writes the value into the program's memory.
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
#include <random>
#include <set>

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"near",0},{"work",0},{"pauses",0},{"moves",0},{"seed",1},{"early",1056},{"dsw1",0x80},{"dsw2",0},{"sys",0},{"p1",0},{"p2",0}};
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
	std::vector<unsigned char> rom(0x22500, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->in_system = opt["sys"]; t->in_p1 = opt["p1"]; t->in_p2 = opt["p2"];
		t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) r->top__DOT__board__DOT__##m##__DOT__mem
	bool pic = true;                    // the picture circuit stands still in frames nobody will see
	auto tick = [&]() {
		int c = t->count_o; bool rst = !B(rst_n);
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->snd_clk = 0; t->pic_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = rst || (c & 7) == 7; t->bus_clk = rst || (c & 7) == 4 || (c & 7) == 5;
		t->snd_clk = rst || (c & 7) == 0; t->pic_clk = pic; t->eval();
	};

	auto step = [&](long n) { auto q = script.equal_range(n); for (auto i = q.first; i != q.second; ++i) {
			const std::string &k = i->second.first;
			if (k.size() == 4 && k[0] == '8') MEM(main_ram)[strtol(k.c_str(), 0, 16) & 0xfff] = i->second.second;
			else opt[k] = i->second.second;
		}
		apply(); };
	step(0); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();
	std::vector<unsigned char> st;
	if (state.size()) {                 // 400 sprites, 400 text, 800 background, scroll, text bank, flip
		f = fopen(state.c_str(), "rb"); st.resize(0x1003); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x400; i++) { MEM(obj_ram)[i] = st[i]; MEM(text_ram)[i] = st[0x400 + i]; }
		for (int i = 0; i < 0x800; i++) MEM(back_ram)[i] = st[0x800 + i];
	}
	else {                              // MAME starts at the beginning of the blanking, so do we
		while (!t->vblank) tick();       // (the processor needs 66 of its clocks to get going)
		for (long i = 0; i < 384 * 264 * 8 - opt["early"]; i++) tick();
		t->reset = 0;
	}

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = t->vblank, phs = false, pvs = false, phb = true, prst = false;
	const double hz = 48e6; int reg[2] = {0, 0}; bool psw = false;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"];
	auto shown = [&](long k) { return k >= first && (k - first) % every == 0; };
	pic = shown(0);
	std::mt19937_64 rnd(opt["seed"]);
	auto chance = [&](long n) { return n && (long)(rnd() % 1000000000) < n; };
	long pause_left = 0, pause_count = 0, pause_writes = 0, move_count = 0, hs_len = 0, vs_len = 0, line_len = -1000000, vs_dist = -1000000;   // the first ones are not whole
	std::set<long> hs_lens, vs_lens, line_lens, vs_dists; bool hs0 = false, vs0 = false;
	auto text = [](const std::set<long> &a) { std::string o; for (long x : a) o += " " + std::to_string(x); return o; };
	while (fr < frames) {
		if (chance(opt["moves"])) { opt["hadj"] = rnd() & 15; opt["vadj"] = rnd() & 15; move_count++; apply(); }
		if (pause_left && !--pause_left) t->pause = 0;
		else if (!pause_left && fr > 10 && chance(opt["pauses"])) { t->pause = 1; pause_left = 1 + rnd() % 2500000; pause_count++; }
		if (t->ce_pix) {                 // the sync pulses, in dots, also in a pause
			line_len++; vs_dist++;
			if (t->hsync && !hs0) { if (line_len > 0) line_lens.insert(line_len); line_len = 0; }
			if (t->vsync && !vs0) { if (vs_dist > 0) vs_dists.insert(vs_dist); vs_dist = 0; }
			if (t->hsync) hs_len++; else if (hs0) { hs_lens.insert(hs_len); hs_len = 0; }
			if (t->vsync) vs_len++; else if (vs0) { vs_lens.insert(vs_len); vs_len = 0; }
			hs0 = t->hsync; vs0 = t->vsync;
		}
		if (opt["pauses"] && !B(run)) {
			if (B(bus_wr) || B(vbl_start)) pause_writes++;
			tick(); continue;
		}
		if (st.size()) { B(scroll) = st[0x1000]; B(char_bank) = st[0x1001]; B(flip_latch) = st[0x1002]; }
		bool ce = t->ce_pix;
		tick(); clk++;
		if (clk % 1000 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (log) {
			if (B(wr_f080) || B(wr_f100) || B(wr_f000)) fprintf(log, "%.6f io%03X %02X\n", clk / hz, B(bus_a) & 0xfff, B(bus_do));
			bool sw = B(swr);
			if (sw && !psw) {
				int a = B(sa) >> 12, d = B(sdo);
				if (a == 4) reg[0] = d & 15; else if (a == 6) reg[1] = d & 15;
				else if (a == 3) fprintf(log, "%.6f ay1%X %02X\n", clk / hz, reg[0], d);
				else if (a == 5) fprintf(log, "%.6f ay2%X %02X\n", clk / hz, reg[1], d);
			}
			psw = sw;
		}
		bool rst = B(rst_n);
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			if (pic) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); } w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (shown(fr) && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (opt["work"] && fr > 10 && shown(fr)) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.work", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); for (int i = 0; i < 0x1000; i++) fputc(MEM(main_ram)[i], o); fclose(o);
			}
			if (opt["near"] && fr > 10 && (fr + 6) % opt["near"] < 13) {      // memory as in the captures of cap.lua
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb");
				for (int i = 0; i < 0x400; i++) fputc(MEM(obj_ram)[i], o);
				for (int i = 0; i < 0x400; i++) fputc(MEM(text_ram)[i], o);
				for (int i = 0; i < 0x800; i++) fputc(MEM(back_ram)[i], o);
				fputc(B(scroll), o); fputc(B(char_bank), o); fputc(B(flip_latch), o); fclose(o);
			}
			img.clear(); lines = 0; w = 0; fr++; pic = shown(fr);
			step(fr - 1);                    // the first blanking begins right after the start
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (log) fclose(log);
	if (opt["pauses"]) printf("%ld pauses, %ld writes or blankings seen by the game in them\n", pause_count, pause_writes);
	if (opt["moves"]) printf("%ld moves\n", move_count);
	if (opt["pauses"] || opt["moves"]) printf("in dots: hsync length%s, vsync length%s, lines%s, pictures%s\n",
		text(hs_lens).c_str(), text(vs_lens).c_str(), text(line_lens).c_str(), text(vs_dists).c_str());
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
