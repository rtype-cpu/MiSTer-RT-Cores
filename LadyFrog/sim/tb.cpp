// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 p1 sys, lf (1 = Lady Frog), mame (1 = MAME rules), flip,
//         joy joy1 usejoy (MiSTer controls), hadj vadj pause reset, trace=<first frame>, only (1 = no sound side, no pictures saved), script=<file>
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw1",0xDA},{"dsw2",0xF5},{"p1",0xff},{"sys",0xff},{"lf",1},{"mame",1},{"lead",47}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x78000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->p1 = o["p1"]; t->sys = o["sys"]; t->spr_high = o["lf"]; t->as_mame = o["mame"]; t->flip = o["flip"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	const bool o_only = o["only"];   // only the main processor and the picture run
	auto tick = [&]() { t->clk = 0; t->ck = 0; t->eval(); t->ck = t->d_en & (o_only ? 3 : 63); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the
	// reset, so it is let go "lead" clocks before, just after that first interrupt.
	do { tick(); } while (!t->d_vbl_tick);
	for (long i = 0; i < 262 * 3060 - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i <= o["lead"]; i++) tick();
	t->pause = o["pause"];
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool pm = 0, phs = 0, pvs = 0, pw = 0, pio = 0;
	const long trace = o["trace"]; long asum = 0;
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick(); clk++;
		long T = clk / 6;
		unsigned a = t->d_a;
		if (trace && fr >= trace && t->d_m1 && !pm) printf("%ld %04x\n", T, a);
		pm = t->d_m1;
		if (t->d_mem_wr && !pw && ((a >= 0xd000 && a <= 0xd403) || (a & 0xff00) == 0xdf00)) fprintf(lg, "%ld reg %04x %02x\n", T, a, t->d_dout);
		unsigned sa = t->d_sa;
		if (t->d_s_wr && !pio && ((sa >= 0xc800 && sa <= 0xca00) || sa == 0xd600)) fprintf(lg, "%ld snd %04x %02x\n", T, sa, t->d_sdout);
		pw = t->d_mem_wr; pio = t->d_s_wr;
		if (!o_only && clk % 8 == 0) { asum += (short)t->audio; if (clk % 1000 == 0) { short x = asum / 125; asum = 0; fwrite(&x, 2, 1, au); } }   // the mean: tones above 24 kHz must not fold back
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
		}
		if (t->d_vbl_tick) {
			if (fr && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(256 * 224 * 4);
			if (!o_only && img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 2048, rm); fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 128, rm);
			fwrite(&B(video__DOT__obj_ram__DOT__mem)[0], 1, 256, rm); fwrite(&B(ram__DOT__mem)[0], 1, 8192, rm);
			fr++;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines\n", 48000.0 / hp, 48000000.0 / vp, vp / hp);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
