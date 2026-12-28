// Runs the board with a ROM image. Writes pictures, memory, sound (s16le, 48 kHz)
// and logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: in0 in1 dswa dswb dswc (as the 6809 sees them) test pause hadj vadj
//         short=1       a coin button gives one pulse of 0.1 s, as in the core
//         start         number of the first frame, to agree with MAME's
//         first, every  which pictures to save as raw RGB (.rgb, 256 x 224)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input
//         pauses=N from=F seed=S   N pauses at random clocks after picture F, each one to three pictures
//                       long to the clock, so that the game must go on as if nothing had happened
//         plen=1        pauses of any length up to three pictures
//         moves=N       N changes of hadj and vadj at random clocks, and a check of all sync pulses
//         tr0 tr1       log the bus of the sound processor between two times (us)
//         log=<file>    writes to the chips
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
#ifndef MULT
#define MULT 1
#endif

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"start",0},{"hcc",40},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"ram",0},{"test",0},{"short",0},{"pauses",0},{"plen",0},{"moves",0},{"from",620},{"seed",1},{"tr0",0},{"tr1",0},
		{"in0",0xff},{"in1",0xff},{"dswa",0x2f},{"dswb",0},{"dswc",0xff}};
	std::multimap<long, std::pair<std::string,long>> script;
	FILE *log = nullptr;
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
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x4000, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	if (fread(rom.data(), 1, rom.size(), f) != rom.size()) fprintf(stderr, "warning: short rom image\n");
	fclose(f);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vboard;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw_a = opt["dswa"]; t->dsw_b = opt["dswb"]; t->dsw_c = opt["dswc"];
		t->in0 = ~opt["in0"] & 0x7f; t->in1 = ~opt["in1"] & 0xff; t->test = opt["test"]; t->pause = opt["pause"]; t->coin_short = opt["short"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { bool c = t->cpu_clk_en; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; tick();
	long fr = opt["start"];
	auto script_run = [&](long a) {
		auto q = script.equal_range(a);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		apply();
	};
	for (long i = 0; i <= fr; i++) script_run(i);
	while (B(line) != 0) tick();
	// MAME's picture starts when the last register of the 6845 is written
	while (B(line) != 272 || B(hcc) != opt["hcc"]) tick();
	t->reset = 0;
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img;
	bool pvb = true, phs = false, pvs = false, pline = false, pbank = false, shot = false;
	const double hz = 5.6e6 * MULT; int reg[2] = {0, 0}, crt = 0, opb = 0;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, aud = 0;
	long first = opt["first"], every = opt["every"], end = frames;
	auto name = [&](long n, const char *x) { char b[700]; snprintf(b, sizeof b, "%s_%05ld.%s", prefix.c_str(), n, x); return fopen(b, "wb"); };
	srand(opt["seed"]); const long PIC = 360L * 276 * MULT;
	long pleft = opt["pauses"], mleft = opt["moves"], pend = 0, next_p = -1, next_m = -1, paused_wr = 0, npause = 0, nmove = 0;
	long hw0 = 1e9, hw1 = 0, vw0 = 1e9, vw1 = 0, hp0 = 1e9, hp1 = 0, vp0 = 1e9, vp1 = 0, hs_n = 0, vs_n = 0;
	std::vector<unsigned char> img2; long pre_n = 0, pre_bad = 0;
	auto rnd = [&](long n) { return (long)(((unsigned long)rand() << 20 ^ rand()) % n); };
	while (fr < end || shot) {
		if (fr >= opt["from"]) {
			if (next_p < 0 && pleft > 0 && !pend) next_p = clk + 1 + rnd(PIC * 8);
			if (next_m < 0 && mleft > 0) next_m = clk + 1 + rnd(PIC * 3);
			if (clk == next_p) { t->pause = 1; pend = opt["plen"] ? clk + 1 + rnd(PIC * 3) : clk + PIC * (1 + rnd(3)); next_p = -1; pleft--; npause++; }
			if (pend && clk == pend) { t->pause = 0; pend = 0; }
			if (clk == next_m) { opt["hadj"] = rnd(16); opt["vadj"] = rnd(16); t->h_adj = opt["hadj"]; t->v_adj = opt["vadj"]; next_m = -1; mleft--; nmove++; }
			if (pend && clk > pend - PIC && (B(mwr) || B(swr))) paused_wr++;
		}
		if (log) {
			double now = clk / hz; int a = B(ma), d = B(mdo);
			if (B(mwr)) {
				if (a >= 0x8000 && a < 0x8004) fprintf(log, "%.6f pia%d %02X\n", now, a & 3, d);
				if (a == 0x8004) fprintf(log, "%.6f snd %02X\n", now, d);
				if (a == 0xb000) crt = d;
				if (a == 0xb001) fprintf(log, "%.6f crt%X %02X\n", now, crt, d);
			}
			if (B(cen_s) && now * 1e6 >= opt["tr0"] && now * 1e6 < opt["tr1"])
				fprintf(log, "%.6f %s %04X %02X\n", now, B(swr) ? "sw" : "sr", (int)B(sa), (int)(B(swr) ? B(sdo) : B(sdi)));
			if (B(swr)) {
				int o = B(sa), v = B(sdo);
				if (o == 0xf000) fprintf(log, "%.6f ans %02X\n", now, ~v & 255);
			}
			int pb = B(pb), pa = B(psg_pa);
			if (pb != opb) {
				if ((pb ^ opb) & 0x20) fprintf(log, "%.6f bank %d\n", now, pb >> 5 & 1);
			}
			if ((opb & 4) && !(pb & 4)) for (int c = 0; c < 2; c++) if (opb & (8 << c)) {      // end of the strobe
				if (opb & 1) reg[c] = pa & 15; else fprintf(log, "%.6f ay%d_%X %02X\n", now, c, reg[c], pa);
			}
			opb = pb;
		}
		bool ce = t->ce_pix;
		if (ce && !t->hblank && !t->vblank) { int c = t->rgb; img2.push_back(c & 4 ? 255 : 0); img2.push_back(c & 2 ? 255 : 0); img2.push_back(c & 1 ? 255 : 0); }
		tick(); clk++;
		aud += 48000; if (aud >= hz) { aud -= hz; short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; if (hs_n++ > 1) { hp0 = std::min(hp0, hs_period); hp1 = std::max(hp1, hs_period); } last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; if (vs_n++ > 1) { vp0 = std::min(vp0, vs_period); vp1 = std::max(vp1, vs_period); } last_vs = clk; }
		if (!t->hsync && phs && hs_n > 1) { hw0 = std::min(hw0, clk - last_hs); hw1 = std::max(hw1, clk - last_hs); }
		if (!t->vsync && pvs && vs_n > 1) { vw0 = std::min(vw0, clk - last_vs); vw1 = std::max(vw1, clk - last_vs); }
		if (!t->hblank && !t->vblank) { int c = t->rgb; img.push_back(c & 4 ? 255 : 0); img.push_back(c & 2 ? 255 : 0); img.push_back(c & 1 ? 255 : 0); }
		if (t->vblank && !pvb) {
			if (shot) {
				if (img.size() != 256 * 224 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
				FILE *o = name(fr, "rgb"); fwrite(img.data(), 1, img.size(), o); fclose(o); shot = false;
			}
			if (fr > 2) { pre_n++; if (img != img2) pre_bad++; }
			img.clear(); img2.clear();
		}
		bool l = B(line) == 224;
		if (l && !pline && !t->pause) {
			fr++;
			if (fr >= first && (fr - first) % every == 0 && fr <= end) {
				shot = true; if (log) fprintf(log, "%.6f frame %ld\n", clk / hz, fr);
				if (opt["ram"]) {
					FILE *o = name(fr, "ram");
					for (int i = 0; i < 0x4000; i++) fputc(B(ram__DOT__mem)[i], o);
					for (int i = 0; i < 0x4000; i++) fputc(B(colram__DOT__mem)[i] << 5, o);
					for (int i = 0; i < 8; i++) fputc(B(nv)[i], o);
					fputc(B(pb) >> 5 & 1, o); fclose(o);
				}
			}
			script_run(fr);
		}
		pline = l; phs = t->hsync; pvs = t->vsync; pvb = t->vblank;
	}
	fclose(au); if (log) fclose(log);
	printf("%ld pauses, %ld writes during them; %ld moves\n", npause, paused_wr, nmove);
	printf("hsync %ld pulses, width %.3f to %.3f dots, distance %.3f to %.3f; vsync %ld, width %.3f to %.3f lines, distance %.3f to %.3f\n",
		hs_n, hw0 * 1. / MULT, hw1 * 1. / MULT, hp0 * 1. / MULT, hp1 * 1. / MULT, vs_n, vw0 / 360. / MULT, vw1 / 360. / MULT, vp0 / 360. / MULT, vp1 / 360. / MULT);
	printf("%ld pictures read just before the clock edge, %ld differ from those read after it\n", pre_n, pre_bad);
	printf("hsync %.3f kHz, vsync %.3f Hz\n", hz / 1000 / hs_period, hz / vs_period);
	return 0;
}
