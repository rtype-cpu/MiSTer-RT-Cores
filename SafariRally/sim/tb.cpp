// Runs the board with a ROM image and writes pictures, bus writes and sound.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: joy joy1 dsw flip slow hadj vadj   values for the inputs
//         script=<file>  lines "frame name value" that change an input
//                        or "frame p2390 value", a byte of the work memory
//         freeze=1       the CPU stands still while each picture is drawn, so
//                        that it is one moment, as in MAME (doubles the time)
//         ppm=<n>        every n-th picture as a PPM file
//         pics=1         all pictures as <prefix>.pic, 4 bits per pixel
//         log=1          all bus writes as <prefix>.wr: u32 CPU clock, u16 address, u8 data, u8 0
//         audio=1        sound as <prefix>.s16, 48 kHz (only with the real clock)
//
// joy: 1 right, 2 left, 16 accelerate, 32 start 1, 64 start 2, 128 coin
// The CPU starts with the first blank line, as in MAME, and frame n of the
// script changes the input at the start of blank lines number n.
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

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt;
	std::multimap<long, std::pair<std::string, long>> script;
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
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x2000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	if (fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "short ROM image\n"); return 2; }
	fclose(f);
	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto apply = [&]() {
		t->joy_0 = opt["joy"]; t->joy_1 = opt["joy1"]; t->dsw = opt["dsw"]; t->flip = opt["flip"];
		t->cpu_slow = opt["slow"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1; t->pause = 0;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	auto open = [&](const char *ext) { FILE *o = fopen((prefix + ext).c_str(), "wb"); if (!o) { perror(prefix.c_str()); exit(2); } return o; };
	FILE *pics = opt["pics"] ? open(".pic") : nullptr, *wr = opt["log"] ? open(".wr") : nullptr, *au = opt["audio"] ? open(".s16") : nullptr;
	bool freeze = opt["freeze"];

	// go to the first blank line
	while (B(v) != 207) tick();
	while (B(v) != 208) tick();
	t->reset = 0;
	auto start = [&](long n) {
		auto q = script.equal_range(n);
		for (auto i = q.first; i != q.second; ++i) {
			const std::string &k = i->second.first;
			if (k[0] == 'p' && k.size() == 5) {             // p2380: change work memory
				long a = strtol(k.c_str() + 1, 0, 16) & 0x7ff, b = (a & 0x3ff) | B(bank) << 10;
				(a & 0x400 ? B(bg_ram__DOT__mem) : B(fg_ram__DOT__mem))[b] = i->second.second;
			}
			else opt[k] = i->second.second;
		}
		apply();
	};
	start(0);

	std::vector<unsigned char> img; long fr = 0, badsize = 0;
	bool pvb = false, phs = false, pvs = false, frozen = false, drawing = false;
	long clk = 0, last_hs = 0, last_vs = 0, hs_p = 0, vs_p = 0, hs_w = 0, vs_w = 0;
	uint32_t cyc = 0; uint8_t pv = 208;
	double au_t = 0;
	while (fr < frames) {
		bool ce = t->ce_pix;
		if (wr && B(wr)) {
			uint32_t r[2] = {cyc, (uint32_t)(B(a) & 0xffff) | (uint32_t)B(cpu_do) << 16};
			fwrite(r, 4, 2, wr);
		}
		if (B(f1)) cyc++;
		tick(); clk++;
		if (au && (au_t += 48000.0 / 44e6) >= 1) { au_t -= 1; short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		// Start of the blank lines. With freeze the CPU stops here for one picture.
		uint8_t v = B(v);
		if (v == 208 && pv == 207) {
			if (freeze && !frozen) { frozen = true; t->pause = 1; }
			else { frozen = false; t->pause = 0; start(fr + 1); }
		}
		pv = v;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_p = clk - last_hs; last_hs = clk; }
		if (!t->hsync && phs) hs_w = clk - last_hs;
		if (t->vsync && !pvs) { vs_p = clk - last_vs; last_vs = clk; }
		if (!t->vsync && pvs) vs_w = clk - last_vs;
		if (!t->vblank && pvb) { img.clear(); drawing = !freeze || frozen; }
		if (drawing && !t->hblank && !t->vblank) img.push_back((t->rgb >> 21 & 4) | (t->rgb >> 14 & 2) | (t->rgb >> 7 & 1));
		if (t->vblank && !pvb && drawing) {
			if (img.size() != 256 * 208) badsize++;
			img.resize(256 * 208);
			if (pics) { std::vector<unsigned char> p(128 * 208); for (size_t i = 0; i < p.size(); i++) p[i] = img[2 * i] << 4 | img[2 * i + 1]; fwrite(p.data(), 1, p.size(), pics); }
			if (opt["ppm"] && fr % opt["ppm"] == 0) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 256 208 255\n");
				for (auto c : img) { unsigned char q[3] = {(unsigned char)(c & 4 ? 255 : 0), (unsigned char)(c & 2 ? 255 : 0), (unsigned char)(c & 1 ? 255 : 0)}; fwrite(q, 1, 3, o); }
				fclose(o);
			}
			drawing = false; fr++;
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank;
	}
	for (FILE *o : {pics, wr, au}) if (o) fclose(o);
	printf("frames %ld, wrong size %ld, line %ld clocks (sync %ld), picture %ld clocks (sync %ld), CPU clocks %u\n", fr, badsize, hs_p, hs_w, vs_p, vs_w, cyc);
	return badsize != 0;
}
