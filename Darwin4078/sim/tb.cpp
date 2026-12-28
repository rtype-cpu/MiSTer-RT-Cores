// Runs the board and writes pictures, memory, sound (s16le, 48 kHz) and writes of
// the programs in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 coin p1 p2 flip, joy joy1 usejoy (MiSTer controls), hadj vadj pause, script=<file>
//   lead: processor cycles between the end of the reset and the first frame start; late: clocks that inputs come after a frame start
//   replay=<prefix>: no program. The memory of every frame of a MAME run is put in and drawn.
//   every=n: only every n-th frame of it, the others are marked -1
//   tscript=<file>: lines "seconds key value", at any clock. joy presses that are not tied to a frame
//   rndpos=n: n random changes of hadj and vadj at random clocks, one per picture; rndpause=n: n pauses of random length at random
//   clocks. seed=. The frames, times and sound samples of a pause are left out, so all files must be those of a run without pauses
//   stems=1: also the three parts of the sound (PREFIX.stm, three numbers per sample)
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
#define DIV (SHORT ? 2 : 8)
const long FRAME = 272 * 384 * DIV;
const int RAM = 0x1100, W = 256, H = 240;
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::string replay;
	std::map<std::string, long> o = {{"dsw1",0xdf},{"dsw2",0x1f},{"coin",0xe0},{"p1",0xff},{"p2",0xff},{"lead",0},{"every",1},{"late",1}};
	std::multimap<long, std::pair<std::string,long>> script, timed;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "tscript") {
			std::ifstream f(v); if (!f) return 2; double T; std::string n, val; while (f >> T >> n >> val) timed.insert({long(T * 6e6 * DIV), {n, strtol(val.c_str(), 0, 0)}});
		} else if (k == "replay") replay = v; else o[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x56200, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw1 = o["dsw1"]; t->dsw2 = (o["dsw2"] & 0x1f) | (o["coin"] & 0xe0); t->p1 = o["p1"]; t->p2 = o["p2"]; t->flip_sw = o["flip"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto cell = [&](int i) -> unsigned char & {          // of the memory as it is in the .ram file
		if (i < 0x100) switch (i & 3) { case 0: return B(video__DOT__spr_ram0__DOT__mem)[i >> 2]; case 1: return B(video__DOT__spr_ram1__DOT__mem)[i >> 2];
			case 2: return B(video__DOT__spr_ram2__DOT__mem)[i >> 2]; default: return B(video__DOT__spr_ram3__DOT__mem)[i >> 2]; }
		i -= 0x100;
		if (i < 0x400) return B(video__DOT__fg_ram__DOT__mem)[i];
		if (i >= 0xc00) return i & 1 ? B(video__DOT__bg_ram1__DOT__mem)[(i & 0x3ff) >> 1] : B(video__DOT__bg_ram0__DOT__mem)[(i & 0x3ff) >> 1];
		return B(ram__DOT__mem)[i]; };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	do { tick(); } while (!t->s_frame);                 // MAME starts at the vertical blanking
	for (long i = 0; i < FRAME - o["lead"] * 4 * DIV - 2; i++) tick();
	t->reset = 0;
	while (!t->s_frame) tick();
	tick();                                             // the first frame is the one that starts now
	bytes img, last; long pics = 0; FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	auto pix = [&]() { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); };
	auto save = [&]() { if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; } img.clear(); };
	if (!replay.empty()) {
		std::ifstream l(replay + ".log"), m(replay + ".ram", std::ios::binary); std::string line; bytes st(RAM), regs(4), old; long n = 0;
		t->pause = 1; while (!t->s_frame) tick(); tick();
		while (std::getline(l, line)) {
			long T; char kind[16]; unsigned a, d; if (sscanf(line.c_str(), "%ld %15s %x %x", &T, kind, &a, &d) != 4) continue;
			if (!strcmp(kind, "reg")) regs[a & 3] = d;
			if (strcmp(kind, "frame")) continue;
			m.read((char *)st.data(), st.size());
			bytes now(st); std::fill(now.begin() + 0x500, now.begin() + 0xd00, 0); now.push_back(regs[0]); now.push_back(regs[1]);
			if (++n % o["every"] == 0 && now != old) {
				old = now; for (int i = 0; i < RAM; i++) cell(i) = st[i];
				B(flip) = regs[1] >> 6 & 1; B(scroll) = regs[0] | (regs[1] & 0x80) << 1; B(bg_color) = regs[1] >> 3 & 7;
				do { tick(); } while (!t->s_frame);
				for (long i = 0; i < FRAME; i++) { bool ce = t->ce_pix; tick(); if (ce && !t->hblank && !t->vblank) pix(); }
				if (img.size() != W * H * 4) fprintf(stderr, "replay %ld: %zu pixels\n", n, img.size() / 4);
				save();
			}
			fprintf(ix, "%ld\n", n % o["every"] ? -1 : pics - 1);
		}
		fclose(rw); fclose(ix); return 0;
	}
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb"), *sm = o["stems"] ? fopen((p + ".stm").c_str(), "wb") : 0;
	const long late = o["late"]; long fr = 0, clk = 0, start = -1, lhs = 0, lvs = 0, hp = 0, vp = 0, hw = 0, vw = 0, hmin = 1 << 30, hmax = 0, hn = 0, wmin = 1 << 30, wmax = 0, vmin = 1 << 30, vmax = 0; bool phs = 0, pvs = 0; double at = 0; int peak = 0; bytes ram(RAM);
	srand48(o["seed"]); long g = 0, posn = 0, pausn = 0, npos = -1, npau = -1, inpress = 0, before = 0, early = 0, unsteady = 0, pics2 = 0; bytes img2; const long PN = o["rndpause"], GAP = PN ? frames * FRAME / PN : 0;
	auto look = [&]() { return (unsigned long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; }; unsigned long was = look();
	if (o["rndpos"]) npos = lrand48() % FRAME; if (PN) npau = FRAME * 3 + lrand48() % GAP;
	FILE *bl = o["bglog"] ? fopen((p + ".bg").c_str(), "w") : 0; std::pair<unsigned,int> rb[3];
	auto tev = timed.begin(); long sent[4] = {0}, stray = 0; bytes shadow(RAM);
	while (fr < frames) {
		bool ce = t->ce_pix, held = t->s_held;
		if (clk == npos) { o["hadj"] = lrand48() & 15; o["vadj"] = lrand48() & 15; apply(); posn++; npos = posn < o["rndpos"] ? (clk / FRAME + 1) * FRAME + lrand48() % FRAME : -1; }
		if (clk == npau) {
			o["pause"] ^= 1; apply();
			if (o["pause"]) { pausn++; if (o["joy"] & 0x700 || (o["coin"] & 0xe0) != 0xe0) inpress++; npau = clk + 1 + lrand48() % (pausn % 3 ? FRAME * 4 : FRAME / 2); }
			else npau = pausn < PN ? clk + 1 + lrand48() % (2 * GAP) : -1;
		}
		while (tev != timed.end() && clk >= tev->first) { o[tev->second.first] = tev->second.second; ++tev; apply(); }
		if (t->s_wr) { unsigned a = t->s_a; if (a >= 0x800 && a <= 0x803) fprintf(lg, "%ld reg %04x %02x\n", g / DIV / 4, a, t->s_d); }
#ifndef NOSOUND
		if (t->s_swr) { unsigned a = t->s_sa; if (a == 0x2000 || a == 0x2001) fprintf(lg, "%ld opl %04x %02x\n", g / DIV / 4, a, t->s_sd);
			if (a == 0x6000 || a == 0x6001) fprintf(lg, "%ld ym %04x %02x\n", g / DIV / 4, a, t->s_sd); }
#endif
		if (t->s_frame && held) { img.clear(); img2.clear(); }
		else if (t->s_frame) {
			start = clk;
			if (!SHORT) { pics2++; if (img != img2) early++; img2.clear(); }
			if (!SHORT) {
				if (fr && img.size() != W * H * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
				img.resize(W * H * 4); save(); fprintf(ix, "%ld\n", pics - 1);
			}
			for (int i = 0; i < RAM; i++) ram[i] = cell(i);
			for (int i = 0; i < RAM; i++) if ((i < 0x500 || i >= 0xd00) && fr > 2) { if (ram[i] != shadow[i]) { stray++; shadow[i] = ram[i]; } }
			fprintf(lg, "%ld frame %04lx 00\n", g / DIV / 4, fr); fwrite(ram.data(), 1, ram.size(), rm);
			fr++;
		}
		// every write of the processor to the picture memories also goes to a copy, which must be the same at every picture
		if (t->s_wr) { unsigned w = t->s_a; int i = w < 0x100 ? w : w >= 0x1000 && w < 0x1400 ? w - 0xf00 : w >= 0x1c00 && w < 0x2000 ? w - 0xf00 : -1;
			if (i >= 0) { shadow[i] = t->s_d; sent[i < 0x100 ? 0 : i < 0x500 ? 1 : 2]++; } }
		if (bl) {        // every read is kept, so a write to the background shows where its byte came from
			if (t->s_rd) { rb[2] = rb[1]; rb[1] = rb[0]; rb[0] = {t->s_a, B(bank)}; }
			if (t->s_wr && t->s_a >= 0x1c00 && t->s_a < 0x2000) fprintf(bl, "%ld %ld %04x %02x %04x %d %04x %d %04x %d\n", fr, (clk - start) / DIV / 4, t->s_a, t->s_d, rb[0].first, rb[0].second, rb[1].first, rb[1].second, rb[2].first, rb[2].second);
		}
		if (ce && !SHORT && !t->hblank && !t->vblank) { unsigned c = t->rgb; img2.push_back(c); img2.push_back(c >> 8); img2.push_back(c >> 16); img2.push_back(0); }
		tick(); clk++; if (!held) g++;
		{ unsigned long is = look(); if (!ce && is != was) unsteady++; was = is; }
		if (!held && g >= at) { at += 6000.0 / 48 * DIV; short x = (short)t->audio; if (abs(x) > peak) peak = abs(x); fwrite(&x, 2, 1, au);
#ifndef NOSOUND
			if (sm) { short s[3] = {(short)B(sound__DOT__opl), (short)B(sound__DOT__fm), (short)B(sound__DOT__psg)}; fwrite(s, 2, 3, sm); }
#endif
			}
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; if (lhs) { hn++; if (hp < hmin) hmin = hp; if (hp > hmax) hmax = hp; } lhs = clk; }
			if (!t->hsync && phs && lhs) { hw = clk - lhs; if (hw < wmin) wmin = hw; if (hw > wmax) wmax = hw; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			if (!t->vsync && pvs && lvs) { vw = clk - lvs; if (vw < vmin) vmin = vw; if (vw > vmax) vmax = vw; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) { fprintf(stderr, "sync in the picture\n"); return 1; }
			phs = t->hsync; pvs = t->vsync;
			if (!SHORT && !t->hblank && !t->vblank) pix();
		}
		if (fr && clk == start + late) {
			auto e = script.equal_range(fr);
			for (auto i = e.first; i != e.second; ++i) {
				const std::string &n = i->second.first; char *q; long a = strtol(n.c_str(), &q, 16);
				if (n.size() == 4 && !*q && a >= 0x1400 && a < 0x1c00) B(ram__DOT__mem)[a & 0xfff] = i->second.second;
				else o[n] = i->second.second;
			}
			apply();
		}
	}
	if (hp) printf("line %.4f kHz, picture %.4f Hz, %.2f lines, line sync every %ld-%ld pixels, %ld-%ld long, picture sync %.3f-%.3f lines, highest sample %d\n", 6000.0 * DIV / hp, 6e6 * DIV / vp, double(vp) / hp,
		hmin / DIV, hmax / DIV, wmin / DIV, wmax / DIV, double(vmin) / 384 / DIV, double(vmax) / 384 / DIV, peak);
	printf("writes to sprites %ld, text %ld, background %ld; bytes that differ from what was written: %ld\n", sent[0], sent[1], sent[2], stray);
	printf("position changes %ld, pauses %ld (%ld during a coin press), %ld clocks held; outputs changed off the pixel clock %ld times; pictures read before the edge %ld, different %ld\n", posn, pausn, inpress, clk - g, unsteady, pics2, early);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm); if (sm) fclose(sm);
}
