// The core at its real timing (44 MHz, 2.0 MHz CPU, 61.04 Hz), for the tests of
// Pause and of H/V Position.
//
//   tb_real rom.bin steps out_prefix [key=value ...]
//   keys: dsw flip hadj vadj   values for the inputs
//         script=<file>  lines "step joy value". A step is one turn of the
//                        game's main loop (one per picture); the input changes
//                        when the program is at 008E, just before it reads it,
//                        so the input follows the game and not the clock.
//         events=<file>  lines "clock name value" with the names pause, hadj,
//                        vadj; clock counts the 44 MHz clocks from the start
//         pics=1         all pictures as <prefix>.pic, and for each in <prefix>.pi
//                        u32 step, CPU clock at the start and at the end, 0
// Always: <prefix>.wr   every bus write: u32 CPU clock, u16 address, u8 data, u8 0
//         <prefix>.sync every edge: u64 clock * 8 + signal * 2 + level,
//                       signal 0 hsync, 1 vsync, 2 hblank, 3 vblank
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) t->rootp->top__DOT__board__DOT__##x
struct Ev { long at; std::string n; long v; };
static std::vector<Ev> load(const std::string &p)
{
	std::vector<Ev> r; std::ifstream f(p); std::string line;
	if (!f) { perror(p.c_str()); exit(2); }
	while (std::getline(f, line)) { std::istringstream s(line); Ev e; if (s >> e.at >> e.n >> e.v) r.push_back(e); }
	return r;
}
int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb_real rom steps prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt; std::vector<Ev> script, events;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") script = load(v);
		else if (k == "events") events = load(v);
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x2000, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "ROM image?\n"); return 2; }
	fclose(f);
	long steps = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop;
	t->joy_0 = 0; t->joy_1 = 0; t->dsw = opt["dsw"]; t->flip = opt["flip"]; t->cpu_slow = 0;
	t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->pause = 0;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	while (B(v) != 207) tick();
	while (B(v) != 208) tick();
	t->reset = 0;
	auto open = [&](const char *ext) {
		FILE *o = fopen((prefix + ext).c_str(), "wb"); if (!o) { perror(prefix.c_str()); exit(2); }
		setvbuf(o, 0, _IOFBF, 1 << 20); return o;
	};
	FILE *wr = open(".wr"), *sy = open(".sync"), *pic = opt["pics"] ? open(".pic") : nullptr, *pi = pic ? open(".pi") : nullptr;
	size_t sn = 0, en = 0; long clk = 0, step = 0, npic = 0, bad = 0;
	uint32_t cyc = 0, p0[2] = {0, 0}; uint16_t pa = 0;
	int old = -1; bool drawing = false;
	std::vector<unsigned char> img; img.reserve(256 * 208);
	while (step < steps) {
		while (en < events.size() && events[en].at <= clk) {
			const Ev &e = events[en++];
			if (e.n == "pause") t->pause = e.v;
			else if (e.n == "hadj") t->h_adj = e.v & 15;
			else if (e.n == "vadj") t->v_adj = e.v & 15;
			else return 2;
		}
		uint16_t a = B(a);
		if (a == 0x8e && pa != 0x8e) { step++; while (sn < script.size() && script[sn].at <= step) t->joy_0 = script[sn++].v; }
		pa = a;
		if (B(wr)) { uint32_t r[2] = {cyc, (uint32_t)a | (uint32_t)B(cpu_do) << 16}; fwrite(r, 4, 2, wr); }
		if (B(f1)) cyc++;
		bool ce = t->ce_pix;
		tick(); clk++;
		if (!ce) continue;
		int now = t->hsync | t->vsync << 1 | t->hblank << 2 | t->vblank << 3;
		if (now != old) {
			if (old >= 0) {
				for (int i = 0; i < 4; i++) if ((now ^ old) >> i & 1) { uint64_t r = (uint64_t)clk << 3 | i << 1 | (now >> i & 1); fwrite(&r, 8, 1, sy); }
				if ((old & 8) && !(now & 8)) { drawing = true; img.clear(); p0[0] = step; p0[1] = cyc; }
				if (drawing && !(old & 8) && (now & 8)) {
					drawing = false; npic++; if (img.size() != 256 * 208) bad++;
					img.resize(256 * 208);
					if (pic) {
						static unsigned char p[128 * 208];
						for (size_t i = 0; i < sizeof p; i++) p[i] = img[2 * i] << 4 | img[2 * i + 1];
						fwrite(p, 1, sizeof p, pic);
						uint32_t r[4] = {p0[0], p0[1], cyc, 0}; fwrite(r, 4, 4, pi);
					}
				}
			}
			old = now;
		}
		if (drawing && !(now & 12)) img.push_back((t->rgb >> 21 & 4) | (t->rgb >> 14 & 2) | (t->rgb >> 7 & 1));
	}
	for (FILE *o : {wr, sy, pic, pi}) if (o) fclose(o);
	printf("steps %ld, clocks %ld (%.2f s), CPU clocks %u (%.2f s), pictures %ld, wrong size %ld, events %zu of %zu\n",
		step, clk, clk / 44e6, cyc, cyc / 2e6, npic, bad, en, events.size());
	return bad != 0;
}
