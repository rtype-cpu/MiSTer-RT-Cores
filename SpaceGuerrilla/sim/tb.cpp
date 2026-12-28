// Runs the whole board from power-on with a ROM image.
//
//   tb rom.bin frames out_folder [key=value ...]
//   keys: 9800 9801 9802 9805 9806 (hexadecimal names of the input ports), upright flip pause hadj vadj
//         first every (saved pictures and memory), sound=1, script=<file>, mame=1
//
// script has lines "frame name value" that change a key. mame=1 puts the interrupt on the times MAME
// uses (60 per second, the first after 1/60 s) and starts the pictures with it, so that both do
// the same step by step. cal=-1 (clocks of the processor) moves these times: with -1 the interrupt meets the
// same instruction as in MAME, which the return addresses on the stack show. The inputs change and the memory
// is saved a little later: a read or write that is before the end of the picture in MAME has to be before it here, too.
// RD goes low 1.5 clocks after the time MAME notes for a read and the processor takes the data 2 clocks after that.
// A read that MAME notes at the last whole clock before the end of the picture already gets the new inputs there.
// Without mame=1 the board runs on its own timing, 59.64 pictures per second.
//
// events.bin has the format of cap.lua. fNNNNN_ram.bin: work RAM, bitmap, colours.
// fNNNNN.ppm: the picture as it left the board. sound.s16: 48077 Hz.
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
#include <cstdint>
#ifndef STEP
#define STEP 4
#endif
#define B(x) r->board__DOT__##x
#define MEM(m) r->board__DOT__##m##__DOT__mem

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames folder [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"first",1},{"every",10},{"sound",0},{"mame",0},{"cal",-1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k != "script") { opt[k] = strtol(v.c_str(), 0, 0); continue; }
		std::ifstream f(v); std::string line;
		if (!f) { perror(v.c_str()); return 2; }
		while (std::getline(f, line)) {
			std::istringstream s(line); long fr; std::string n, val;
			if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
		}
	}
	std::vector<unsigned char> rom(0x3040, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }
	long frames = atol(argv[2]); std::string dir = argv[3];

	auto *t = new Vboard; auto *r = t->rootp;
	auto apply = [&]() {
		t->in9800 = opt["9800"]; t->in9801 = opt["9801"]; t->in9802 = opt["9802"]; t->in9805 = opt["9805"]; t->in9806 = opt["9806"];
		t->upright = opt["upright"]; t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto inputs = [&](long k) {
		auto q = script.equal_range(k);
		for (auto i = q.first; i != q.second; ++i) {
			const std::string &n = i->second.first;
			if (n[0] == 'm' && n.size() == 5) MEM(ram)[strtol(n.c_str() + 1, 0, 16) & 0x7ff] = i->second.second;     // a byte of the work RAM
			else opt[n] = i->second.second;
		}
		apply();
	};
	const bool snd = opt["sound"];
	// One evaluation per clock: the clock inputs stay high, and Verilator's notes of their last state
	// are set by hand (names of Verilator 5.054). CLASSIC=1 does it the ordinary way, for a check.
	const bool classic = getenv("CLASSIC") != nullptr;
	t->clk = t->cpu_clk = t->snd_clk = 0; t->eval();
	auto tick = [&]() {
		bool cpu = t->ce_pix || t->reset, sd = snd || t->reset;
		if (classic) { t->clk = t->cpu_clk = t->snd_clk = 0; t->eval(); }
#define P(c, on) r->__Vtrigprevexpr___TOP__##c##__0 = r->__Vtrigprevexpr___TOP__##c##__1 = !(on)
		else { P(clk, true); P(cpu_clk, cpu); P(snd_clk, sd); }
		t->clk = 1; t->cpu_clk = cpu || !classic; t->snd_clk = sd || !classic; t->eval();
	};
	inputs(0); t->reset = 1; t->replay = opt["mame"] != 0;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 64; i++) tick();
	if (!opt["mame"]) { while (t->vblank) tick(); while (!t->vblank) tick(); }
	t->reset = 0;

	FILE *ev = fopen((dir + "/events.bin").c_str(), "wb"); if (!ev) { perror(dir.c_str()); return 2; }
	FILE *au = opt["sound"] ? fopen((dir + "/sound.s16").c_str(), "wb") : nullptr;
	const long PER = 16 / STEP;                          // clocks for each clock of the processor
	const double HZ = 40e6 / STEP;
	long clk = 0, fr = 0, saved = 0, next = long(HZ / 60 + .5) + opt["cal"] * PER;
	auto put = [&](int kind, int a, int d) {
		uint32_t c = (clk + PER / 2) / PER; unsigned char b[8] = {(unsigned char)c, (unsigned char)(c >> 8), (unsigned char)(c >> 16), (unsigned char)(c >> 24),
			(unsigned char)a, (unsigned char)(a >> 8), (unsigned char)d, (unsigned char)kind};
		fwrite(b, 1, 8, ev);
	};
	auto dump = [&](long k) {
		char nm[600]; snprintf(nm, sizeof nm, "%s/f%05ld_ram.bin", dir.c_str(), k); FILE *o = fopen(nm, "wb");
		fwrite(&MEM(ram)[0], 1, 0x800, o); fwrite(&MEM(bitmap)[0], 1, 0x2000, o); fwrite(&MEM(colours)[0], 1, 0x2000, o); fclose(o);
	};
	std::vector<unsigned char> img; img.reserve(256 * 224 * 3);
	bool pvb = true, phs = false, pvs = false, wr = false, rd = false; long hs = 0, vs = 0, hsp = 0, vsp = 0, asum = 0, acnt = 0;
	const long first = opt["first"], every = opt["every"];
	long settle_at = -1;
	auto settle = [&]() {
		settle_at = -1; if (fr >= first && fr % every == 0) dump(fr);
		inputs(fr);
	};
	auto end_of_picture = [&]() {                            // the interrupt comes now
		fr++; put(2, fr, 0);
		if (fr >= first && fr % every == 0) {
			if (img.size() == 256 * 224 * 3) {
				char nm[600]; snprintf(nm, sizeof nm, "%s/f%05ld.ppm", dir.c_str(), fr); FILE *o = fopen(nm, "wb");
				fprintf(o, "P6 256 224 255\n"); fwrite(img.data(), 1, img.size(), o); fclose(o); saved++;
			}
			else fprintf(stderr, "picture %ld has %zu dots\n", fr, img.size() / 3);
		}
		img.clear();
		if (opt["mame"]) settle_at = PER * ((fr * 2500000 + 59) / 60 + 1) + PER / 4; else settle();
	};
	int pushed = 0; FILE *nm = opt["nmi"] ? fopen((dir + "/nmi.txt").c_str(), "w") : nullptr;    // like NMI=1 of cap.lua
	while (fr < frames || settle_at >= 0) {
		t->nmi_in = 0; if (clk == settle_at) settle();
		if (opt["mame"] && clk == next) {
			t->nmi_in = 1; end_of_picture(); next = long(HZ * (fr + 1) / 60 + .5) + opt["cal"] * PER;
			B(timing__DOT__h) = 0; B(timing__DOT__v) = 258;     // 60 Hz leaves room for 260.4 lines
		}
		bool ce = t->ce_pix; tick(); clk++;
		bool w = B(wr_level), d = B(rd_level); int a = B(a);
		if (w && !wr && a >= 0x9000 && a < 0xe000) put(0, a, B(cpu_do));
		else if (w && !wr && (a & 0xf800) != 0x7000) put(3, a, B(cpu_do));
		if (w && !wr) pushed = (pushed << 8 & 0xff00) | B(cpu_do);
		if (d && !rd) {
			if (nm && a == 0x66) fprintf(nm, "%ld %04X %ld\n", fr, pushed, (clk + PER / 2) / PER);
			if (nm && a == 0x9801 && opt["nmi"] > 1) fprintf(nm, "R %ld %ld\n", fr, clk);
			if ((a & 0xe000) == 0xa000) put(1, a, 0);
			else if (!(a < 0x2000 || (a >= 0x3000 && a < 0x4000) || (a & 0xf800) == 0x7000 || (a & 0xe000) == 0xc000 ||
				(a >= 0x9800 && a <= 0x9802) || a == 0x9805 || a == 0x9806)) put(4, a, 0);
		}
		wr = w; rd = d;
		if (au) { asum += (short)t->audio; if (++acnt == 832 / STEP) { short s = asum / acnt; fwrite(&s, 2, 1, au); asum = acnt = 0; } }
		if (!ce) continue;
		if (t->hsync && !phs) { hsp = clk - hs; hs = clk; }
		if (t->vsync && !pvs) { vsp = clk - vs; vs = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
		if (!opt["mame"] && t->vblank && !pvb) end_of_picture();
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank;
	}
	fclose(ev); if (au) fclose(au); if (nm) fclose(nm);
	if (FILE *d = fopen((dir + "/done").c_str(), "w")) fclose(d);     // a whole run, for make_results.py
	printf("%s: %ld frames, %ld pictures, hsync %.3f kHz, vsync %.3f Hz\n", dir.c_str(), fr, saved, HZ / 1000 / hsp, HZ / vsp);
	return 0;
}
